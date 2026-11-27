class_name Look
extends RefCounted
## Rendu du jeu : la DA d'ArtStyle au niveau de graphismes des paramètres (moyen, haut, épique). Tout change sur
## place, sans reconstruire : matériaux en cache, environnement, nœuds de détail.

var w: MineFloor
var _mats := {}
var _surfaces := {}  # matériaux de surface : béton procédural d'ArtStyle
var _level := -1  # niveau de détail appliqué


func _init(world: MineFloor) -> void:
	w = world


## Niveau de détail : 1 à 3 (graphismes moyens, hauts, épiques).
func level() -> int:
	return 1 + clampi(int(Settings.get_value("graphics")), 0, 2)


func material(c: Color, glow := false, dark := false) -> StandardMaterial3D:
	var key := c.to_html() + str(glow) + str(dark)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.disable_ambient_light = dark
		if glow:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 1.5
		CelShading.toon(m)
		_mats[key] = m
	return _mats[key]


## Matériau d'une surface de type kind (clé de ArtStyle.SURFACES) : béton procédural teinté c.
func surface(kind: String, c: Color, vertex := false, dark := false) -> ShaderMaterial:
	var key := kind + c.to_html() + str(vertex) + str(dark)
	if not _surfaces.has(key):
		_surfaces[key] = ArtStyle.surface(kind, c, vertex, dark)
		_surfaces[key].set_shader_parameter("joints", 0.0 if level() == 1 else 1.0)
	return _surfaces[key]


## Nœud décoratif, affiché à partir du niveau de détail lvl (1 = toujours, 2 = graphismes hauts, 3 = épiques).
func detail(node: Node3D, lvl: int) -> void:
	node.add_to_group("detail_%d" % lvl)
	node.visible = level() >= lvl


## Lumière dont l'ombre ne se calcule qu'en graphismes épiques.
func shadow(light: Light3D) -> void:
	light.add_to_group("shadow")
	light.shadow_enabled = level() >= 3


## Après un changement de paramètres : ne restyle que si le niveau de graphismes a changé.
func refresh() -> void:
	ArtStyle.aberration(w)
	if level() != _level:
		apply()


func apply() -> void:
	_level = level()
	for m in _surfaces.values():
		m.set_shader_parameter("joints", 0.0 if _level == 1 else 1.0)  # graphismes moyens : sol sans joints
	var tree := w.get_tree()
	for lvl in [2, 3]:
		tree.call_group("detail_%d" % lvl, "set_visible", _level >= lvl)
	tree.call_group("shadow", "set", "shadow_enabled", _level >= 3)
	ArtStyle.apply(w)
	ArtStyle.aberration(w)
	w.trim_fragments()
