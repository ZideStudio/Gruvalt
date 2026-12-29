class_name WorldWatch
extends Node
## Observe la partie pour les logs d'analyse (Telemetry), quatre fois par seconde, sans que le jeu ait à prévenir : étage
## et temps qu'on y passe (actif, parti, menu, arrière-plan), ce que fait le joueur et l'outil qu'il tient, pages
## ouvertes et leur durée, étapes du tutoriel et de l'histoire, taille du groupe, photo de la partie (LogState). Sans
## geste depuis AFK s, le joueur est parti : tout ce temps-là est retiré du temps actif, pas seulement la suite.

const POLL := 0.25
const AFK := 60.0
const TIME := 60.0  # s entre deux lignes de temps
const STATE := 300.0  # s entre deux photos, au plus
const SLEEP := 10.0  # image plus longue (s) : la machine dormait
## Ce que GameState retient de l'histoire : noté quand ça change.
const STORY := ["comeback", "forge_stage", "fuses", "broken", "toolbox", "screws", "outside_deaths", "glass_said", "kicked",
	"finished", "needs_tuto", "tutorial"]

var w: MineFloor
var _at := 0  # dernier relevé (ms)
var _moved := false  # un geste depuis le dernier relevé
var _idle := 0.0  # s sans geste
var _doubt := 0.0  # s sans geste pas encore comptées : actives si le joueur revient avant AFK
var _focused := true
var _spent := {}  # « on », « afk », « menu », « bg » -> s depuis la dernière ligne de temps
var _doing := {}  # activité -> s, le joueur étant là
var _tools := {}  # outil tenu -> s
var _since := 0.0
var _photo := 0.0
var _where := []  # [partie, phase, étage] du dernier relevé
var _page := ""
var _page_at := 0
var _story := {}
var _group := 0


func _init(world: MineFloor) -> void:
	w = world


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().window_input.connect(func(_e: InputEvent) -> void: _moved = true)
	Telemetry.opened.connect(_open)
	Telemetry.closing.connect(_close)
	if Telemetry.on:
		_open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _open() -> void:
	_at = Time.get_ticks_msec()
	_where = []
	_page = ""
	_group = 1
	_story = _read_story()
	_clear()


## Dernières lignes d'une session qui se ferme.
func _close() -> void:
	_turn("")
	_time()
	Telemetry.total()
	Telemetry.note("state", LogState.take("quit"))


func _process(_delta: float) -> void:
	if not Telemetry.on:
		return
	var now := Time.get_ticks_msec()
	var dt := (now - _at) / 1000.0
	if dt < POLL:
		return
	_at = now
	_floor()
	var doing := activity()
	_spend(dt, doing)
	var page := _open_page()
	_turn(page)
	_changes()
	Telemetry.place = "%d:%d %s" % [GameState.phase, _where[2], doing if page.is_empty() else page]
	Telemetry.perf.nuggets = w.pool.size() - w.free_slots.size()
	Telemetry.perf.asleep = not _focused
	Telemetry.perf.calm = w.menu.is_open or _idle >= AFK


## Ce que fait le joueur, d'un mot ; pendant une épreuve, laquelle.
func activity() -> String:
	var trial := w.trials.current
	if is_instance_valid(trial) and trial.phase != RoomTrial.Phase.DONE:
		return ("boss " if trial.boss else "") + "trial:" + trial.kind
	if is_instance_valid(w.level) and w.level.get_children().any(func(c: Node) -> bool:
			return c is BossTrial and not c.phase in [BossTrial.Phase.WAIT, BossTrial.Phase.DONE]):
		return "boss"
	if w.elevator.riding:
		return "ride"
	if is_instance_valid(w.outdoors):
		return "outside"
	if w.needs.busy():
		return "need"
	if w.elevator._player_near():
		return "cabin"
	if not w.bonuses.id.is_empty():
		return "bonus:" + w.bonuses.id
	return "room"


