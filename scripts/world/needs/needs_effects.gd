class_name NeedsEffects
extends Node
## Malus des besoins vitaux (Needs), toujours actifs, épreuves et boss compris : vessie pleine, marche ralentie ;
## nutrition, gargouillis de plus en plus fréquents, et des crampes (Cramp) ; transit,
## flatulences ; hydratation, couleurs qui s'en vont (en glissant, DESAT, même quand la jauge saute) et flou par moments (persistant sur les bords de la vue à la fin) ; vigilance, paupières qui s'affaissent par moments (Eyelids),
## jusqu'à l'endormissement (signal exhausted). Crampes, flou, marche ralentie et flatulences n'arrivent qu'à partir du
## seuil « from » de leur jauge (la moitié) : on voit la jauge monter avant ; passé ce seuil, de plus en plus forts ou
## fréquents jusqu'au plein (_stage).

signal exhausted

const DESAT := 0.2  # vitesse du noir et blanc vers la jauge de soif (/s) : 5 s du plein au vide

var w: MineFloor
var lids := Eyelids.new()
var cramp: Cramp
var _next := {}  # id -> temps avant le prochain gargouillement, prout, flou ou clignement (s)
var _blur := 0.0  # flou passager en cours (0 à 1)
var _desat := 0.0  # noir et blanc montré, qui rejoint la jauge de soif
var _post: ShaderMaterial
var override := false  # la mort dehors (OutsideAir) tient le noir et blanc et le flou


func _init(world: MineFloor) -> void:
	w = world
	name = "NeedsEffects"
	cramp = Cramp.new(world)


func _ready() -> void:
	add_child(lids)
	add_child(cramp)
	exhausted.connect(func(): SleepSequence.begin(w, null))


func _process(delta: float) -> void:
	var p := w.player
	p.drag = 1.0 - float(Needs.spec("bladder").slow) * maxf(_stage("bladder"), 0.0)
	_noises(delta)
	_water(delta)
	_sleep(delta)


## Jauge d'un besoin (0 à 1), ou -1 s'il n'existe pas encore ou n'a pas commencé.
func _level(id: String) -> float:
	var lv := Needs.level(id)
	return lv if Needs.unlocked(id) and lv > 0.0 else -1.0


## Où en est le malus d'un besoin : 0 au seuil « from » de sa jauge, 1 au plein ; -1 avant le seuil.
func _stage(id: String) -> float:
	var lv := _level(id)
	var from := float(Needs.spec(id).get("from", 0.0))
	return inverse_lerp(from, 1.0, lv) if lv >= from and lv >= 0.0 else -1.0


## Faut-il déclencher l'événement key maintenant ? Intervalles tirés entre gap[0] (k = 0) et gap[1] (k = 1), à ±30 % ;
## k < 0 : rien, et le compte repart à zéro.
func _due(key: String, gap: Array, k: float, delta: float) -> bool:
	if k < 0.0:
		_next.erase(key)
		return false
	var wait := lerpf(float(gap[0]), float(gap[1]), k) * randf_range(0.7, 1.3)
	_next[key] = float(_next.get(key, wait)) - delta
	if _next[key] > 0.0:
		return false
	_next[key] = wait
	return true


func _noises(delta: float) -> void:
	var food := Needs.spec("food")
	if _due("cramp", food.cramp_gap, _stage("food"), delta):  # leçon comprise : son texte les annonce
		w.sfx.ui("synth_rumble", -3.0)
		cramp.strike(_stage("food"))
		_next.erase("food")  # le gargouillis de la crampe compte pour le prochain
	elif _due("food", food.gap, _level("food"), delta):
		w.sfx.ui("synth_rumble", -3.0)
	if _due("bowel", Needs.spec("bowel").gap, _stage("bowel"), delta):
		w.sfx.ui("synth_fart", -4.0)


func _water(delta: float) -> void:
	var lv := maxf(_level("drink"), 0.0)
	if not _post and is_instance_valid(w.post):
		_post = (w.post.get_child(0) as ColorRect).material as ShaderMaterial
	var k := _stage("drink")
	if _due("drink", Needs.spec("drink").gap, k, delta):
		var t := create_tween()
		t.tween_property(self, "_blur", 0.4 + 0.6 * k, 0.4)
		t.tween_interval(float(Needs.spec("drink").blur))
		t.tween_property(self, "_blur", 0.0, 0.8)
	_desat = move_toward(_desat, lv, DESAT * delta)
	if _post and not override:
		_post.set_shader_parameter("desat", _desat)
		_post.set_shader_parameter("blur", _blur)
		_post.set_shader_parameter("edge_blur", smoothstep(0.85, 1.0, _desat))


func _sleep(delta: float) -> void:
	var lv := Needs.level("sleep") if Needs.unlocked("sleep") else 0.0
	lids.droop = 0.0 if lv < Economy.data.needs.critical else 0.1 * (lv - float(Economy.data.needs.critical)) / (1.0 - float(Economy.data.needs.critical))
	if lv > 0.3 and not w.needs.sleeping and _due("sleep", Needs.spec("sleep").gap, lv, delta):
		lids.weaken(0.08 + 0.3 * lv)
	if lv >= 1.0 and not w.needs.busy() and w.needs.locked() == "":
		exhausted.emit()
