class_name ArtStyle
extends RefCounted
## Direction artistique façon béton brutaliste (le jeu hors mode alpha, voir Look) : béton banché procédural,
## lumière teal/orange avec bloom et brume, vignette et grain. Tout bascule sur place (paramètre `art` des
## matériaux, environnement), sans reconstruire l'étage ; en alpha, les surfaces restent des aplats de couleur.

## Réglages par type de surface, complétés par DEFAULTS : teinte (null = la couleur de l'aplat), motif (0 béton,
## 1 carrelage, 2 tissu, 3 métal, 4 tôle larmée), côté des carreaux (m), stries de planches, taches, coulures verticales,
## trous de banche (espacement en m, 0 = aucun), mousse sur les faces tournées vers le haut, métal (metallic,
## roughness, rouille), et world = motif fixé au monde (false pour ce qui bouge, comme les blocs qui tombent).
const DEFAULTS := {
	"tint": null, "pattern": 0, "tile": 0.5, "grain": 0.0, "grime": 0.5, "drips": 0.0, "holes": 0.0, "moss": 0.0,
	"metallic": 0.0, "roughness": 0.92, "rust": 0.0, "world": true,
}
const SURFACES := {
	"wall": {"tint": Color(0.63, 0.61, 0.56), "grime": 0.6, "drips": 0.7, "holes": 0.9, "moss": 0.35},
	"ceiling": {"tint": Color(0.5, 0.49, 0.47), "grime": 0.9},
	"floor": {"tint": Color(0.56, 0.53, 0.48), "pattern": 1, "tile": 0.5, "grime": 0.45, "roughness": 0.7},
	"rock": {"tint": Color(0.45, 0.41, 0.37), "grain": 0.1, "grime": 0.9, "world": false},
	"fabric": {"pattern": 2, "grime": 0.5, "roughness": 1.0},
	"iron": {"pattern": 3, "grime": 0.3, "metallic": 0.6, "roughness": 0.55, "rust": 0.5},
	"steel": {"pattern": 3, "grime": 0.2, "metallic": 0.85, "roughness": 0.3, "rust": 0.05},
	"cabin": {"tint": Color(0.86, 0.86, 0.84), "pattern": 3, "grime": 0.45, "metallic": 0.1, "roughness": 0.45, "rust": 0.12, "world": false},
	"plate": {"tint": Color(0.4, 0.41, 0.42), "pattern": 4, "grime": 0.4, "metallic": 0.35, "roughness": 0.5, "rust": 0.15, "world": false},
	"door": {"pattern": 3, "grime": 0.35, "metallic": 0.6, "roughness": 0.5, "rust": 0.2, "world": false},
}


## Niveaux de graphismes hors alpha (moyen, haut, épique) : hauteur du rendu 3D en pixels (0 = celle de la
## fenêtre ; sinon agrandi en FSR), anticrénelage, occlusion ambiante, éclairage indirect, brume volumétrique.
## Les ombres et les nœuds de détail suivent aussi le niveau (Look.shadow, Look.detail).
const QUALITY := [
	{"height": 540, "msaa": Viewport.MSAA_DISABLED, "ssao": false, "ssil": false, "fog": false},
	{"height": 900, "msaa": Viewport.MSAA_DISABLED, "ssao": true, "ssil": false, "fog": true},
	{"height": 0, "msaa": Viewport.MSAA_2X, "ssao": true, "ssil": true, "fog": true},
]

## Mode alpha : rendu 3D plafonné à cette hauteur (aplats sans effets, peu coûteux), interface à la résolution de
## la fenêtre : les textes restent nets.
const ALPHA_HEIGHT := 720

static var _shader: Shader
static var _dark_shader: Shader  # même surface, sans lumière ambiante (compartiment d'acheminement)


