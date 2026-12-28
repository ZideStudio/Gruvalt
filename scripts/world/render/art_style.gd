class_name ArtStyle
extends RefCounted
## Direction artistique façon béton brutaliste (voir Look) : béton banché procédural,
## lumière teal/orange avec bloom et brume, vignette et grain. Le niveau de graphismes change sur
## place (environnement, rendu), sans reconstruire l'étage.

## Réglages par type de surface, complétés par DEFAULTS : teinte (null = la couleur de l'aplat), motif (0 béton,
## 1 carrelage, 2 tissu, 3 métal, 4 tôle larmée, 5 carcasse de machine : panneaux de « tile » m, rivets ; 6 bandes
## « danger » : la teinte et « stripe »), côté des carreaux (m), stries de planches, taches, coulures verticales,
## trous de banche (espacement en m, 0 = aucun), mousse sur les faces tournées vers le haut, métal (metallic,
## roughness, rouille), world = motif fixé au monde (false pour ce qui bouge, comme les blocs qui tombent), veins =
## roche des blocs (RockShader : en pixels, éclat selon le minerai, franges entre voisins : rock_shade, RockFringes),
## pixel = motif en pixels de la taille de ceux des blocs (salle ; un nombre : pixels n fois plus fins, mobilier vu de près), mottle = marbrure de fond (0 : uni), speckle = écart
## de teinte d'un pixel à l'autre.
const DEFAULTS := {
	"tint": null, "pattern": 0, "tile": 0.5, "grain": 0.0, "grime": 0.5, "drips": 0.0, "holes": 0.0, "moss": 0.0,
	"metallic": 0.0, "roughness": 0.92, "rust": 0.0, "world": true, "veins": false, "pixel": false, "mottle": 1.0, "speckle": 0.0,
	"stripe": Color(0.03, 0.03, 0.035),
}
const SURFACES := {
	# Salle : béton gris en pixels, comme la roche des blocs ; un soupçon de rouge, que l'étalonnage teal (_grade) et les
	# bandeaux bleutés ramènent au gris.
	"wall": {"tint": Color(0.53, 0.5, 0.5), "grime": 0.6, "drips": 0.7, "holes": 1.8, "pixel": true, "speckle": 0.03},
	"paint": {"grime": 0.6, "drips": 0.7, "holes": 1.8, "pixel": true, "speckle": 0.03},  # peinture sur le mur (FloorNumber) : son motif, teinté
	"ceiling": {"tint": Color(0.45, 0.43, 0.43), "grime": 0.8, "pixel": true, "speckle": 0.03},
	"floor": {"tint": Color(0.49, 0.46, 0.46), "pattern": 1, "tile": 1.0, "grime": 0.45, "roughness": 0.7, "pixel": true, "speckle": 0.03},
	# Salle d'un boss : presque noire, quelques imperfections, moitié moins que la salle ; le sol, lisse, renvoie un peu
	# la lumière rouge. Pas plus sombre : en linéaire, 0,1 ne renvoie que 1 % de la lumière, le sol restait noir sous
	# les lampes, d'autant que le rouge et l'orange du boss éclairent moins que le blanc.
	"boss_wall": {"tint": Color(0.3, 0.3, 0.31), "grime": 0.3, "drips": 0.35, "holes": 1.8, "mottle": 0.6, "pixel": true, "speckle": 0.03},
	"boss_ceiling": {"tint": Color(0.24, 0.24, 0.25), "grime": 0.4, "mottle": 0.6, "pixel": true, "speckle": 0.03},
	"boss_paint": {"grime": 0.0, "mottle": 0.0},  # numéro peint d'un étage de boss (FloorNumber) : blanc propre
	"boss_floor": {"tint": Color(0.36, 0.36, 0.37), "pattern": 1, "tile": 1.0, "grime": 0.22, "mottle": 0.6, "roughness": 0.45, "pixel": true, "speckle": 0.03},
	# Skin Néon (RoomSkin) : la même salle claire, propre : peu de taches et de coulures, trous de banche et carrelage gardés.
	"neon_wall": {"tint": Color(0.53, 0.5, 0.5), "grime": 0.12, "drips": 0.08, "holes": 1.8, "mottle": 0.35, "pixel": true, "speckle": 0.03},
	"neon_paint": {"grime": 0.12, "drips": 0.08, "holes": 1.8, "mottle": 0.35, "pixel": true, "speckle": 0.03},
	"neon_ceiling": {"tint": Color(0.45, 0.43, 0.43), "grime": 0.15, "mottle": 0.35, "pixel": true, "speckle": 0.03},
	"neon_floor": {"tint": Color(0.49, 0.46, 0.46), "pattern": 1, "tile": 1.0, "grime": 0.1, "mottle": 0.35, "roughness": 0.6, "pixel": true, "speckle": 0.03},
	"rock": {"tint": Color(0.45, 0.41, 0.37), "grain": 0.1, "grime": 0.9, "world": false, "veins": true},
	# Mobilier : seuls ses détails (stries, tôle, rouille, trame) en pixels, deux fois plus fins que ceux des blocs : on
	# le voit de près.
	"fabric": {"pattern": 2, "grime": 0.5, "roughness": 1.0, "pixel": 2.0, "speckle": 0.04},
	"carpet": {"pattern": 2, "grime": 0.25, "roughness": 1.0, "pixel": 2.0, "speckle": 0.04},  # tapis d'honneur (Carpet)
	"iron": {"pattern": 3, "grime": 0.3, "metallic": 0.6, "roughness": 0.55, "rust": 0.5, "pixel": 2.0, "speckle": 0.04},
	"steel": {"pattern": 3, "grime": 0.2, "metallic": 0.85, "roughness": 0.3, "rust": 0.05, "pixel": 2.0, "speckle": 0.05},
	"cabin": {"tint": Color(0.86, 0.86, 0.84), "pattern": 3, "grime": 0.45, "metallic": 0.1, "roughness": 0.45, "rust": 0.12, "world": false, "pixel": 2.0, "speckle": 0.03},
	"plate": {"tint": Color(0.4, 0.41, 0.42), "pattern": 4, "grime": 0.4, "metallic": 0.35, "roughness": 0.5, "rust": 0.15, "world": false},  # tôle larmée lisse : le sol de la cabine
	"door": {"pattern": 3, "grime": 0.35, "metallic": 0.6, "roughness": 0.5, "rust": 0.2, "world": false, "pixel": 2.0, "speckle": 0.04},
	# Laque des meubles : usure discrète en pixels fins, sans motif ; celle de la machine à sous, propre et brillante : ses
	# reflets dessinent les volumes d'une caisse noire.
	"enamel": {"grime": 0.25, "mottle": 0.5, "metallic": 0.0, "roughness": 0.5, "pixel": 2.0, "speckle": 0.04},
	"lacquer": {"grime": 0.1, "mottle": 0.25, "metallic": 0.0, "roughness": 0.12, "pixel": 2.0, "speckle": 0.05},
	# Carcasse peinte du collecteur : teinte de l'appelant, panneaux de 0,5 m, pixels fins ; mate (le métal renvoie moins
	# de lumière diffuse : la carcasse sombre paraissait noire).
	"machine": {"pattern": 5, "tile": 0.5, "grime": 0.25, "drips": 0.1, "metallic": 0.0, "roughness": 0.6, "rust": 0.12, "pixel": 2.0, "speckle": 0.04},
	"hazard": {"pattern": 6, "grime": 0.3, "metallic": 0.1, "roughness": 0.7, "rust": 0.08, "pixel": 2.0, "speckle": 0.04},
	"candy": {"pattern": 6, "grime": 0.3, "metallic": 0.1, "roughness": 0.7, "rust": 0.08, "pixel": 2.0, "speckle": 0.04,
		"stripe": Color(0.97, 0.95, 0.9)},  # sucre d'orge (collecteur de Noël)
}


