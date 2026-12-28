class_name ControlParts
extends RefCounted
## Gros décor fixe de la salle de monitoring (ControlRoom), mis en lots (ControlBatch) : cadre de la trappe, convoyeur
## géant (celui du tri des déchets, SortParts, en bien plus gros), portique et corps de la machine à blocs, socle
## du projecteur, cadre du grand écran ; et la coque nue d'un étage vu pendant la chute (ElevatorCrash).

const YELLOW := Color(0.85, 0.65, 0.1)


## Trappe de demi-côté half, fermée : deux battants de tôle larmée, leur joint, un cadre rayé, des vérins.
static func hatch(w: MineFloor, b: ControlBatch, half: float) -> void:
	var plate := w.surface("plate", Color(0.3, 0.3, 0.32), false, true)
	var hazard := w.surface("hazard", Color(1, 1, 1), false, true)
	var iron := w.surface("iron", Color(0.22, 0.22, 0.24), false, true)
	for s in [-1.0, 1.0]:
		b.box(plate, Vector3(half - 0.03, 0.08, half * 2), Vector3(s * half / 2, ControlPile.PLATE - 0.04, 0))
		b.box(hazard, Vector3(0.3, 0.14, half * 2 + 0.6), Vector3(s * (half + 0.15), 0.07, 0))
		b.box(hazard, Vector3(half * 2, 0.14, 0.3), Vector3(0, 0.07, s * (half + 0.15)))
		for k in maxi(2, int(half / 1.5)):  # vérins des battants, sur le cadre
			var z := lerpf(-half + 0.8, half - 0.8, k / float(maxi(1, maxi(2, int(half / 1.5)) - 1)))
			b.box(iron, Vector3(0.5, 0.22, 0.3), Vector3(s * (half + 0.5), 0.11, z))


## Convoyeur de demi-largeur lane, de la trappe (bord x0) à la machine (axe x1) : bande, flancs, pieds, rouleaux,
## moteurs, barrière jaune au bout.
static func belt(w: MineFloor, b: ControlBatch, x0: float, x1: float, lane: float) -> void:
	var steel := w.surface("steel", Color(0.4, 0.42, 0.45), false, true)
	var iron := w.surface("iron", Color(0.2, 0.2, 0.22), false, true)
	var hazard := w.surface("hazard", Color(1, 1, 1), false, true)
	var yellow := w.material(YELLOW, false, true)
	var y := ControlBelt.TOP
	var end := x1 + 1.4
	var mid := (x0 + end) / 2
	var span := end - x0
	b.box(w.material(Color(0.05, 0.05, 0.055), false, true), Vector3(span, 0.1, lane * 2), Vector3(mid, y - 0.05, 0))
	b.box(iron, Vector3(span - 0.6, 0.25, lane * 2 - 0.5), Vector3(mid, y - 0.28, 0))
	for x in [x0 - 0.08, end + 0.08]:  # rouleaux de bout : pavés à pans
		b.box(steel, Vector3(0.3, 0.3, lane * 2), Vector3(x, y - 0.16, 0))
		b.box(steel, Vector3(0.3, 0.3, lane * 2), Vector3(x, y - 0.16, 0), Transform3D.IDENTITY, Basis(Vector3.BACK, PI / 4))
	for s in [-1.0, 1.0]:
		b.box(steel, Vector3(span + 0.3, 0.36, 0.14), Vector3(mid, y - 0.04, s * (lane + 0.09)))
		b.box(hazard, Vector3(span + 0.3, 0.1, 0.03), Vector3(mid, y + 0.06, s * (lane + 0.175)))
		var count := maxi(2, int(span / 1.7) + 1)
		for k in count:
			var x := lerpf(x0 + 0.25, end - 0.25, k / float(count - 1))
			b.box(iron, Vector3(0.2, y - 0.2, 0.2), Vector3(x, (y - 0.2) / 2, s * (lane - 0.05)))
			b.box(iron, Vector3(0.4, 0.05, 0.4), Vector3(x, 0.025, s * (lane - 0.05)))
		b.box(w.surface("machine", Color(0.75, 0.4, 0.1), false, true), Vector3(0.9, 0.5, 0.45), Vector3(x0 + 0.9, y - 0.35, s * (lane + 0.4)))
		b.box(yellow, Vector3(0.14, 1.5, 0.14), Vector3(x0 - 0.05, 0.75, s * (lane + 0.3)))
	b.box(yellow, Vector3(0.12, 0.14, lane * 2 + 0.7), Vector3(x0 - 0.05, y + 0.42, 0), Transform3D.IDENTITY, Basis(Vector3.RIGHT, 0.006))


