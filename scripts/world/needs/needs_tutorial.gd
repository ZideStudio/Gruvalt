class_name NeedsTutorial
extends Node
## Tutoriel forcé des besoins (phase 2) : une leçon par besoin, lancée dès que son poste existe sur l'étage où l'on est
## (nutrition et hydratation au -22, vessie et transit au -21, puis vigilance au -21 aussi, ou plus tard pour une
## partie déjà avancée). La toute première est précédée du principe des besoins (InfoTips « needs »). La jauge est mise à GAUGE pour que le geste serve vraiment ; chaque étape est une carte du panneau
## d'information qu'on ne peut pas passer, validée par le geste lui-même (sauf les cartes minutées de TIMED, passables :
## courir à l'évier, surveiller ses jauges, le mot de la fin après le sommeil) ; l'ascenseur est coupé et aucune épreuve ne
## démarre tant que la leçon n'est pas finie. Les leçons faites sont sauvegardées (`GameState.needs_tuto`) : le joueur a
## essayé chaque poste une fois, il saura s'en servir le moment venu.

const GAUGE := 0.92  # jauge au début de la leçon : bien visible, avant l'endormissement forcé
const POLL := 0.5  # intervalle entre deux recherches de leçon (s)
const LESSONS := [
	{"id": "food", "needs": ["food"], "post": "Microwave", "steps": ["ORDER", "TAKE", "EAT", "CLOSE_DOOR"], "icon": "food"},
	{"id": "drink", "needs": ["drink"], "post": "WaterTap", "steps": ["RUSH", "FILL", "DRINK", "WATCH"], "icon": "drink"},
	{"id": "toilet", "needs": ["bladder", "bowel"], "post": "Toilet", "steps": ["LID", "SIT", "CLOSE_LID"], "icon": "bladder"},
	{"id": "sleep", "needs": ["sleep"], "post": "Bed", "steps": ["BED", "ALL"], "icon": "sleep"}  # la dernière : le mot de la fin,
]
const TIMED := {"RUSH": 10.0, "WATCH": 15.0, "ALL": 15.0}  # cartes sans geste : leur durée (s), passables
const ALL := ["food", "drink", "sleep", "bladder", "bowel"]  # icônes de la carte de fin
const KEYS := {"ORDER": "grab", "TAKE": "grab", "CLOSE_DOOR": "grab", "EAT": "hit", "FILL": "grab", "DRINK": "grab",
	"BED": "grab", "LID": "grab", "SIT": "grab", "CLOSE_LID": "grab"}  # touche citée dans le texte de l'étape

var w: MineFloor
var lesson := {}
var step := 0
var _card := {}
var _post: Node3D
var _fired := {}  # tâches de besoin finies pendant la leçon (NeedsRunner.done)
var _snacks := 0  # paninis sur soi au début de la leçon
var _wait := 0.0


func _init(world: MineFloor) -> void:
	w = world
	name = "NeedsTutorial"


func _ready() -> void:
	w.needs.done.connect(func(id: String): _fired[id] = true)


func active() -> bool:
	return not lesson.is_empty()


func _process(delta: float) -> void:
	if GameState.phase < 2 or GameState.intro or w.rival.size() > 0:
		return
	if active():
		_follow()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL
		_look()


## Première leçon pas faite dont le besoin existe et dont le poste est là, si le joueur est libre.
func _look() -> void:
	if GameState.comeback or w.needs.sleeping or w.needs.busy() or w.needs.locked() != "" or w.elevator.riding or w.elevator._player_near():
		return
	if w.level.get_children().any(func(c): return c is Arrival or c is Comeback or c is Tutorial):
		return
	for l in LESSONS:
		if l.id in GameState.needs_tuto or not Needs.unlocked(l.needs[0]):
			continue
		var post := _find(l.post)
		if post:
			_begin(l, post)
		return  # les leçons se suivent dans l'ordre : pas de poste, pas de suite


func _find(post_name: String) -> Node3D:
	var n := w.level.get_node_or_null(post_name)
	if post_name == "Bed" and n:  # la plaque qui répond au réticule est dans le nœud du lit
		for c in n.get_children():
			if c is Bed:
				return c
		return null
	return n as Node3D