## Niveaux de graphismes (moyen, haut, épique) : hauteur du rendu 3D en pixels (0 = celle de la
## fenêtre ; sinon agrandi en FSR), anticrénelage, occlusion ambiante, éclairage indirect, brume volumétrique, eau de
## l'inondation (FloodWater : 0 opaque, 1 transparente et reflétée, 2 réfractée et éclaboussée).
## Jamais la résolution native en épique : sur un écran Retina, elle triplait le travail du GPU (30 images/s au
## lieu de 80 sur un Mac, machine brûlante) pour un gain à peine visible sous le grain et les contours.
## Les ombres et les nœuds de détail suivent aussi le niveau (Look.shadow, Look.detail).
const QUALITY := [
	{"height": 540, "msaa": Viewport.MSAA_DISABLED, "ssao": false, "ssil": false, "fog": false, "water": 0},
	{"height": 900, "msaa": Viewport.MSAA_DISABLED, "ssao": true, "ssil": false, "fog": true, "water": 1},
	{"height": 1080, "msaa": Viewport.MSAA_DISABLED, "ssao": true, "ssil": true, "fog": true, "water": 2},
]

## Éclat de la roche des blocs, du minerai le plus commun au plus rare (facteurs de la teinte « rock », en sRGB) :
## un bloc fonce légèrement avec la rareté de son minerai : un détail discret.
const ROCK_SHADE := Vector2(1.03, 0.93)
## Pixels par côté d'un bloc : sa roche (taches, stries, franges vers les voisins) est faite de carrés, comme le reste de
## la DA (RockShader).
const ROCK_PIXELS := 16.0

static var _shaders := {}  # variantes de la surface (sombre, roche des blocs, trous) -> Shader
static var _focus := false  # vue cadrée sur un écran
const FOG := Color(0.06, 0.1, 0.11)  # brume de profondeur de la DA
const FOG_DENSITY := 0.03
static var _haze := Color(0, 0, 0, 0)  # brume d'une épreuve (couleur, densité en alpha ; 0 : aucune), par-dessus la brume de la DA


