class_name RoomBuilder
extends RefCounted
## Géométrie d'un étage, en coordonnées de l'étage (salle centrée, mur de la gaine en z = -r) :
## salle, coque de l'étage de maintenance (son contenu : Maintenance), fenêtres, mobilier, postes.

static var _strip_mat: StandardMaterial3D

const STRIP_STEP := 5.5  # écart entre deux bandeaux
const STRIP_LIGHTS := 3  # omnis par bandeau (une seule dans les salles voisines)
const WINDOW_Y := 1.9  # milieu des fenêtres (1 m de haut)
const WINDOW_GAP := 1.4  # les fenêtres partent à cette distance du milieu du mur et s'arrêtent à autant des coins
const CALL_COLOR := Color(0.9, 0.6, 0.1)  # bouton d'appel de la porte palière
const CONCRETE := Color(0.32, 0.31, 0.3)  # couleur passée aux surfaces de la salle (leur teinte vient d'ArtStyle)


## Salle + dalles + mur de la gaine percé de la porte palière (Elevator.LANDING_W × DOOR_H) et de la vitre du
## l'étage de maintenance (HEIGHT + 1 jusqu'à son haut). open : murs latéraux percés des fenêtres (salles voisines
## visibles) ; skip : côté (-1 ou 1) sans mur latéral, celui d'une salle voisine, partagé avec la nôtre.
static func room(w: MineFloor, f: int, n: int, r: float, open := false, skip := 0) -> void:
	var boss := RoomSkin.prefix(w, f)  # salle d'un boss : noire et propre
	var concrete := w.surface(boss + "wall", CONCRETE)
	var ceiling := w.surface(boss + "ceiling", CONCRETE)
	var dark_wall := w.surface("wall", Color(0.32, 0.31, 0.3), false, true)
	var dark_ceiling := w.surface("ceiling", Color(0.32, 0.31, 0.3), false, true)
	var wide := r * 2 + 1
	var inset := wide - 0.1  # les dalles s'arrêtent dans l'épaisseur des murs : aucune face confondue avec eux
	var top := Shaft.gap(f) - 0.5
	var roof := Shaft.roof(f)
	var hw := Elevator.LANDING_W / 2
	var deck := MineFloor.HEIGHT + 0.5  # dessus du plafond : au-delà, l'étage de maintenance (calque sombre)
	w.box(w.level, Vector3(inset, 0.5, inset), Vector3(0, -0.25, 0), w.surface(boss + "floor", CONCRETE)) \
		.set_meta("room_floor", true)  # le sol de la salle (le détecteur le creuse)
	var slab := 0.5 if w.rival.is_empty() else 0.4  # voisine : dalle plus mince, sous le tunnel qui la traverse
	w.box(w.level, Vector3(inset, slab / 2, inset), Vector3(0, MineFloor.HEIGHT + slab / 4, 0), ceiling)
	dark(w, Vector3(inset, slab / 2, inset), Vector3(0, MineFloor.HEIGHT + slab * 0.75, 0), dark_ceiling)
	dark(w, Vector3(inset, top - roof, inset), Vector3(0, (top + roof) / 2, 0), dark_ceiling)
	# Mur droit (+x) percé, dans l'étage de maintenance, pour laisser passer les tapis roulants.
	var band := Maintenance.belt(f, n)
	var gap := band.x + 0.3
	var wx := r + 0.25
	var side := wide / 2 - gap
	if skip != -1:
		_side_wall(w, -wx, deck, r, concrete, open)
		dark(w, Vector3(0.5, roof - deck, wide), Vector3(-wx, (roof + deck) / 2, 0), dark_wall)
	if skip != 1:
		_side_wall(w, wx, deck, r, concrete, open)
		var slot := deck if ControlRoom.on() else deck + band.y  # haut de la fente des tapis (monitoring : mur plein)
		dark(w, Vector3(0.5, roof - slot, wide), Vector3(wx, (roof + slot) / 2, 0), dark_wall)
		for s in [] if ControlRoom.on() else [-1, 1]:
			dark(w, Vector3(0.5, band.y, side), Vector3(wx, MineFloor.HEIGHT + 0.5 + band.y / 2, s * (gap + side / 2)), dark_wall)
	var bay := ControlRoom.BAY if ControlRoom.on() else hw  # demi-largeur de la vitre de l'étage de maintenance
	for s in [-1, 1]:
		# Mur de la gaine en pans à arêtes franches : pas de joint visible au-dessus de la porte.
		w.box(w.level, Vector3(r - hw, deck, 0.5), Vector3(s * (r + hw) / 2, deck / 2, -(r + 0.25)), concrete)
		dark(w, Vector3(r - bay, roof - deck, 0.5), Vector3(s * (r + bay) / 2, (roof + deck) / 2, -(r + 0.25)), dark_wall)
	w.box(w.level, Vector3(r * 2, deck, 0.5), Vector3(0, deck / 2, r + 0.25), concrete)
	dark(w, Vector3(r * 2, roof - deck, 0.5), Vector3(0, (roof + deck) / 2, r + 0.25), dark_wall)
	var sill := MineFloor.HEIGHT + 1.0  # bas de la vitre de l'étage de maintenance
	w.box(w.level, Vector3(hw * 2, deck - Elevator.DOOR_H, 0.5), Vector3(0, (deck + Elevator.DOOR_H) / 2, -(r + 0.25)), concrete)
	dark(w, Vector3(bay * 2, sill - deck, 0.5), Vector3(0, (sill + deck) / 2, -(r + 0.25)), dark_wall)
	dark(w, Vector3(bay * 2, 0.5, 0.5), Vector3(0, roof - 0.25, -(r + 0.25)), dark_wall)
	w.outer_doors = []
	for s in [-1, 1]:
		var d := w.box(w.level, Vector3(hw, Elevator.DOOR_H, 0.12), Vector3(s * hw / 2, Elevator.DOOR_H / 2, -(r + 0.25)), w.surface("door", Color(0.2, 0.19, 0.18)))
		d.set_meta("closed_x", s * hw / 2)
		d.set_meta("open_x", s * (hw * 1.5 + 0.05))  # rentre de 5 cm dans le mur : aucune face confondue avec son bord
		w.outer_doors.append(d)
	var call := w.box(w.level, Vector3(0.15, 0.15, 0.06), Vector3(hw + 0.45, 1.45, -r + 0.03), w.material(CALL_COLOR, true))
	call.set_meta("press", "call")
	call.set_meta("out", Vector3.BACK)
	if w.rival.is_empty():
		w.call_button = call
	_exit_sign(w, r)
	FloorNumber.paint(w, f, r)
	# Au-dessus de la grille, l'extracteur (construit avec l'étage complet, pas avec les coques).
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, MineFloor.HEIGHT - 1, r - 2)
	fill.omni_range = r * 2
	fill.light_energy = 1.4
	fill.light_cull_mask = MineFloor.ROOM_LIGHTS
	w.level.add_child(fill)
	strips(w, Extractor.reach(f, n, r), r)
	if w.rival.is_empty() and w.rig.has("strip_lights"):  # éclairage d'ensemble : coloré par le boss, éteint par une épreuve
		w.rig.strip_lights.append(fill)


