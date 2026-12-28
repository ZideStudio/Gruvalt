class_name ControlDesks
extends RefCounted
## Mobilier de la salle de monitoring (ControlRoom), mis en lots (ControlBatch) : des dizaines de bureaux tournés vers la
## grille (écrans face à la gaine : on les lit depuis la cabine), clavier, souris, tasse, chaise vide ; baies de serveurs
## contre le mur du fond, murs d'écrans de caméras, chemins de câbles et bandeaux du plafond. Personne nulle part.
## Repère : celui de l'étage, hauteurs comptées du sol de la salle de monitoring (y = 0).

const PITCH := Vector2(2.35, 2.5)  # écart entre deux bureaux (m)
const TOP := 0.74  # hauteur du plateau
const DESK := Vector2(1.75, 0.8)
const AISLE := 1.5  # demi-largeur de l'allée devant la baie vitrée, sans bureau

var b: ControlBatch
var rng := RandomNumberGenerator.new()
var metal: Material
var wood: Material
var plastic: Material
var fabric: Material
var light: Material


func _init(w: MineFloor, batch: ControlBatch) -> void:
	b = batch
	rng.seed = 4177  # la même salle à tous les étages : l'administration ne fait pas de jaloux
	metal = w.surface("iron", Color(0.2, 0.21, 0.23), false, true)
	wood = w.surface("enamel", Color(0.46, 0.47, 0.46), false, true)
	plastic = w.material(Color(0.07, 0.075, 0.085), false, true)
	fabric = w.surface("fabric", Color(0.16, 0.2, 0.24), false, true)
	light = w.material(Color(0.55, 0.85, 1.0), true, true)


## Bureaux partout où rien d'autre ne tient. half : demi-côté de la trappe ; lane : demi-largeur du convoyeur, à
## gauche (+x) ; r : demi-côté de la salle.
func fill(half: float, lane: float, r: float) -> void:
	var x := -r + 1.9
	while x < r - 1.4:
		var z := -r + 2.4
		while z < r - 2.6:
			if _free(Vector2(x, z), half, lane, r):
				desk(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)),
					Vector3(x + rng.randf_range(-0.12, 0.12), 0, z + rng.randf_range(-0.12, 0.12))))
			z += PITCH.y
		x += PITCH.x


static func _free(p: Vector2, half: float, lane: float, r: float) -> bool:
	if absf(p.x) < half + 1.7 and absf(p.y) < half + 1.6:  # trappe et sa bande rayée
		return false
	if p.x > 0.0 and absf(p.y) < lane + 2.6:  # convoyeur, machine et leur allée
		return false
	if absf(p.x) < AISLE + 0.9 and p.y < 0.0:  # l'allée, face à la baie vitrée
		return false
	var near := Vector2(p.x - ControlRoom.PROJECTOR_X, p.y - ControlRoom.projector_z(lane))
	if near.length() < 2.3:  # le projecteur d'hologramme
		return false
	var panel := ControlRoom._panel().affine_inverse() * Vector3(p.x, ControlRoom.PANEL_AT.y, p.y)
	return absf(panel.x) > ControlRoom.PANEL.x / 2 + 1.0 or absf(panel.z - 0.2) > 1.1  # sous le grand écran


## Un poste : plateau et pieds, un à trois écrans, clavier, souris, parfois une tasse ou des feuilles, sa chaise du
## côté de la gaine, poussée n'importe comment.
func desk(at: Transform3D) -> void:
	b.box(wood, Vector3(DESK.x, 0.05, DESK.y), Vector3(0, TOP, 0), at)
	for s in [-1.0, 1.0]:
		b.box(metal, Vector3(0.05, TOP, DESK.y * 0.85), Vector3(s * (DESK.x / 2 - 0.08), TOP / 2, 0), at)
	b.box(metal, Vector3(DESK.x - 0.2, 0.35, 0.03), Vector3(0, TOP - 0.22, DESK.y / 2 - 0.06), at)
	if rng.randf() < 0.6:  # caisson, ou tour posée au sol
		b.box(plastic, Vector3(0.24, 0.5, 0.5), Vector3(DESK.x / 2 - 0.28, 0.27, 0.05), at)
	var count: int = [1, 2, 2, 3][rng.randi() % 4]
	var wide := 0.52 if count == 3 else (0.66 if count == 2 else 0.95)
	for k in count:
		var off := k - (count - 1) / 2.0
		var turn := Basis(Vector3.UP, off * -0.28 + rng.randf_range(-0.05, 0.05))
		monitor(at * Transform3D(turn, Vector3(off * (wide + 0.03), TOP, 0.17 - absf(off) * 0.06)), Vector2(wide, wide * 0.6))
	b.box(plastic, Vector3(0.5, 0.025, 0.18), Vector3(-0.08, TOP + 0.038, -0.2), at)
	b.screen(ControlShaders.Kind.KEYS, Vector2(0.48, 0.16), Vector3(-0.08, TOP + 0.053, -0.2), at, rng, true)
	b.box(plastic, Vector3(0.07, 0.03, 0.11), Vector3(-0.46, TOP + 0.04, -0.2 + rng.randf_range(-0.04, 0.04)), at, Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)))
	if rng.randf() < 0.45:
		b.box(wood, Vector3(0.07, 0.09, 0.07), Vector3(0.55, TOP + 0.07, -0.15), at, Basis(Vector3.UP, rng.randf()))
	if rng.randf() < 0.5:
		b.box(wood, Vector3(0.21, 0.015, 0.29), Vector3(0.62, TOP + 0.033, -0.2 + rng.randf_range(-0.05, 0.05)), at, Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
	_chair(at * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)), Vector3(rng.randf_range(-0.2, 0.2), 0, -0.75 + rng.randf_range(-0.15, 0.1))))