## Matériau d'une surface de type kind (clé de SURFACES) : teinte c (si le type n'en impose pas) ; vertex = teinte multipliée par la
## couleur de sommet (MultiMesh coloré par instance).
static func surface(kind: String, c: Color, vertex: bool, dark := false) -> ShaderMaterial:
	var s: Dictionary = DEFAULTS.merged(SURFACES[kind], true)
	var m := ShaderMaterial.new()
	m.shader = _variant(dark, s.veins)
	m.set_shader_parameter("use_vertex", vertex)
	if s.veins:
		m.set_shader_parameter("half_cell", MineFloor.CELL / 2)
		m.set_shader_parameter("pixels", ROCK_PIXELS)
	m.set_shader_parameter("tint", c if s.tint == null else s.tint)
	m.set_shader_parameter("world_space", s.world)
	var fine: float = 0.0 if not s.pixel else (1.0 if s.pixel is bool else s.pixel)
	m.set_shader_parameter("pixel_size", MineFloor.CELL / (ROCK_PIXELS * fine) if fine > 0.0 else 0.0)
	m.set_shader_parameter("stripe", s.stripe)
	for p in ["pattern", "tile", "grain", "grime", "drips", "holes", "moss", "metallic", "roughness", "rust", "mottle", "speckle"]:
		m.set_shader_parameter(p, s[p])
	return m


## Shader de surface : dark = sans lumière ambiante (étage de maintenance), veins = roche des blocs.
static func _variant(dark: bool, veins: bool) -> Shader:
	var key := int(dark) + 2 * int(veins)
	if not _shaders.has(key):
		var head := "shader_type spatial;"
		if dark:
			head += "\nrender_mode ambient_light_disabled;"
		var code := ArtShaders.SURFACE.replace("shader_type spatial;", head)
		var sh := Shader.new()
		sh.code = RockShader.inject(code) if veins else code
		_shaders[key] = sh
	return _shaders[key]


## Facteur linéaire (celui du shader et des couleurs d'instance) de la teinte « rock » d'un bloc du minerai m.
static func rock_shade(m: String) -> float:
	return pow(lerpf(ROCK_SHADE.x, ROCK_SHADE.y, Economy.rarity(m)), 2.2)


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


## Lumière et rendu. L'interface est mise en page en 640×360 mais dessinée à la résolution de la fenêtre. 3D
## plafonnée selon le niveau de graphismes, bloom,
## ombres teal, brume volumétrique qui accroche les rayons.
static func apply(w: MineFloor) -> void:
	var q: Dictionary = QUALITY[maxi(w.look.level() - 1, 0)]
	var root := w.get_tree().root
	var env := w.env
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.msaa_3d = q.msaa
	_rescale(w)
	w.post.visible = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = q.ssao
	env.ssao_intensity = 2.0
	env.ssil_enabled = q.ssil
	env.volumetric_fog_enabled = q.fog
	env.ambient_light_color = Color(0.4, 0.55, 0.6)
	env.ambient_light_energy = 0.25
	env.fog_light_color = FOG
	env.fog_density = FOG_DENSITY
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.75, 0.85, 0.85)
	env.volumetric_fog_anisotropy = 0.6
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 1.1
	env.adjustment_color_correction = _grade()
	if _haze.a > 0.0:
		haze(w, Color(_haze, 1.0), _haze.a)
	if is_instance_valid(w.outdoors):
		w.outdoors.weather()  # au 0 : le ciel gris du dehors


## Brume d'une épreuve (fuite de gaz) : couleur c, densité de la brume de profondeur (0 : celle de la DA revient). Sans
## volumétrie : rien de plus à payer. Gardée par apply(), qu'un changement de graphismes ne l'efface pas.
## k : part de la brume, fondue depuis celle de la DA (0 : celle-ci seule), qu'elle vienne et parte peu à peu.
static func haze(w: MineFloor, c: Color, density: float, k := 1.0) -> void:
	k = clampf(k, 0.0, 1.0)
	var env := w.env
	if density <= 0.0 or k <= 0.0:
		_haze = Color(0, 0, 0, 0)
		env.fog_light_color = FOG
		env.fog_density = FOG_DENSITY
		return
	env.fog_light_color = FOG.lerp(c, k)
	env.fog_density = lerpf(FOG_DENSITY, density, k)
	_haze = Color(env.fog_light_color, env.fog_density)


## Vue cadrée sur un écran : sans les franges colorées (aberration) du post-traitement, gênantes pour lire.
static func screen_focus(w: MineFloor, on: bool) -> void:
	_focus = on
	aberration(w)


## Franges colorées sur les bords : selon le paramètre « aberration », jamais en vue cadrée sur un écran.
static func aberration(w: MineFloor) -> void:
	var rect := w.post.get_child(0) as ColorRect
	rect.material.set_shader_parameter("aberration", 0.006 if Settings.get_value("aberration") and not _focus else 0.0)


## Rendu 3D à la hauteur du niveau de graphismes, agrandi en FSR : la résolution native (Retina) coûte cher.
static func _rescale(w: MineFloor) -> void:
	var root := w.get_tree().root
	var height: int = QUALITY[maxi(w.look.level() - 1, 0)].height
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
	g.add_point(0.5, Color(0.48, 0.51, 0.51))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
