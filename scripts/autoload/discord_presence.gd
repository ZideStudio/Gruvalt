extends Node
## Discord Rich Presence par le protocole IPC local de Discord, sans extension ni asset.
## Godot n'ouvre ni les sockets Unix ni les tubes nommés (FileAccess refuse ce qui n'est pas un fichier
## régulier) : un relais passe nos octets par ses stdin/stdout. Windows : PowerShell (NamedPipeClientStream).
## macOS/Linux : `nc -U`, puis `exec cat` avale nos écritures s'il meurt (pas de SIGPIPE).
## Tout l'échange tourne dans un fil : les lectures bloquent. Le paramètre `rich_presence` (activé par défaut) est relu
## à chaque relevé, le fil se lance ou s'arrête aussitôt.
## Affiche ce que fait le joueur (view, que pousse NetFeed), son titre et son étage ; rien de ce qui se passe au 0.

const APP_ID := "1567501452665167892"
const POLL := 4.0  ## s entre deux relevés : jamais plus que les 5 mises à jour par 20 s de Discord
const REFRESH := 60.0  ## s entre deux mises à jour des seuls chiffres au survol, qui bougent sans cesse
const RETRY := 15.0  ## s avant de retenter (Discord fermé), doublées à chaque échec
const RETRY_MAX := 300.0  ## Windows : chaque essai lance un PowerShell, à épargner aux joueurs sans Discord
const RELAY := 'nc -U "$1" 2>/dev/null; exec cat >/dev/null'
## Essaie discord-ipc-0 à 9 lui-même : un seul PowerShell lancé par tentative.
const RELAY_WIN := "$ErrorActionPreference='Stop'
foreach ($n in 0..9) {
	$p = New-Object IO.Pipes.NamedPipeClientStream('.', ('discord-ipc-' + $n), [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.PipeOptions]::Asynchronous)
	try { $p.Connect(200) } catch { $p.Dispose(); continue }
	$null = [Console]::OpenStandardInput().CopyToAsync($p)
	try { $p.CopyTo([Console]::OpenStandardOutput()) } catch {}
	exit
}"

var view := [Wire.View.ROOM, 0]  ## ce que fait le joueur : [état (Wire.View), étage visé en ascenseur]
var _thread: Thread
var _sem := Semaphore.new()
var _mutex := Mutex.new()
var _activity := {}  # dernière activité voulue (sous _mutex)
var _dirty := false  # _activity pas encore envoyée sur la connexion en cours
var _quit := false
var _io: FileAccess
var _pid := 0  # relais nc (macOS/Linux)
var _last := ""
var _age := 0.0  # s depuis le dernier envoi
var _timer := 0.0
var _start := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS  # dès le menu de lancement, partie en pause
	_start = int(Time.get_unix_time_from_system())


func _process(delta: float) -> void:
	_timer -= delta
	_age += delta
	if _timer > 0.0:
		return
	_timer = POLL
	var on: bool = Settings.get_value("rich_presence")
	if on != (_thread != null):
		_enable(on)
	if not on:
		return
	var act := _compose()
	var lines: String = act.details + "\n" + act.get("state", "")
	if lines == _last and _age < REFRESH:
		return
	_last = lines
	_age = 0.0
	_mutex.lock()
	_activity = act
	_dirty = true
	_mutex.unlock()
	_sem.post()


## Activité à afficher. Au 0 et pendant la chute (« SIGNAL PERDU »), ni titre, ni étage, ni chiffres : rien n'est dévoilé.
func _compose() -> Dictionary:
	var hidden: bool = view[0] == Wire.View.SCRAMBLED or Economy.is_surface(GameState.floor_num)
	var about := tr("PRESENCE_ABOUT") % str(ProjectSettings.get_setting("application/config/version"))
	if not hidden:
		about += " · " + tr("PRESENCE_STATS") % [UiKit.money(GameState.journal.overall().b), GameState.max_floor]
	var steam := not Edition.STEAM_URL.is_empty()
	var out := {"details": _doing(hidden), "timestamps": {"start": _start},
		"assets": {"large_image": "logo", "large_text": about},
		"buttons": [{"label": tr("WISHLIST" if steam else "PRESENCE_SITE"), "url": Edition.STEAM_URL if steam else Edition.SITE_URL}]}
	if not hidden:
		out.state = NetPeople.status({"p": GameState.phase, "f": GameState.floor_num})
	return out