func _begin(l: Dictionary, post: Node3D) -> void:
	lesson = l
	step = 0
	_post = post
	_fired.clear()
	_snacks = GameState.snack_count()
	for id in l.needs:
		if Needs.level(id) < GAUGE:
			Needs.set_level(id, GAUGE)
	if l.id == "sleep":
		GameState.needs[Needs.WAIT] = 0.0  # le lit doit servir tout de suite
	w.elevator.locked = true
	var tips: Array = Settings.get_value("tips")  # les fiches de la leçon se relisent ensuite aux Archives du terminal
	if not "needs" in tips:  # première leçon : le principe d'abord (la carte de la leçon attend derrière)
		w.hud.info.push(InfoTips.card(w, "needs"))
	var add: Array = ["needs", {"food": "needs_food", "drink": "needs_food", "sleep": "needs_sleep", "toilet": "needs_toilet"}[l.id]]
	for t in add:
		if not t in tips:
			tips = tips + [t]
	Settings.data.tips = tips
	Settings.save()
	_show()


func _show() -> void:
	var s: String = lesson.steps[step]
	var text := tr("TUTO_NEEDS_%s_TEXT" % s)
	if "%s" in text:
		text = text % Settings.key_label(KEYS[s])
	var art := InfoArt.icons(ALL, IconNeeds.COLORS) if s == "ALL" else InfoArt.icon(lesson.icon, IconNeeds.COLORS[lesson.icon])
	var time: float = TIMED.get(s, 0.0)
	_card = InfoPanel.card(tr("TUTO_NEEDS_" + s), text, art, time, time > 0.0, 0.0 if time > 0.0 else 0.5)
	_card.on_end = _advance
	w.hud.info.push(_card)
	w.hud.marker.point(func(): return _target(s))


func _follow() -> void:
	if not is_instance_valid(_post) or not w.level.is_ancestor_of(_post):  # étage reconstruit : on reprendra plus tard
		_stop()
		return
	if _card.is_empty() or _card.done or not _reached(lesson.steps[step]):
		return
	w.hud.info.complete(_card)
	w.hud.marker.point(Callable())


## Carte partie : étape suivante, ou fin de la leçon.
func _advance() -> void:
	_card = {}
	if not active():
		return
	step += 1
	if step < lesson.steps.size():
		_show()
		return
	GameState.needs_tuto.append(lesson.id)
	GameState.save_game()
	_stop()


func _stop() -> void:
	if not _card.is_empty() and is_instance_valid(w.hud):
		w.hud.info.drop(_card)
		w.hud.marker.point(Callable())
	_card = {}
	lesson = {}
	_wait = POLL
	if is_instance_valid(w.elevator):
		w.elevator.locked = false


func _reached(s: String) -> bool:
	match s:
		"ORDER":
			return _post.food.state != MicrowaveFood.State.IDLE
		"TAKE":
			return GameState.snack_count() > _snacks or _fired.has("food")
		"CLOSE_DOOR":
			return not _post.is_open and not _post.food.state == MicrowaveFood.State.ORDERED
		"EAT":
			return _fired.has("food")
		"FILL":
			return _post.sips > 0
		"DRINK":
			return _fired.has("drink")
		"BED":
			return _fired.has("sleep")
		"LID":
			return _post.is_open  # relevée jusqu'en haut
		"SIT":
			return _fired.has("toilet")
		"CLOSE_LID":
			return _post.closed()
	return not TIMED.has(s)  # carte minutée : elle part seule


func _target(s: String) -> Variant:
	if not is_instance_valid(_post):
		return null
	match s:
		"ORDER":
			return _post.to_global(Vector3(0.31, Microwave.SIZE.y / 2 - 0.06, Microwave.SIZE.z))
		"TAKE", "CLOSE_DOOR":
			return _post.to_global(Vector3(0, Microwave.SIZE.y / 2, Microwave.SIZE.z))
		"RUSH", "FILL":
			return _post.to_global(Vector3(0, WaterTap.TOP, 0.15))  # le robinet
		"DRINK":
			return _post.to_global(Vector3(0, WaterTap.BASIN_Y + 0.12, WaterTap.BASIN_Z))
		"BED":
			return _post.global_position + Vector3(0, 1.2, 0)
		"LID":
			return _post.to_global(Vector3(0, 0.9, 0.7))  # lunette rabattue
		"SIT":
			return _post.to_global(Vector3(0, 0.8, 0.7))
		"CLOSE_LID":
			return _post.to_global(Vector3(0, 1.3, 0.32))  # lunette levée, contre le réservoir
	return null


func _exit_tree() -> void:
	if active():
		_stop()