## Temps écoulé, rangé : fenêtre en arrière-plan, menu ouvert, joueur là ou parti.
func _spend(dt: float, doing: String) -> void:
	_since += dt
	_photo += dt
	if _moved or Input.is_anything_pressed():
		_idle = 0.0
	else:
		_idle += dt
	_moved = false
	if not _focused or dt > SLEEP or w.menu.is_open:
		_add(_spent, "on", _doubt)
		_doubt = 0.0
		_add(_spent, "menu" if _focused and dt <= SLEEP else "bg", dt)
	else:
		_doubt += dt
		if _idle >= AFK or _idle == 0.0:
			_add(_spent, "afk" if _idle >= AFK else "on", _doubt)
			_doubt = 0.0
		if _idle < AFK:
			_add(_doing, "terminal" if _reading() else doing.get_slice(":", 0), dt)
			_add(_tools, str(Player.Tool.keys()[w.player.tool]).to_lower(), dt)
	if _since >= TIME:
		_time()
	if _photo >= STATE:
		_photo = 0.0
		Telemetry.note("state", LogState.take("timer"))


## Ligne de temps de l'étage où l'on est.
func _time() -> void:
	if _doubt > 0.0:
		_add(_spent, "on", _doubt)
		_doubt = 0.0
	if not _spent.is_empty() and not _where.is_empty():
		var d := {"p": _where[1], "f": _where[2]}
		for k in _spent:
			d[k] = snappedf(_spent[k], 0.1)
		d["do"] = _round(_doing)
		d["tool"] = _round(_tools)
		Telemetry.note("time", d)
	_clear()


func _clear() -> void:
	_since = 0.0
	_spent = {}
	_doing = {}
	_tools = {}


## Autre étage, autre phase ou autre partie : les comptes de l'ancien d'abord, puis la photo du nouveau.
func _floor() -> void:
	var here := [LogState.run(), GameState.phase, 0 if is_instance_valid(w.outdoors) and not w.elevator.riding else GameState.floor_num]
	if here == _where:
		return
	var other: bool = _where.is_empty() or here[0] != _where[0]
	_time()
	Telemetry.total()
	_where = here
	if other:
		Telemetry.note("save", {"slot": GameState.current, "run": here[0]})
	Telemetry.note("floor", {"p": here[1], "f": here[2], "max": GameState.max_floor})
	_photo = 0.0
	Telemetry.note("state", LogState.take("save" if other else "floor"))


## Page ouverte au terminal ou au menu, "" : aucune.
func _open_page() -> String:
	if w.menu.is_open:
		return "menu/" + w.menu.page + ("/" + str(MenuSettings.TABS[w.menu.settings_tab]).to_lower() if w.menu.page == "settings" else "")
	if not _reading():
		return ""
	var t := w.terminal
	var at := PackedStringArray(["terminal"])
	for p in t.path:
		at.append(str(p))
	if t.path == ["upgrades"]:
		at.append(t.tab)
	elif not t.sub.is_empty():
		at.append(t.sub)
	return "/".join(at)


func _reading() -> bool:
	return is_instance_valid(w.terminal) and w.terminal.screen.focused


func _turn(page: String) -> void:
	if page == _page:
		return
	if not _page.is_empty():
		Telemetry.note("page", {"id": _page, "s": snappedf((Time.get_ticks_msec() - _page_at) / 1000.0, 0.1)})
	_page = page
	_page_at = Time.get_ticks_msec()


## Histoire, tutoriel, groupe.
func _changes() -> void:
	var now := _read_story()
	if now != _story:
		var diff := {}
		for k in now:
			if now[k] != _story.get(k):
				diff[k] = now[k]
		_story = now
		Telemetry.note("story", diff)
	var n := maxi(Net.members().size(), 1)
	if n != _group:
		_group = n
		Telemetry.note("group", {"n": n})


static func _read_story() -> Dictionary:
	var out := {}
	for k: String in STORY:
		out[k] = GameState.get(k)
	return out.duplicate(true)


static func _add(d: Dictionary, k: String, s: float) -> void:
	if s > 0.0:
		d[k] = d.get(k, 0.0) + s


static func _round(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = roundi(d[k])
	return out