## Machine à blocs, à cheval sur le convoyeur en x : deux tours, une poutre où courent les têtes, un corps massif
## derrière, jusqu'au plafond (tall) par ses gaines ; voyants et écrans tournés vers la gaine.
static func machine(w: MineFloor, b: ControlBatch, x: float, lane: float, tall: float, rng: RandomNumberGenerator) -> void:
	var body := w.surface("machine", Color(0.3, 0.34, 0.37), false, true)
	var orange := w.surface("machine", Color(0.8, 0.42, 0.1), false, true)
	var iron := w.surface("iron", Color(0.2, 0.2, 0.22), false, true)
	var hazard := w.surface("hazard", Color(1, 1, 1), false, true)
	var glow := w.material(ControlKit.HOLO, true, true)
	var rail := ControlBelt.RAIL
	for s in [-1.0, 1.0]:
		var z: float = s * (lane + 0.85)
		b.box(body, Vector3(1.5, rail + 0.3, 0.9), Vector3(x, (rail + 0.3) / 2, z))
		b.box(hazard, Vector3(1.56, 0.4, 0.96), Vector3(x, 0.2, z))
		b.box(glow, Vector3(0.1, rail - 1.4, 0.05), Vector3(x - 0.5, rail / 2 + 0.4, z - 0.46))
		b.box(glow, Vector3(0.05, rail - 1.4, 0.1), Vector3(x - 0.76, rail / 2 + 0.4, z))
	var tower := Transform3D(Basis.IDENTITY, Vector3(x + 0.15, 0, -(lane + 0.85) - 0.46))
	b.screen(ControlShaders.Kind.BARS, Vector2(0.8, 0.5), Vector3(0, 2.3, -0.02), tower, rng)
	b.screen(ControlShaders.Kind.LOG, Vector2(0.8, 0.5), Vector3(0, 1.7, -0.02), tower, rng)
	b.screen(ControlShaders.Kind.LEDS, Vector2(0.8, 0.8), Vector3(0, 0.95, -0.02), tower, rng)
	b.box(orange, Vector3(0.9, 0.5, lane * 2 + 2.7), Vector3(x, rail + 0.3, 0))
	b.box(iron, Vector3(0.3, 0.1, lane * 2 + 0.8), Vector3(x, rail, 0))
	# Corps : avale la bande, sort les rangées finies.
	var back := x + 2.9
	b.box(body, Vector3(2.9, 3.0, lane * 2 + 1.6), Vector3(back, ControlBelt.TOP + 2.25, 0))
	b.box(iron, Vector3(2.7, ControlBelt.TOP + 0.8, lane * 2 + 1.4), Vector3(back, (ControlBelt.TOP + 0.8) / 2, 0))
	b.box(w.material(Color.BLACK, false, true), Vector3(0.04, 1.2, lane * 2 - 0.2), Vector3(back - 1.46, ControlBelt.TOP + 0.6, 0))
	b.box(glow, Vector3(0.05, 0.06, lane * 2), Vector3(back - 1.47, ControlBelt.TOP + 1.25, 0))
	b.box(hazard, Vector3(0.05, 0.18, lane * 2 + 1.5), Vector3(back - 1.46, ControlBelt.TOP + 1.42, 0))
	var face := Transform3D(Basis.IDENTITY, Vector3(back, 0, -(lane + 0.8)))
	b.screen(ControlShaders.Kind.GRAPH, Vector2(1.2, 0.9), Vector3(-0.66, 3.6, -0.02), face, rng)
	b.screen(ControlShaders.Kind.CAMERA, Vector2(1.2, 0.9), Vector3(0.66, 3.6, -0.02), face, rng)
	b.screen(ControlShaders.Kind.LEDS, Vector2(2.5, 0.9), Vector3(0, 2.5, -0.02), face, rng)
	var pipes := maxi(2, int(lane))
	for k in pipes:
		var z := lerpf(-lane + 0.4, lane - 0.4, k / float(pipes - 1))
		var from := ControlBelt.TOP + 3.7
		b.box(iron, Vector3(0.55, tall - from, 0.55), Vector3(back + rng.randf_range(-0.5, 0.5), (tall + from) / 2, z), Transform3D.IDENTITY, Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)))
		b.box(orange, Vector3(0.7, 0.12, 0.7), Vector3(back, tall - 0.3, z))