## Écran sur son pied, face à la gaine.
func monitor(at: Transform3D, size: Vector2) -> void:
	var y := 0.14 + size.y / 2
	b.box(plastic, Vector3(0.22, 0.02, 0.16), Vector3(0, 0.035, 0.02), at)
	b.box(plastic, Vector3(0.05, 0.16, 0.04), Vector3(0, 0.11, 0.04), at)
	b.box(plastic, Vector3(size.x, size.y, 0.04), Vector3(0, y, 0), at)
	b.screen((rng.randi() % 4) as ControlShaders.Kind, size - Vector2(0.04, 0.04), Vector3(0, y, -0.023), at, rng)


func _chair(at: Transform3D) -> void:
	b.box(plastic, Vector3(0.44, 0.04, 0.06), Vector3(0, 0.05, 0), at)
	b.box(plastic, Vector3(0.06, 0.04, 0.44), Vector3(0, 0.05, 0), at)
	b.box(metal, Vector3(0.05, 0.38, 0.05), Vector3(0, 0.25, 0), at)
	b.box(fabric, Vector3(0.46, 0.07, 0.44), Vector3(0, 0.46, 0), at)
	b.box(fabric, Vector3(0.42, 0.5, 0.06), Vector3(0, 0.8, -0.22), at, Basis(Vector3.RIGHT, 0.1))


## Murs : baies de serveurs au fond, derrière la machine (+x) et à droite (-x), écrans de caméras au-dessus ; plafond :
## chemins de câbles et bandeaux. tall : hauteur libre.
func walls(r: float, tall: float) -> void:
	for side in [Transform3D(Basis.IDENTITY, Vector3(0, 0, r - 0.42)), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(r - 0.42, 0, 0)),
			Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-r + 0.42, 0, 0))]:
		var x := -r + 1.3
		while x < r - 1.0:
			var at: Transform3D = side * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3(x, 0, 0))
			b.box(plastic, Vector3(0.95, 2.1, 0.7), Vector3(0, 1.05, 0), at)
			b.screen(ControlShaders.Kind.LEDS, Vector2(0.8, 1.9), Vector3(0, 1.05, -0.356), at, rng)
			x += 1.02
		x = -r + 1.9
		while x < r - 1.6:
			var at: Transform3D = side * Transform3D(Basis(Vector3.RIGHT, -0.04) * Basis(Vector3.BACK, rng.randf_range(-0.012, 0.012)), Vector3(x, 3.2, 0.05))
			for k in clampi(int((tall - 2.6) / 1.5), 1, 4):  # autant de rangs que la hauteur en permet
				b.box(plastic, Vector3(2.2, 1.4, 0.1), Vector3(0, k * 1.46, 0), at)
				b.screen(ControlShaders.Kind.CAMERA if k % 2 == 0 else ControlShaders.Kind.GRAPH, Vector2(2.08, 1.28), Vector3(0, k * 1.46, -0.056), at, rng)
			x += 2.3
	for k in 5:
		var x := (k - 2) * 7.4 + rng.randf_range(-0.2, 0.2)
		b.box(metal, Vector3(0.5, 0.08, r * 2 - 0.4), Vector3(x + 1.1, tall - 0.6, 0))
		b.box(light, Vector3(0.14, 0.04, r * 2 - 5.0), Vector3(x, tall - 0.05, 0), Transform3D.IDENTITY, Basis(Vector3.UP, rng.randf_range(-0.006, 0.006)))
