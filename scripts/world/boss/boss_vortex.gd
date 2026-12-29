class_name BossVortex
extends Node
## Fin du boss du -1, phases 2 et 3 (BossTrial._win) : au lieu d'exploser, le bloc tourne de plus en plus vite (vent qui
## monte, poussière en spirale, lumières rouges qui vacillent : BossSpin) et arrache au joueur tout ce qu'il porte (ToolStrip :
## un objet à la fois, aspiré en spirale jusqu'au bloc, détruit au contact). Les pépites de la salle et celles qu'il porte
## partent dans le même courant. Puis arrêt net, une seconde de silence, l'explosion sans butin, « BOSS VAINCU » ; à
## la place du bloc, la caisse à outils (Toolbox) et la carte « Réparer l'ascenseur » (phase 2 ; en phase 3, la
## caisse est vide : le tableau est déjà ouvert). Les outils ne reviennent qu'après la chute (GameState.stripped).

const SPIN_UP := 2.5  # montée de la rotation (s)
const GLASSES_AFTER := 0.8  # du début du tourbillon aux lunettes RA arrachées (s)
const PULL := 7.0  # vitesse d'aspiration des pépites (m/s)
const SWIRL := 3.5  # tourbillon autour du bloc (rad/s)
const SILENCE := 1.0  # arrêt net, puis l'explosion (s)
const CARD_AFTER := 3.0  # de l'explosion à la carte (s)

var trial: BossTrial
var w: MineFloor
var _spin: BossSpin
var _pulling := true


## Le tourbillon remplace l'explosion : dès la phase 2, dernier étage de la phase.
static func due(f: int) -> bool:
	return GameState.phase >= 2 and Economy.is_last_floor(f)


static func run(t: BossTrial) -> void:
	var v := BossVortex.new()
	v.trial = t
	v.w = t.w
	t.add_child(v)


func _ready() -> void:
	var worn := GameState.glasses()
	GameState.toolbox = "closed"  # les outils arrachés ne sont plus à soi : l'extracteur ne les rend pas
	_spin = BossSpin.run(trial, SPIN_UP)
	_spill()
	var near := trial.block.size * 0.55 if is_instance_valid(trial.block) else 1.0
	var strip := ToolStrip.run(w, self, _spin.center, near, SWIRL, SPIN_UP)
	strip.done.connect(_stop)
	if worn:  # les lunettes RA d'abord, avant les outils
		w.hud.ar.cut(GLASSES_AFTER)
		get_tree().create_timer(GLASSES_AFTER, false).timeout.connect(_glasses.bind(strip))


## Lunettes RA arrachées du nez, elles filent vers le bloc (ArOverlay.cut : leur affichage s'éteint). Mêmes pavés que celles
## d'un hologramme (HologramRig), un peu plus gros.
func _glasses(strip: ToolStrip) -> void:
	var it := Node3D.new()
	var dark := w.material(Color(0.1, 0.1, 0.12))
	for v in [[Vector3(0.2, 0.05, 0.025), Vector3.ZERO], [Vector3(0.015, 0.02, 0.13), Vector3(-0.1, 0.0, 0.07)],
			[Vector3(0.015, 0.02, 0.13), Vector3(0.1, 0.0, 0.07)]]:
		var part := MeshInstance3D.new()
		part.mesh = Shapes.box(v[0])
		part.material_override = dark
		part.position = v[1]
		it.add_child(part)
	var cam := w.player.cam
	strip.throw(it, cam.global_position - cam.global_basis.z * 0.45)
	it.global_basis = cam.global_basis


## Les pépites portées (gants, aspistolet, seau) tombent dans le courant.
func _spill() -> void:
	var p := w.player
	var at := p.global_position + Vector3.UP * 1.1
	for f in p.held:
		f.linear_velocity = Vector3.UP * 2.0
	p.held.clear()
	for m in GameState.inventory.keys():
		while GameState.count(m) > 0:
			var k := mini(GameState.fuse(), GameState.count(m))
			var v := 0.0
			for i in k:
				v += GameState.take(m)
			w.spawn_fragment(m, v, at, Vector3.UP * 2.0, k)
	for m in GameState.bucket.keys():
		while GameState.bucket.has(m):
			w.spawn_fragment(m, GameState.spill(m), at, Vector3.UP * 2.0)


func _process(delta: float) -> void:
	if _pulling:
		_pull(_spin.center(), delta)


## Pépites de la salle aspirées en spirale, avalées par le bloc.
func _pull(c: Vector3, delta: float) -> void:
	for f in w.pool:
		if not f.active:
			continue
		var to := c - f.global_position
		if to.length() < trial.block.size * 0.6:
			f.deactivate()
			continue
		var swirl := Vector3.UP.cross(to).normalized() * SWIRL
		f.linear_velocity = f.linear_velocity.lerp(to.normalized() * PULL + swirl, minf(1.0, 3.0 * _spin.k * delta))


## Arrêt net, silence, puis l'explosion sans butin, la caisse et la carte.
func _stop() -> void:
	_pulling = false
	_spin.stop()
	trial.lights.paint(Color(0.05, 0.0, 0.0))
	await get_tree().create_timer(SILENCE, false).timeout
	trial.won(false)
	Toolbox.place(w, trial.floor_num)
	if GameState.phase == 2:
		get_tree().create_timer(CARD_AFTER, false).timeout.connect(func():
			if is_instance_valid(w):
				InfoTips.story(w, "repair"))
	queue_free()
