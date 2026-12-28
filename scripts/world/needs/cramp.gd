class_name Cramp
extends Node
## Crampe de faim (NeedsEffects : passé needs.food.from, toutes les cramp_gap s, avec son gargouillis) : le joueur se
## plie (la vue plonge et tremble) et lâche tout. L'outil en main tombe de la main, à reprendre soi-même (touche d'emplacement, molette) ;
## les pépites des gants, de l'aspistolet et du seau se répandent autour de lui. Le temps de la crampe (Player.cramp) :
## ni action, ni E, ni changement d'outil. Le panini reste en main : c'est le remède.

const BEND := 0.45  # plongée de la vue (rad)
const DIP := 0.12  # durée de la plongée (s) ; elle se relève sur les derniers RISE de la crampe
const RISE := 0.6

var w: MineFloor
var _bend := 0.0  # plongée appliquée à la vue en ce moment
var _len := 0.0  # durée de la crampe en cours


func _init(world: MineFloor) -> void:
	w = world
	name = "Cramp"


## Crampe, plus longue avec la faim (lv : 0 au seuil, 1 au plein). Rien pendant une vue écran, une action de besoin ou le dodo.
func strike(lv: float) -> void:
	var p := w.player
	if p.locked or w.needs.busy() or w.needs.sleeping:
		return
	var spec := Needs.spec("food")
	_len = lerpf(float(spec.cramp[0]), float(spec.cramp[1]), lv)
	p.cramp = _len
	p.shake(0.8, _len * 0.6)
	if p.tool != Player.Tool.NONE and p.tool != Player.Tool.PANINI:
		p.tool = Player.Tool.NONE
		p.deploy.drop()
	_spill(p)


## Tout ce qu'il porte tombe autour de lui : une pépite par place du sac (fusionnées comme à l'expulsion), une par
## pépite du seau, et celles des gants.
func _spill(p: Player) -> void:
	var at := p.global_position + Vector3.UP * 1.1
	for f in p.held:
		f.linear_velocity = _fling(p)
	var n := p.held.size()
	p.held.clear()
	for m in GameState.inventory.keys():
		while GameState.count(m) > 0:
			var k := mini(GameState.fuse(), GameState.count(m))
			var v := 0.0
			for i in k:
				v += GameState.take(m)
			w.spawn_fragment(m, v, at + _jitter(), _fling(p), k)
			n += 1
	for m in GameState.bucket.keys():
		while GameState.bucket.has(m):
			w.spawn_fragment(m, GameState.spill(m), at + _jitter(), _fling(p))
			n += 1
	if n > 0:
		w.sfx.at("clink", at, -4.0, 0.2)


func _jitter() -> Vector3:
	return Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3))


## Projetée tout autour, un peu vers le haut.
func _fling(p: Player) -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a), 0.0, sin(a)) * randf_range(1.0, 3.0) + Vector3.UP * randf_range(1.5, 3.0) + p.velocity * 0.5


## Vue pliée puis relevée : la plongée s'ajoute au regard du joueur, qui garde la main dessus.
func _process(delta: float) -> void:
	var p := w.player
	if not is_instance_valid(p):
		return
	p.cramp = maxf(p.cramp - delta, 0.0)
	var want := 0.0
	if p.cramp > 0.0:
		want = BEND * minf((_len - p.cramp) / DIP, 1.0) * smoothstep(0.0, RISE * _len, p.cramp)
	if is_equal_approx(want, _bend):
		return
	var x := p.cam.rotation.x
	p.cam.rotation.x = clampf(x - (want - _bend), p.pitch_min, 1.5)
	_bend += x - p.cam.rotation.x
	if p.cramp <= 0.0:
		_bend = 0.0
