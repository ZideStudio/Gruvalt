class_name ControlRoom
extends Node3D
## L'étage de maintenance est en fait une salle de monitoring, bien éclairée et déserte, vue par la baie vitrée à chaque
## trajet de la phase 3, et pendant toutes les chutes, dès la fin de la phase 1 (CrashShaft). Au centre, la trappe fermée de l'extracteur et les blocs
## de l'étage du dessous (ControlPile) ; à gauche, le convoyeur géant et sa machine (ControlBelt, ControlParts) ; à droite,
## le grand écran de suivi de tous les joueurs (ControlScreen) ; partout ailleurs, des bureaux (ControlDesks).
## Montrée et animée seulement quand la cabine passe devant. Pur décor, sans collision. Repère : celui de l'étage,
## posé sur le plafond de la salle.

const FLOOR := MineFloor.HEIGHT + 0.5  # sol de la salle de monitoring, en coordonnées de l'étage
const BAY := Elevator.LANDING_W / 2  # demi-largeur de la baie, à toutes les phases (RoomBuilder) et pendant la chute (CrashShaft)
const PANEL := Vector2(10.67, 4.0)  # grand écran (m)
const PANEL_AT := Vector3(-8.6, 3.7, -10.8)
const PANEL_YAW := -0.5  # tourné vers la baie
const PROJECTOR_X := 8.5
const NEAR := Vector2(-4.5, 2.8)  # la cabine est devant : son plancher, sous le sol de la salle, au-dessus de son plafond (m)

var f := 0
var boss := false
var pile := ControlPile.new()
var belt := ControlBelt.new()
var _kit: ControlKit
var _cabin: Node3D
var _player: Player
var _tall := 0.0  # hauteur sous plafond
var _spill: OmniLight3D  # lueur de la salle dans la cabine, à sa hauteur


## Vrai en phase 3 : aux trajets, les étages de maintenance montrent ce qu'ils sont.
static func on() -> bool:
	return Economy.phase >= 3


static func projector_z(lane: float) -> float:
	return -(lane + 3.0)


## Salle de l'étage f, sous parent (son repère) ; shell : avec ses murs (chute), sinon RoomBuilder les a bâtis.
static func build(w: MineFloor, parent: Node3D, f: int, shell := false) -> ControlRoom:
	var c := ControlRoom.new()
	c.f = f
	c.boss = Economy.is_boss(f)
	c.position.y = FLOOR
	c._make(w, shell)
	parent.add_child(c)
	return c


func _make(w: MineFloor, shell: bool) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE  # l'étage quitté est figé, mais on passe encore devant sa salle
	_kit = ControlKit.of(w)
	_cabin = w.elevator.cabin
	_player = w.player
	var r := MineFloor.ROOM_HALF
	var n := Economy.grid_size(f)
	_tall = Shaft.roof(f) - FLOOR
	var half := Extractor.reach(f, n, r)
	var lane := (ceilf(Economy.boss(f).size) if boss else maxf(n, 5)) * ControlPile.SCALE / 2 + 0.35
	var x0 := half + 0.95
	_kit.batch("%d %s %.2f" % [n, boss, lane], _fill.bind(w, half, lane, x0, r, _tall)).show(self)
	if shell:
		var gap := Shaft.gap(f) - FLOOR - 0.5
		_kit.batch("shell %s" % boss, func(b: ControlBatch): ControlParts.shell(w, b, r, _tall, gap)).show(self)
	add_child(pile)
	pile.setup(_kit, f, boss)
	add_child(belt)
	belt.setup(_kit, f, pile, x0, lane, boss)
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = PANEL
	panel.mesh = quad
	panel.material_override = _kit.panel_mat
	panel.transform = _panel() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.01))
	panel.layers = MineFloor.DARK
	add_child(panel)
	_lights(w)
	visible = false


static func _panel() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PANEL_YAW) * Basis(Vector3.RIGHT, -0.03), PANEL_AT)


static func _fill(b: ControlBatch, w: MineFloor, half: float, lane: float, x0: float, r: float, tall: float) -> void:
	var desks := ControlDesks.new(w, b)
	var x1 := ControlBelt.machine_x(x0)
	ControlParts.hatch(w, b, half)
	ControlParts.belt(w, b, x0, x1, lane)
	ControlParts.machine(w, b, x1, lane, tall, desks.rng)
	ControlParts.projector(w, b, Vector3(PROJECTOR_X, 0, projector_z(lane)))
	ControlParts.frame(w, b, _panel(), PANEL, tall)
	desks.fill(half, lane, r)
	desks.walls(r, tall)


## Lumière froide des bandeaux, plus chaude devant la pile ; rougie sur un étage de boss, sans cacher ses couleurs.
func _lights(w: MineFloor) -> void:
	var cold := Color(1.0, 0.42, 0.36) if boss else Color(0.6, 0.82, 1.0)
	var warm := Color(1.0, 0.66, 0.56) if boss else Color(1.0, 0.75, 0.45)
	var y := 8.5 if boss else _tall - 1.1
	var k := 1.35 if boss else 1.0  # plus haut, plus loin
	for l in [[Vector3(-5, y, -13), 14.0, 1.4, cold, 1], [Vector3(7, y, -13), 14.0, 1.4, cold, 1], [Vector3(0, y, -11.5), 15.0, 2.6, warm, 1],
			[Vector3(-13, y, 4), 15.0, 1.3, cold, 1], [Vector3(0, y, 13), 16.0, 1.2, cold, 2], [Vector3(-6, 3.4, -14.0), 8.0, 0.7, ControlKit.HOLO, 2]]:
		_omni(w, l[0], l[1] * k, l[2], l[3], l[4], MineFloor.DARK)
	if boss:  # de face, assez fort pour lire son visage noir sur sa roche sombre
		for s in [-1.0, 1.0]:
			_omni(w, Vector3(s * 4.5, 5.0, -13.0), 15.0, 3.4, warm, 1, MineFloor.DARK)
	_spill = _omni(w, Vector3(0, 2.2, -MineFloor.ROOM_HALF + 0.3), 4.0, 0.5, cold, 1, MineFloor.CABIN)


func _omni(w: MineFloor, at: Vector3, reach: float, energy: float, c: Color, detail: int, mask: int) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 0.7
	l.light_energy = energy
	l.light_color = c
	l.light_cull_mask = mask
	l.light_volumetric_fog_energy = 0.0
	add_child(l)
	if detail > 1:
		w.look.detail(l, detail)
	return l


func _process(delta: float) -> void:
	var dy := _cabin.global_position.y - global_position.y
	var near := dy > NEAR.x and dy < _tall + NEAR.y or _visited()
	if near != visible:
		visible = near
		pile.wake(near, f)
	if near:
		_spill.position.y = clampf(dy + 1.5, 1.0, _tall - 1.0)
		_kit.seen()
		belt.tick(delta)


## Le joueur y marche (console `maintenance`) : elle reste allumée, cabine absente.
func _visited() -> bool:
	var up := _player.global_position.y - global_position.y
	return up > -0.5 and up < _tall and _player.global_position.z > 0.0