## Matériau d'une surface de type kind (clé de SURFACES) : aplat c hors DA ; vertex = teinte multipliée par la
## couleur de sommet (MultiMesh coloré par instance).
static func surface(kind: String, c: Color, vertex: bool, on: bool, dark := false) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = ArtShaders.SURFACE
		_dark_shader = Shader.new()
		_dark_shader.code = ArtShaders.SURFACE.replace("shader_type spatial;", "shader_type spatial;\nrender_mode ambient_light_disabled;")
	var m := ShaderMaterial.new()
	m.shader = _dark_shader if dark else _shader
	m.set_shader_parameter("art", on)
	m.set_shader_parameter("flat_color", c)
	m.set_shader_parameter("use_vertex", vertex)
	var s: Dictionary = DEFAULTS.merged(SURFACES[kind], true)
	m.set_shader_parameter("tint", c if s.tint == null else s.tint)
	m.set_shader_parameter("world_space", s.world)
	for p in ["pattern", "tile", "grain", "grime", "drips", "holes", "moss", "metallic", "roughness", "rust"]:
		m.set_shader_parameter(p, s[p])
	return m


## Environnement (brume, ambiance, luminosité réglable) et couche de post-traitement de la racine du jeu.
static func build_environment(w: MineFloor) -> void:
	var env := Environment.new()
	w.env = env
	env.adjustment_enabled = true
	Settings.changed.connect(func(): env.adjustment_brightness = Settings.get_value("brightness"))
	env.adjustment_brightness = Settings.get_value("brightness")
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.fog_enabled = true
	env.fog_density = 0.04
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.02
	w.post = post_layer()
	w.add_child(w.post)
	w.get_tree().root.size_changed.connect(func(): _rescale(w))
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)


## Calque plein écran (vignette, aberration, grain), au-dessus de la 3D mais sous le HUD.
static func post_layer() -> CanvasLayer:
	var sh := Shader.new()
	sh.code = ArtShaders.POST
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	var layer := CanvasLayer.new()
	layer.layer = -1
	layer.add_child(rect)
	return layer


## Lumière et rendu. L'interface est mise en page en 640×360 mais dessinée à la résolution de la fenêtre. Alpha :
## aplats sans effets, 3D plafonnée à ALPHA_HEIGHT. Sinon : 3D plafonnée selon le niveau de graphismes, bloom,
## ombres teal, brume volumétrique qui accroche les rayons.
static func apply(w: MineFloor) -> void:
	var on := not w.look.alpha
	var q: Dictionary = QUALITY[maxi(w.look.level() - 1, 0)]
	var root := w.get_tree().root
	var env := w.env
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.msaa_3d = q.msaa if on else Viewport.MSAA_DISABLED
	_rescale(w)
	w.post.visible = on
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if on else Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = on
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = on and q.ssao
	env.ssao_intensity = 2.0
	env.ssil_enabled = on and q.ssil
	env.volumetric_fog_enabled = on and q.fog
	env.ambient_light_color = Color(0.4, 0.55, 0.6) if on else Color(0.5, 0.5, 0.55)
	env.ambient_light_energy = 0.25 if on else 0.08
	env.fog_light_color = Color(0.06, 0.1, 0.11) if on else Color(0.08, 0.08, 0.09)
	env.fog_density = 0.03 if on else 0.04
	env.volumetric_fog_density = 0.03 if on else 0.02
	env.volumetric_fog_albedo = Color(0.75, 0.85, 0.85) if on else Color.WHITE
	env.volumetric_fog_anisotropy = 0.6 if on else 0.2
	env.adjustment_contrast = 1.15 if on else 1.0
	env.adjustment_saturation = 1.1 if on else 1.0
	env.adjustment_color_correction = _grade() if on else null


## Vue cadrée sur un écran : sans les franges colorées (aberration) du post-traitement, gênantes pour lire.
static func screen_focus(w: MineFloor, on: bool) -> void:
	var rect := w.post.get_child(0) as ColorRect
	rect.material.set_shader_parameter("aberration", 0.0 if on else 0.006)


## Rendu 3D à la hauteur du niveau de graphismes, agrandi en FSR : la résolution native (Retina) coûte cher.
static func _rescale(w: MineFloor) -> void:
	var root := w.get_tree().root
	var height: int = ALPHA_HEIGHT if w.look.alpha else QUALITY[maxi(w.look.level() - 1, 0)].height
	var scale := 1.0
	if height > 0:
		scale = clampf(height / maxf(root.size.y, 1.0), 0.25, 1.0)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = scale


## Étalonnage par canal : ombres tirées vers le teal, hautes lumières légèrement chaudes.
static func _grade() -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.03, 0.04))
	g.set_color(1, Color(1.0, 0.96, 0.88))
	g.add_point(0.5, Color(0.46, 0.52, 0.52))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
