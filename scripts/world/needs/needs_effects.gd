class_name NeedsEffects
extends Node
## Malus des besoins vitaux (Needs), toujours actifs, épreuves et boss compris : vessie pleine, marche ralentie ;
## nutrition, gargouillis de plus en plus fréquents ; transit, flatulences ; hydratation, couleurs qui s'en vont et flou
## par moments (persistant sur les bords de la vue à la fin) ; vigilance, paupières qui s'affaissent par moments (Eyelids),
## jusqu'à l'endormissement (signal exhausted).

signal exhausted

var w: MineFloor
var lids := Eyelids.new()
var _next := {}  # id -> temps avant le prochain gargouillement, prout, flou ou clignement (s)
var _blur := 0.0  # flou passager en cours (0 à 1)
var _post: ShaderMaterial


func _init(world: MineFloor) -> void:
	w = world
	name = "NeedsEffects"


func _ready() -> void:
	add_child(lids)
	exhausted.connect(func(): SleepSequence.begin(w, null))


func _process(delta: float) -> void:
	var p := w.player
	p.drag = 1.0 - float(Needs.spec("bladder").slow) * Needs.level("bladder") if Needs.unlocked("bladder") else 1.0
	_noises(delta)
	_water(delta)
	_sleep(delta)


## Intervalle du prochain événement d'un besoin : de plus en plus court avec la jauge, ou -1 si elle n'a pas commencé.
func _wait(id: String) -> float:
	var lv := Needs.level(id)
	if not Needs.unlocked(id) or lv <= 0.0:
		return -1.0
	var gap: Array = Needs.spec(id).gap
	return lerpf(float(gap[0]), float(gap[1]), lv) * randf_range(0.7, 1.3)


func _due(id: String, delta: float) -> bool:
	var wait := _wait(id)
	if wait < 0.0:
		_next.erase(id)
		return false
	_next[id] = float(_next.get(id, wait)) - delta
	if _next[id] > 0.0:
		return false
	_next[id] = wait
	return true


func _noises(delta: float) -> void:
	if _due("food", delta):
		w.sfx.ui("synth_rumble", -6.0)
	if _due("bowel", delta):
		w.sfx.ui("synth_fart", -4.0)


func _water(delta: float) -> void:
	var lv := Needs.level("drink") if Needs.unlocked("drink") else 0.0
	if not _post and is_instance_valid(w.post):
		_post = (w.post.get_child(0) as ColorRect).material as ShaderMaterial
	if lv > 0.25 and _due("drink", delta):
		var t := create_tween()
		t.tween_property(self, "_blur", 0.4 + 0.6 * lv, 0.4)
		t.tween_interval(float(Needs.spec("drink").blur))
		t.tween_property(self, "_blur", 0.0, 0.8)
	if _post:
		_post.set_shader_parameter("desat", lv)
		_post.set_shader_parameter("blur", _blur)
		_post.set_shader_parameter("edge_blur", smoothstep(0.85, 1.0, lv))


func _sleep(delta: float) -> void:
	var lv := Needs.level("sleep") if Needs.unlocked("sleep") else 0.0
	lids.droop = 0.0 if lv < Economy.data.needs.critical else 0.1 * (lv - float(Economy.data.needs.critical)) / (1.0 - float(Economy.data.needs.critical))
	if lv > 0.3 and not w.needs.sleeping and _due("sleep", delta):
		lids.weaken(0.08 + 0.3 * lv)
	if lv >= 1.0 and not w.needs.busy() and w.needs.locked() == "":
		exhausted.emit()