func _doing(hidden: bool) -> String:
	if get_tree().paused:
		return tr("PRESENCE_MENU")
	if hidden:
		return tr("NET_VIEW_LOST")
	match view[0]:
		Wire.View.ELEVATOR:
			return tr("NET_VIEW_ELEVATOR") % view[1]
		Wire.View.BOSS:
			return tr("NET_VIEW_BOSS")
		Wire.View.TRIAL:
			return tr("NET_VIEW_TRIAL")
	return tr("PRESENCE_ROOM")


func _exit_tree() -> void:
	if _thread != null:
		_enable(false)


## Couper ferme la connexion : Discord efface la présence de lui-même.
func _enable(on: bool) -> void:
	if on:
		_quit = false
		_last = ""  # renvoie l'activité à la reprise
		_thread = Thread.new()
		_thread.start(_run)
		return
	_quit = true
	_sem.post()
	_kill_relay()  # débloque une lecture en cours
	_thread.wait_to_finish()
	_thread = null


func _run() -> void:
	var wait := RETRY
	while not _quit:
		var met := false
		for target in _targets():
			if _quit:
				break
			if _open(target):
				met = _session() or met
				_close()
		if met:
			wait = RETRY
		var until := Time.get_ticks_msec() + int(wait * 1000.0)
		wait = minf(wait * 2.0, RETRY_MAX)
		while not _quit and Time.get_ticks_msec() < until:
			OS.delay_msec(100)


## Échange jusqu'à la coupure ; faux si Discord n'a jamais répondu.
func _session() -> bool:
	if not _send(0, {"v": 1, "client_id": APP_ID}) or not _reply():  # attend READY
		return false
	_mutex.lock()
	_dirty = not _activity.is_empty()
	_mutex.unlock()
	while not _quit:
		_mutex.lock()
		var act := _activity if _dirty else {}
		_dirty = false
		_mutex.unlock()
		if act.is_empty():
			_sem.wait()
			continue
		var cmd := {"cmd": "SET_ACTIVITY", "nonce": str(randi()), "args": {"pid": OS.get_process_id(), "activity": act}}
		if not _send(1, cmd) or not _reply():
			break
	return true


## Lit jusqu'à la réponse (op 1) en répondant aux pings ; faux si la connexion tombe.
func _reply() -> bool:
	while not _quit:
		var head := _io.get_buffer(8)
		if head.size() < 8:
			return false
		var op := head.decode_u32(0)
		var size := head.decode_u32(4)
		if size > 1 << 16:
			return false
		var body := _io.get_buffer(size)
		if body.size() < size:
			return false
		match op:
			1:
				return true
			3:
				if not _send(4, JSON.parse_string(body.get_string_from_utf8())):
					return false
			_:
				return false  # 2 : Discord ferme
	return false


func _send(op: int, data: Variant) -> bool:
	var body := JSON.stringify(data).to_utf8_buffer()
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, op)
	head.encode_u32(4, body.size())
	if not _io.store_buffer(head + body):
		return false
	_io.flush()
	return true


func _open(target: String) -> bool:
	var p := {}
	if OS.has_feature("windows"):
		var code := Marshalls.raw_to_base64(RELAY_WIN.to_utf16_buffer())  # -EncodedCommand : UTF-16LE, sans souci de guillemets
		p = OS.execute_with_pipe("powershell.exe", ["-NoProfile", "-NonInteractive", "-EncodedCommand", code])
	else:
		p = OS.execute_with_pipe("/bin/sh", ["-c", RELAY, "sh", target])
	if p.is_empty():
		return false
	_io = p.stdio
	_pid = p.pid
	return true


func _close() -> void:
	_kill_relay()
	_io = null


func _kill_relay() -> void:
	var pid := _pid
	_pid = 0
	if pid > 0:
		if not OS.has_feature("windows"):
			OS.execute("pkill", ["-P", str(pid)])  # nc, enfant du shell
		OS.kill(pid)


## Sockets IPC possibles (discord-ipc-0 à 9) ; sous Windows, le relais cherche lui-même.
func _targets() -> PackedStringArray:
	var out := PackedStringArray()
	if OS.has_feature("windows"):
		out.append("")
		return out
	var roots := PackedStringArray()
	for env in ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"]:
		var d := OS.get_environment(env).trim_suffix("/")
		if d != "" and not roots.has(d):
			roots.append(d)
	if not roots.has("/tmp"):
		roots.append("/tmp")
	for root in roots:
		for sub in ["", "/app/com.discordapp.Discord", "/snap.discord"]:  # Flatpak, Snap
			var dir: String = root + sub
			if not DirAccess.dir_exists_absolute(dir):
				continue
			for f in DirAccess.get_files_at(dir):
				if f.begins_with("discord-ipc-"):
					out.append(dir.path_join(f))
	return out