## Socle du projecteur d'hologramme, en p.
static func projector(w: MineFloor, b: ControlBatch, p: Vector3) -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.08), p)
	b.box(w.surface("machine", Color(0.3, 0.34, 0.37), false, true), Vector3(1.7, 0.35, 1.7), Vector3(0, 0.175, 0), at)
	b.box(w.surface("hazard", Color(1, 1, 1), false, true), Vector3(1.76, 0.08, 1.76), Vector3(0, 0.3, 0), at)
	b.box(w.material(ControlKit.HOLO, true, true), Vector3(0.7, 0.04, 0.7), Vector3(0, 0.37, 0), at)


## Cadre du grand écran, pendu au plafond par deux bras.
static func frame(w: MineFloor, b: ControlBatch, at: Transform3D, size: Vector2, tall: float) -> void:
	var iron := w.surface("iron", Color(0.14, 0.14, 0.16), false, true)
	b.box(iron, Vector3(size.x + 0.24, size.y + 0.24, 0.2), Vector3(0, 0, 0.12), at)
	for s in [-1.0, 1.0]:
		var up := tall - at.origin.y
		b.box(iron, Vector3(0.22, up, 0.22), Vector3(s * size.x * 0.3, up / 2, 0.3), at)
		b.box(w.material(ControlKit.HOLO, true, true), Vector3(0.04, size.y, 0.06), Vector3(s * (size.x / 2 + 0.07), 0, 0), at)


## Coque nue, pour la chute : sol, plafond, murs, et celui de la gaine percé de la baie (RoomBuilder la bâtit
## autrement). gap : hauteur jusqu'à la dalle de l'étage du dessus.
static func shell(w: MineFloor, b: ControlBatch, r: float, tall: float, gap: float) -> void:
	var wall := w.surface("wall", Color(0.32, 0.31, 0.3), false, true)
	var slab := w.surface("ceiling", Color(0.32, 0.31, 0.3), false, true)
	b.box(slab, Vector3(r * 2 + 0.9, 0.4, r * 2 + 0.9), Vector3(0, -0.2, 0))
	b.box(slab, Vector3(r * 2 + 0.9, 0.2, r * 2 + 0.9), Vector3(0, tall + 0.1, 0))
	b.box(wall, Vector3(r * 2 + 1, tall, 0.5), Vector3(0, tall / 2, r + 0.25))
	var bay := ControlRoom.BAY
	for s in [-1.0, 1.0]:
		b.box(wall, Vector3(0.5, tall, r * 2 + 1), Vector3(s * (r + 0.25), tall / 2, 0))
		b.box(wall, Vector3(r - bay, gap, 0.5), Vector3(s * (r + bay) / 2, gap / 2, -(r + 0.25)))
	b.box(wall, Vector3(bay * 2, 0.5, 0.5), Vector3(0, 0.25, -(r + 0.25)))
	b.box(wall, Vector3(bay * 2, gap - tall + 0.5, 0.5), Vector3(0, (gap + tall - 0.5) / 2, -(r + 0.25)))