## Panneau « EXIT » au-dessus des portes palières, aux couleurs de la lampe de l'ascenseur (CabinLight.LAMP, selon la
## phase), texte blanc : il luit par son émission (le bloom) et une faible lampe.
static func _exit_sign(w: MineFloor, r: float) -> void:
	var sign := Node3D.new()
	sign.name = "ExitSign"  # noms du mobilier : AnomalyTrial les retrouve
	sign.position = Vector3(0, Elevator.DOOR_H + 0.6, -r + 0.07)  # centré sur la porte, seulement penché
	sign.rotation = Vector3(0.04, -0.02, 0.03)
	w.level.add_child(sign)
	var tone: Color = CabinLight.tone()[0]
	w.box(sign, Vector3(0.96, 0.36, 0.08), Vector3.ZERO, w.material(tone.darkened(0.4), true))
	w.box(sign, Vector3(0.84, 0.25, 0.01), Vector3(0, 0, 0.042), w.material(tone.darkened(0.6), true))
	var l := Label3D.new()
	l.text = w.tr("EXIT_SIGN")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.font = UiKit.TEXT_FONT
	l.font_size = UiKit.size(64)
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.position.z = 0.05
	sign.add_child(l)
	if not w.rival.is_empty():  # salle voisine : derrière les vitres dépolies, la lampe ne se verrait pas
		return
	# Lueur à peine perceptible sur le mur et le sol autour ; décollée du mur et peu atténuée, pour une tache
	# diffuse plutôt qu'un point chaud. Hors de RoomLights : éclairage de secours, il reste allumé pendant une épreuve.
	var glow := OmniLight3D.new()
	glow.name = "ExitGlow"
	glow.position = Vector3(0, Elevator.DOOR_H + 0.45, -r + 0.6)
	glow.omni_range = 4.5
	glow.omni_attenuation = 0.5
	glow.light_energy = 0.3
	glow.light_color = tone
	glow.light_cull_mask = MineFloor.ROOM_LIGHTS  # pas au travers de la cabine fermée
	glow.light_specular = 0.1
	glow.light_volumetric_fog_energy = 0.0
	w.level.add_child(glow)


