class_name PerfProbe
extends RefCounted
## Mesures de performance des logs d'analyse (Telemetry), dans « perf » : une ligne toutes les EVERY s (COLS), une par
## à-coup de plus de HITCH ms, et la machine en tête de session. Rien fenêtre en arrière-plan (le jeu y tourne au
## ralenti) ; une ligne de temps en temps quand personne ne joue.

const COLS := ["t", "fps", "worst", "cpu", "phys", "gpu", "draws", "prims", "vram", "nodes", "nuggets", "place"]
const EVERY := 2.0
const CALM := 30.0  # s entre deux lignes, menu ouvert ou joueur parti
const HITCH := 100.0  # ms
const GAP := 10000.0  # ms : au-delà, machine en veille ou gros gel ; noté à part, hors des moyennes
const MOST := 20  # à-coups notés par minute ; les suivants sont seulement comptés
const GPU := 0.25  # s entre deux lectures du temps du processeur graphique

var session: LogSession
var calm := false  ## personne ne joue (WorldWatch)
var asleep := false  ## fenêtre en arrière-plan
var nuggets := 0  ## pépites sorties dans la salle (WorldWatch)
var _root: Window
var _at := 0  # image précédente (µs)
var _span := 0.0  # depuis la dernière ligne (s)
var _frames := 0
var _worst := 0.0  # ms
var _gpu := 0.0  # somme des lectures (ms), et leur nombre
var _reads := 0
var _read := 0.0
var _minute := 0.0
var _hitches := 0
var _task := -1


func _init(s: LogSession, root: Window) -> void:
	session = s
	_root = root
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_task = WorkerThreadPool.add_task(_ask_driver, true, "Logs : pilote graphique")


func stop() -> void:
	RenderingServer.viewport_set_measure_render_time(_root.get_viewport_rid(), false)


## Le pilote graphique peut mettre des secondes à répondre (Windows) : depuis un autre fil d'exécution.
func _ask_driver() -> void:
	_machine.call_deferred(" ".join(OS.get_video_adapter_driver_info()))


## La machine, sans rien qui la désigne.
func _machine(driver: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	session.add("perf", "machine", {"os": OS.get_name(), "version": OS.get_version(), "distro": OS.get_distribution_name(),
		"cpu": OS.get_processor_name(), "cores": OS.get_processor_count(),
		"ram": roundi(OS.get_memory_info().get("physical", 0) / 1048576.0),
		"gpu": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
		"driver": driver, "render": RenderingServer.get_current_rendering_driver_name(),
		"screen": str(DisplayServer.screen_get_size()), "window": str(_root.size),
		"hz": snappedf(DisplayServer.screen_get_refresh_rate(), 0.1)})


## Chaque image ; place : où en est le joueur.
func frame(place: String) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _at) / 1000.0
	var first := _at == 0
	_at = now
	if first or asleep:
		return
	if ms >= GAP:
		session.add("perf", "gap", {"s": roundi(ms / 1000.0), "at": place})
		return
	_frames += 1
	_worst = maxf(_worst, ms)
	_span += ms / 1000.0
	_minute += ms / 1000.0
	_read += ms / 1000.0
	if _read >= GPU:
		_read = 0.0
		_reads += 1
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(_root.get_viewport_rid())
	if ms >= HITCH:
		_hitches += 1
		if _hitches <= MOST:
			session.add("perf", "hitch", {"ms": roundi(ms), "at": place})
	if _minute >= 60.0:
		if _hitches > MOST:
			session.add("perf", "hitches", {"n": _hitches - MOST})
		_minute = 0.0
		_hitches = 0
	if _span >= (CALM if calm else EVERY):
		_line(place)


func _line(place: String) -> void:
	session.row("perf", [session.now(), roundi(_frames / _span), roundi(_worst),
		_ms(Performance.TIME_PROCESS), _ms(Performance.TIME_PHYSICS_PROCESS), snappedf(_gpu / maxi(_reads, 1), 0.1),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), nuggets, place])
	_span = 0.0
	_frames = 0
	_worst = 0.0
	_gpu = 0.0
	_reads = 0


static func _ms(monitor: Performance.Monitor) -> float:
	return snappedf(Performance.get_monitor(monitor) * 1000.0, 0.1)
