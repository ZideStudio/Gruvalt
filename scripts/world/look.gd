class_name Look
extends RefCounted
## Rendu du jeu. Mode alpha : aplats de couleur, sans texture ni effet, détails réduits ; c'est le seul des builds
## de release, pour ne pas dévoiler la DA. Hors alpha : le jeu tel quel, avec la DA d'ArtStyle au niveau de
## graphismes des paramètres (moyen, haut, épique). En debug, la commande `alpha` de la console bascule le mode
## et le sauvegarde dans les paramètres ; `--alpha` ou `--no-alpha` après `--` sur la ligne de commande le forcent.
## Tout change sur place, sans reconstruire : matériaux en cache, environnement, nœuds de détail.

const ALPHA_DEFAULT := true

var w: MineFloor
var alpha := ALPHA_DEFAULT
var _mats := {}
var _surfaces := {}  # matériaux de surface : aplat en alpha, béton procédural d'ArtStyle sinon
var _textures := {}  # StandardMaterial3D -> [sa texture, sa couleur sans texture (alpha)]
var _level := -1  # niveau de détail appliqué


func _init(world: MineFloor) -> void:
	w = world


## À appeler une fois les paramètres chargés.
static func initial_alpha() -> bool:
	if not OS.is_debug_build():
		return ALPHA_DEFAULT
	var args := OS.get_cmdline_user_args()
	if args.has("--alpha") or args.has("--no-alpha"):
		return args.has("--alpha")
	return bool(Settings.data.get("alpha", not Settings.data.get("art", not ALPHA_DEFAULT)))


## Niveau de détail : 0 en alpha, puis 1 à 3 (graphismes moyens, hauts, épiques).
func level() -> int:
	return 0 if alpha else 1 + clampi(int(Settings.get_value("graphics")), 0, 2)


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
		CelShading.toon(m, not alpha)
		_mats[key] = m
	return _mats[key]


## Matériau d'une surface de type kind (clé de ArtStyle.SURFACES) : aplat c en alpha, béton procédural sinon.
func surface(kind: String, c: Color, vertex := false, dark := false) -> ShaderMaterial:
	var key := kind + c.to_html() + str(vertex) + str(dark)
	if not _surfaces.has(key):
		_surfaces[key] = ArtStyle.surface(kind, c, vertex, not alpha, dark)
		_surfaces[key].set_shader_parameter("joints", 0.0 if level() == 1 else 1.0)
	return _surfaces[key]


## Matériau texturé hors alpha seulement (briques…) : en alpha, aplat de la couleur flat.
func textured(m: StandardMaterial3D, tex: Texture2D, flat: Color) -> void:
	_textures[m] = [tex, flat]
	_texture(m)


func _texture(m: StandardMaterial3D) -> void:
	m.albedo_texture = null if alpha else _textures[m][0]
	m.albedo_color = _textures[m][1] if alpha else Color.WHITE


## Shader à paramètre `art` qui suit le mode, comme les surfaces (vitres dépolies…).
func styled(m: ShaderMaterial) -> void:
	_surfaces["#%d" % m.get_instance_id()] = m
	m.set_shader_parameter("art", not alpha)


## Nœud décoratif, affiché à partir du niveau de détail lvl (1 = hors alpha, 2 = graphismes hauts, 3 = épiques).
func detail(node: Node3D, lvl: int) -> void:
	node.add_to_group("detail_%d" % lvl)
	node.visible = level() >= lvl


## Lumière dont l'ombre ne se calcule qu'en graphismes épiques.
func shadow(light: Light3D) -> void:
	light.add_to_group("shadow")
	light.shadow_enabled = level() >= 3


func set_alpha(on: bool, save := true) -> void:
	alpha = on
	if save and OS.is_debug_build():
		Settings.set_value("alpha", on)
	apply()


## Après un changement de paramètres : ne restyle que si le niveau de graphismes a changé.
func refresh() -> void:
	if level() != _level:
		apply()


func apply() -> void:
	_level = level()
	for m in _surfaces.values():
		m.set_shader_parameter("art", not alpha)
		m.set_shader_parameter("joints", 0.0 if _level == 1 else 1.0)  # graphismes moyens : sol sans joints
	for m in _mats.values():
		CelShading.toon(m, not alpha)
	for m in _textures:
		_texture(m)
	var tree := w.get_tree()
	for lvl in [1, 2, 3]:
		tree.call_group("detail_%d" % lvl, "set_visible", _level >= lvl)
	tree.call_group("shadow", "set", "shadow_enabled", _level >= 3)
	ArtStyle.apply(w)
