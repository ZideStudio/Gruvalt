class_name EndViews
extends RefCounted
## Les trois vues de l'écran de fin (EndScreen), rendues en direct derrière le noir, dans des mondes à part, puis figées
## pour la session (InfoShot.keep) : aucun fichier image. L'extérieur tel que les vitres le montrent (le cratère vert),
## un bloc bonus parmi d'autres, et les outils au skin prestige.
## TODO prestige : à la place des outils au skin prestige, la vue des prestiges quand elle existera.

const SEED := 11  # toujours la même dalle
const ORES := ["stone", "stone", "copper", "iron", "cobalt", "thorium", "gold"]
## Dalle : hauteur des piles, du fond vers l'avant ; le bloc bonus est devant, au milieu (BONUS : colonne, couche).
const STACKS := [[3, 3, 2, 3, 3, 2, 3], [2, 3, 2, 1, 2, 3, 2], [2, 1, 2, 2, 1, 1, 2]]
const BONUS := Vector2i(3, 1)
const FACES := [1, 3, 5]  # faces vues : droite, dessus, devant (Blocks.model)


## narrow : vues presque carrées (démo), gardées à part des larges.
static func make(w: MineFloor, narrow := false) -> Array[Control]:
	var of := "_narrow" if narrow else ""
	return [_view("end_green" + of, InfoShot.green.bind(w)), _view("end_bonus" + of, _bonus.bind(w)),
		_view("end_prestige" + of, _prestige.bind(w, narrow))]


## Vue rendue par shot, ou son image si elle a déjà été prise.
static func _view(key: String, shot: Callable) -> Control:
	var still := InfoShot.still(key)
	if still:
		return still
	var s: InfoShot = shot.call()
	s.keep = key
	s.fit = true
	s.sharp = 4.0
	return s


## Bloc bonus au milieu d'une dalle entamée, sa lueur violette sur ses voisins.
static func _bonus(w: MineFloor) -> InfoShot:
	var root := _stage(w)
	var keep := w.rng.state
	w.rng.seed = SEED
	var cell := MineFloor.CELL
	for z in STACKS.size():
		for x in STACKS[z].size():
			for y in int(STACKS[z][x]):
				var it: bool = z == STACKS.size() - 1 and Vector2i(x, y) == BONUS
				var ore: String = ORES[w.rng.randi() % ORES.size()]
				var body := Node3D.new()
				var vis := Blocks.model(w, ore, FACES, 6 if it else 0)
				body.add_child(vis)
				body.set_meta("loot", vis.get_meta("loot"))
				body.position = Vector3((x - 3) * cell, (y + 0.5) * cell, (z - 2) * cell)
				root.add_child(body)
				if it:
					BonusBlock.dress(w, body)
	w.rng.state = keep
	var glow := OmniLight3D.new()
	glow.light_color = Bonuses.COLOR
	glow.light_energy = 1.3
	glow.omni_range = 3.2
	glow.position = Vector3(0.2, 1.7, 1.3)
	root.add_child(glow)
	_spot(root, Vector3(2.6, 6.0, 4.5), Vector3(0, 1.0, -0.5), 2.2)
	return InfoShot.scene(w, root, Vector3(1.5, 2.9, 4.6), Vector3(0.05, 1.25, 0), 38.0)


## Pioche, seau et aspistolet aux couleurs de prestige, sur un socle.
static func _prestige(w: MineFloor, narrow: bool) -> InfoShot:
	var root := _stage(w)
	var plinth := MeshInstance3D.new()
	plinth.mesh = Shapes.box(Vector3(3.4, 0.5, 1.2))
	plinth.material_override = w.material(Color(0.3, 0.3, 0.33))  # sombre : les skins prestige, clairs, s'y détachent
	plinth.position = Vector3(0, 0.25, 0)
	plinth.rotation.y = 0.03
	root.add_child(plinth)
	var head := Color.html(Economy.pickaxe(Economy.data.pickaxes.size() - 1).color)
	_tool(root, Pickaxe.model(w, head, "prestige"), 1.55, Vector3(-1.05, 1.22, -0.05), Vector3(0.3, PI / 2.0 + 0.35, 0))
	for t in [["bucket", 0.95, Vector3(0.05, 0.96, 0.1), Vector3(0, 0.3, 0)], ["vacuum", 1.35, Vector3(1.1, 1.0, 0.05), Vector3(0.12, -1.15, 0)]]:
		var m := ToolItem.model_of(w, t[0], 0)
		SkinPalettes.dress(w, m, t[0], "prestige")
		_tool(root, m, t[1], t[2], t[3])
	_spot(root, Vector3(1.6, 5.0, 3.6), Vector3(0, 0.8, 0), 3.0)
	return InfoShot.scene(w, root, Vector3(0.5, 1.7, 4.2), Vector3(0, 0.95, 0), 50.0 if narrow else 34.0)


## Outil m, son plus grand côté ramené à length, son milieu en pos.
static func _tool(root: Node3D, m: Node3D, length: float, pos: Vector3, turn: Vector3) -> void:
	m.transform = Transform3D.IDENTITY
	var box := ToolItem.bounds(m)
	m.position = -box.get_center()
	var hold := Node3D.new()
	hold.add_child(m)
	hold.scale = Vector3.ONE * length / maxf(box.get_longest_axis_size(), 0.01)
	hold.rotation = turn
	hold.position = pos
	root.add_child(hold)


## Sol et mur du fond en béton, comme la salle.
static func _stage(w: MineFloor) -> Node3D:
	var root := Node3D.new()
	for b in [[Vector3(18, 0.5, 18), Vector3(0, -0.25, 0), "floor"], [Vector3(18, 8, 0.5), Vector3(0, 4, -4.2), "wall"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Shapes.box(b[0])
		mi.material_override = w.surface(b[2], RoomBuilder.CONCRETE)
		mi.position = b[1]
		root.add_child(mi)
	return root


static func _spot(root: Node3D, from: Vector3, to: Vector3, energy: float) -> void:
	var s := SpotLight3D.new()
	s.light_energy = energy
	s.spot_range = 14.0
	s.spot_angle = 38.0
	s.light_volumetric_fog_energy = 0.0
	s.shadow_enabled = true
	root.add_child(s)
	s.transform = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