## Pavé de l'étage de maintenance : calque sombre, seule sa lampe l'éclaire.
static func dark(w: MineFloor, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := w.box(w.level, size, pos, mat)
	(body.get_child(0) as MeshInstance3D).layers = MineFloor.DARK
	return body


## Mur latéral jusqu'à top. open : percé de ses deux fenêtres, en pans à arêtes franches (pas de joint visible).
static func _side_wall(w: MineFloor, x: float, top: float, r: float, mat: Material, open: bool) -> void:
	var wide := r * 2 + 1
	if not open:
		w.box(w.level, Vector3(0.5, top, wide), Vector3(x, top / 2, 0), mat)
		return
	var lo := WINDOW_Y - 0.5
	var hi := WINDOW_Y + 0.5
	w.box(w.level, Vector3(0.5, lo, wide), Vector3(x, lo / 2, 0), mat)
	w.box(w.level, Vector3(0.5, top - hi, wide), Vector3(x, (top + hi) / 2, 0), mat)
	var far := r - WINDOW_GAP
	for seg in [[-r - 0.5, -far], [-WINDOW_GAP, WINDOW_GAP], [far, r + 0.5]]:
		w.box(w.level, Vector3(0.5, 1.0, seg[1] - seg[0]), Vector3(x, WINDOW_Y, (seg[0] + seg[1]) / 2), mat)


## Bandeaux lumineux au plafond, perpendiculaires au mur de la gaine et répartis sur toute la largeur de part et
## d'autre de l'extracteur (demi-largeur reach, il éclaire la grille), dans les deux modes de rendu. Quelques omnis
## sans ombre par bandeau, sous le plafond, à décroissance douce : la lumière se fond d'un bandeau à l'autre. Dans
## notre salle, matériau et lampes notés dans w.rig (RoomLights : le boss les colore, une épreuve les éteint).
static func strips(w: MineFloor, reach: float, r: float) -> void:
	if _strip_mat == null:
		_strip_mat = StandardMaterial3D.new()
		_strip_mat.albedo_color = Color(0.85, 0.95, 1.0)
		_strip_mat.emission_enabled = true
		_strip_mat.emission = Color(0.85, 0.95, 1.0)
		_strip_mat.emission_energy_multiplier = 4.0
	var length := r * 2 - 3.0
	var lights := STRIP_LIGHTS if w.rival.is_empty() or w.rival.get("lit", false) else 1  # lit : éclairée comme la nôtre
	var strip := Shapes.box(Vector3(0.3, 0.06, length))
	var mat := _strip_mat
	var own := w.rival.is_empty()
	if own:
		mat = _strip_mat.duplicate()
		w.rig.strip = mat
		w.rig.strip_lights = []
	var x := reach + 1.75
	while x < r - 1.0:
		for s in [-1, 1]:
			var mi := MeshInstance3D.new()
			mi.mesh = strip
			mi.material_override = mat
			mi.position = Vector3(s * x, MineFloor.HEIGHT - 0.03, 0)
			mi.rotation.y = w.rng.randf_range(-0.004, 0.004)  # pas tout à fait droits
			w.level.add_child(mi)
			for k in lights:
				var l := OmniLight3D.new()
				l.position = Vector3(s * x, MineFloor.HEIGHT - 2.0, -length / 2 + (k + 0.5) * length / lights)
				l.omni_range = MineFloor.HEIGHT + 6.0
				l.omni_attenuation = 0.5
				l.light_energy = 0.9 / lights
				l.light_volumetric_fog_energy = 0.0  # chaque lampe dans la brume coûte : seuls les projecteurs de la grille y tracent des rayons
				l.light_cull_mask = MineFloor.ROOM_LIGHTS
				l.light_color = _strip_mat.emission
				w.level.add_child(l)
				if own:
					w.rig.strip_lights.append(l)
		x += STRIP_STEP


## Fenêtre (1 m de haut) dans un cadre en fonte : clear, vitre dépolie et sale posée dans l'ouverture du mur
## (on devine la salle voisine) ; sinon verre sans tain, plaqué sur le mur plein (WindowGlass). Les grandes sont
## recoupées par des montants tous les 3 m environ.
static func window(w: MineFloor, pos: Vector3, width := 2.8, clear := true) -> void:
	var along := Vector3(0, 0, 1)
	var normal := Vector3(-signf(pos.x), 0, 0)
	var glass := w.box(w.level, Vector3(0.04, 1.0, width), pos, WindowGlass.frosted(w) if clear else WindowGlass.dark())
	glass.set_meta("window", width)  # AnomalyDecor : vitre à murer ou à nettoyer
	var iron := w.material(Color(0.1, 0.1, 0.11))
	for s in [-1, 1]:
		w.box(w.level, Vector3(0.08, 0.07, width + 0.14), pos + Vector3.UP * s * 0.535 + normal * 0.02, iron)
		w.box(w.level, Vector3(0.08, 1.0, 0.07), pos + along * s * (width / 2 + 0.035) + normal * 0.02, iron)
	var panes := maxi(1, roundi(width / 3.0))
	for k in range(1, panes):
		w.look.detail(w.box(w.level, Vector3(0.07, 1.0, 0.05), pos + along * (-width / 2 + k * width / panes) + normal * 0.02, iron), 1)


## Les deux coins côté écran (+z) : un lit en fer contre le mur du terminal (+x), et des toilettes en inox
## à la même place de l'autre côté, contre le mur du collecteur (-x).
static func furniture(w: MineFloor, r: float) -> void:
	var iron := w.surface("iron", Color(0.2, 0.2, 0.22))
	# Imperfections voulues : rien n'est tout à fait droit ni collé au mur.
	var bed := Node3D.new()
	bed.name = "Bed"
	bed.position = Vector3(r - 1.12, 0, r - 2.26)
	bed.rotation.y = 0.035
	w.level.add_child(bed)
	w.box(bed, Vector3(1.9, 0.64, 4.0), Vector3(0, 0.32, 0), iron)
	var mattress := w.box(bed, Vector3(1.76, 0.28, 3.8), Vector3(0.04, 0.78, -0.02), w.surface("fabric", Color(0.62, 0.6, 0.55)))
	mattress.rotation.y = -0.02
	var pillow := w.box(bed, Vector3(1.2, 0.2, 0.7), Vector3(-0.08, 1.0, 1.4), w.surface("fabric", Color(0.75, 0.74, 0.7)))
	pillow.rotation = Vector3(0.03, 0.09, 0)
	pillow.name = "Pillow"
	var blanket := w.box(bed, Vector3(1.8, 0.1, 2.4), Vector3(0.06, 0.96, -0.68), w.surface("fabric", Color(0.22, 0.27, 0.22)))
	blanket.rotation.y = 0.04
	blanket.name = "Blanket"
	var spot := Bed.new()  # plaque au-dessus du lit : seule à répondre au réticule
	bed.add_child(spot)
	spot.setup(w, Vector3(1.9, 0, 4.0), Vector3(0, 1.12, 0))
	var wc := Toilet.new()
	wc.name = "Toilet"
	wc.position = Vector3(-r + 0.06, 0, r - 0.62)  # hors de la fenêtre voisine
	wc.rotation.y = PI / 2 - 0.05  # cuvette vers la salle, un peu de biais
	w.level.add_child(wc)
	wc.setup(w)


## Postes et mobilier d'un étage complet (pas des coques) : collecteur, grand écran, lit et toilettes,
## micro-ondes et robinet, machine à sous, fenêtres, borne (stockage, terminal, livraison). Renvoie le collecteur.
static func stations(w: MineFloor, r: float) -> Collector:
	var collector := Collector.new()
	collector.position = Vector3(-r, 0, 0)
	collector.rotation.y = PI / 2  # adossé au mur gauche, ouverture vers la salle
	w.level.add_child(collector)
	collector.setup(w)
	var board := Board.new()
	var screen := Board.fit(r)
	board.position = Vector3(0, Board.BOTTOM + screen.y / 2, r - Board.DEPTH - Board.GAP)  # devant le mur, LED derrière
	board.rotation.y = PI  # face à la salle
	w.level.add_child(board)
	board.setup(w, screen)
	if w.rival.is_empty():
		w.board = board
	furniture(w, r)
	# De part et d'autre de l'ascenseur, vus de la salle : le micro-ondes et l'arrivée d'eau à gauche, la machine
	# à sous à droite (un peu de biais, décollée du mur).
	var oven := Microwave.new()
	oven.name = "Microwave"
	oven.position = Vector3(-(Elevator.LANDING_W / 2 + 2.2), 1.45, -r - 0.02)  # dos enfoncé dans le mur : ni face confondue, ni mince jour qui clignote
	w.level.add_child(oven)
	oven.setup(w)
	var tap := WaterTap.new()
	tap.name = "WaterTap"
	tap.position = Vector3(-(Elevator.LANDING_W / 2 + 3.0), 0, -r)
	w.level.add_child(tap)
	tap.setup(w)
	var slot := SlotMachine.new()
	slot.name = "SlotMachine"
	slot.position = Vector3(Elevator.LANDING_W / 2 + 2.2, 0, -r + 0.07)
	slot.rotation.y = -0.05
	w.level.add_child(slot)
	slot.setup(w)
	# Fenêtres de part et d'autre du collecteur et du terminal : on y voit les salles voisines (multijoueur, plus
	# tard). Dans une salle voisine, seules celles du mur commun sont transparentes.
	var span := r - WINDOW_GAP * 2
	for x in [-1, 1]:
		for z in [-1, 1]:
			window(w, Vector3(x * (r - 0.02), WINDOW_Y, z * (WINDOW_GAP + span / 2)), span, w.rival.is_empty() or x == w.rival.shared)
	Kiosk.build(w, r)  # stockage, terminal et livraison, d'un seul tenant contre le mur
	SecurityCams.room(w, r)
	return collector
