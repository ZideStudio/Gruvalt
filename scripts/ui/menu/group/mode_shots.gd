class_name ModeShots
extends RefCounted
## Fonds des blocs de mode de jeu (GroupModes) : de vraies vues du jeu, figées après quelques images (InfoShot).
## "story" : le grand écran de notre salle ; "race" : une vraie salle aux portes palières de toutes les couleurs
## (RaceShot) ; "tournament" : un podium dans le noir, comme pendant une épreuve. Ces deux-là dans un monde à part,
## rendus une fois par session (InfoShot.keep) : la page qui se refait reprend leur image.

const MEDALS := [Color(0.75, 0.78, 0.84), Color(1.0, 0.75, 0.2), Color(0.8, 0.46, 0.22)]  ## 2e, 1er, 3e
const STEPS := [0.75, 1.1, 0.5]  ## hauteur des marches, de gauche à droite


## Fond d'un mode ; null s'il n'y a rien à montrer (pas de grand écran : au 0).
static func make(w: MineFloor, mode: String) -> Control:
	var done := InfoShot.kept(mode)
	if done:
		var still := TextureRect.new()
		still.texture = done
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return still
	var s: InfoShot
	match mode:
		"story":
			if not is_instance_valid(w.board) or not w.board.is_inside_tree():
				return null
			s = InfoTips.board(w)
		"race":
			s = RaceShot.make(w)
		_:
			s = _podium(w)
	if mode != "story":  # le grand écran, lui, change
		s.keep = mode
	s.fit = true
	return s


static func _podium(w: MineFloor) -> InfoShot:
	var root := Node3D.new()
	var concrete := w.surface("wall", RoomBuilder.CONCRETE)
	_box(root, Vector3(16.0, 0.5, 16.0), Vector3(0, -0.25, 2.0), w.surface("floor", RoomBuilder.CONCRETE))
	_box(root, Vector3(16.0, 6.0, 0.5), Vector3(0, 3.0, -2.5), concrete)
	var stand := Node3D.new()  # l'ensemble légèrement de biais
	stand.rotation.y = -0.06
	root.add_child(stand)
	for i in 3:
		var h: float = STEPS[i]
		var x := (i - 1) * 1.04
		var step := _box(stand, Vector3(1.0, h, 1.0), Vector3(x, h / 2.0, 0.02 * i), concrete)
		step.rotation.y = 0.03 * (i - 1)
		var rank := Label3D.new()
		rank.text = str([2, 1, 3][i])
		rank.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rank.font = UiKit.TEXT_FONT
		rank.font_size = UiKit.size(96)
		rank.pixel_size = 0.004
		rank.outline_size = 0
		rank.modulate = MEDALS[i]
		rank.position = Vector3(0, 0, 0.51)
		step.add_child(rank)
		var nugget := MeshInstance3D.new()  # pépite de la couleur de la place
		nugget.mesh = w.cube(0.3)
		nugget.material_override = w.material(MEDALS[i], true)
		nugget.position = Vector3(x, h + 0.15, 0.02 * i)
		nugget.rotation = Vector3(0.05, 0.5 + i * 0.3, 0.04)
		stand.add_child(nugget)
	var spot := SpotLight3D.new()  # seule lumière de la salle, sur le podium
	spot.light_energy = 7.0
	spot.spot_range = 9.0
	spot.spot_angle = 24.0
	spot.light_volumetric_fog_energy = 0.0
	root.add_child(spot)
	spot.transform = Transform3D(Basis(), Vector3(0.4, 5.0, 3.0)).looking_at(Vector3(0, 0.6, 0), Vector3.UP)
	var alarm := OmniLight3D.new()  # lueur rouge d'épreuve sur le mur du fond
	alarm.position = Vector3(0, 3.6, -1.6)
	alarm.omni_range = 6.0
	alarm.light_energy = 1.2
	alarm.light_color = Color(1.0, 0.15, 0.1)
	alarm.light_volumetric_fog_energy = 0.0
	root.add_child(alarm)
	var shot := InfoShot.scene(w, root, Vector3(0.5, 1.6, 4.4), Vector3(0, 0.8, 0), 40.0)
	shot.env().ambient_light_energy *= 0.3  # lumières de la salle éteintes
	return shot


## Pavé visible seulement (rien ne le heurte : il n'est qu'en image).
static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

