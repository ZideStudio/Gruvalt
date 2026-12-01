class_name DeployArt
extends Control
## Aperçu d'une animation de déploiement (carte de TerminalCosmetics) : l'icône de l'outil, au skin porté, qui la joue
## (DeployAnims) une fois à l'ouverture de la page, puis en boucle tant que la carte est survolée (hover), une seconde
## en main entre deux ; jouable même pas encore à nous. Vue de face : le Moulinet (en jeu, un tour vu de biais)
## s'aplatit sur l'axe vertical, en bougeant moins ; le Double salto tourne dans le plan ; la Téléportation en carrés
## qui convergent, l'Écho en icônes fantômes, la Pixelisation en mosaïque (l'icône rendue en tout petit, agrandie sans
## lissage), la Surtension avec son aura néon ; un outil au skin Forgé garde son aura de feu (glow).

const LEAD := 0.2  # avant la première sortie (s)
const RAISE := 0.55  # sortie (s)
const PAUSE := 1.0  # en main entre deux sorties, au survol (s)
const LOWER := 0.25  # rangement avant de ressortir (s)
const SETTLE := 2.0  # après la sortie, l'aura retombe : l'aperçu se fige ensuite (s)
const TRAVEL := 1.6  # mètres de la vue -> hauteurs de l'aperçu
const MOSAIC := [6, 12]  # Pixelisation : côté de l'icône rendue, palier par palier (px)
const SQUARES := 14  # Téléportation : carrés
const GHOSTS := [Vector2(-0.45, 0.05), Vector2(0.45, -0.05), Vector2(0, 0.5)]  # Écho : départ des fantômes (part de la taille)

var tool := ""
var id := ""
var _icon: Icon
var _t := 0.0
var _k := 0.0
var _glow := 0.0  # Surtension : éclat de l'aura
var _hover := false
var _down := false  # en train de se ranger avant de ressortir
var _ghosts: Array[Icon] = []
var _vp: SubViewport  # Pixelisation : l'icône en tout petit
var _mosaic: TextureRect


func _init(slot: String, i: String) -> void:
	tool = slot.trim_suffix("_deploy")
	id = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(48, 34)
	clip_contents = true
	if id == "echo":
		for g in GHOSTS:
			_ghosts.append(_add_icon())
	_icon = _add_icon()
	if id == "pixelate":
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var small := Icon.new(tool)
		_vp.add_child(small)
		add_child(_vp)
		_mosaic = TextureRect.new()
		_mosaic.texture = _vp.get_texture()
		_mosaic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mosaic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_mosaic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_mosaic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mosaic)
		_mosaic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_icon() -> Icon:
	var icon := Icon.new(tool)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return icon


## Carte survolée (SkinCard) : l'animation se rejoue en boucle.
func hover(on: bool) -> void:
	_hover = on
	if on:
		set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var up := LEAD + RAISE
	if not _down and _t >= up + PAUSE:
		if _hover:
			_down = true
		elif _t >= up + SETTLE:
			set_process(false)
	if _down and _t >= up + PAUSE + LOWER:
		_down = false
		_t = LEAD  # ressort aussitôt
	_k = 1.0 - (_t - up - PAUSE) / LOWER if _down else clampf((_t - LEAD) / RAISE, 0.0, 1.0)
	_pose(DeployAnims.pose(id, _k, _down))
	queue_redraw()


func _pose(q: Dictionary) -> void:
	var sc: Vector3 = q.scale
	var scale2 := Vector2(sc.x, sc.y)
	var turn: float = -q.rot.z
	var reach := 1.0
	match id:
		"flourish":  # le tour de la main vu de biais en jeu : aplati, et moins loin
			scale2.y *= cos(q.rot.z)
			turn = 0.0
			reach = 0.6
		"flip":  # le salto sur l'axe x en jeu : de face, un tour et demi dans le plan
			turn = q.rot.x
	_icon.pivot_offset = size / 2
	_icon.position = Vector2(q.pos.x, -q.pos.y) * size.y * TRAVEL * reach
	_icon.rotation = turn
	_icon.scale = scale2
	_icon.modulate.a = 1.0 if q.shown else 0.0
	for i in _ghosts.size():  # Écho : chacun arrive à son tour, de plus en plus net
		var p := clampf((_k - i * ToolGhosts.DELAY) / (DeployAnims.MERGE - i * ToolGhosts.DELAY), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		_ghosts[i].position = GHOSTS[i] * size * (1.0 - e)
		_ghosts[i].modulate.a = lerpf(0.2, 0.55, e) if _k > i * ToolGhosts.DELAY and _k < DeployAnims.MERGE else 0.0
	if _vp:
		var level := int(q.get("voxels", 0))
		_mosaic.visible = level > 0
		if level > 0:
			_vp.size = Vector2i.ONE * MOSAIC[level - 1]
			(_vp.get_child(0) as Control).size = Vector2(_vp.size)
	if id == "surge":
		var since := _t - (LEAD + RAISE * DeployAnims.STRIKE)
		_glow = (0.5 + (exp(-since * 2.5) if since >= 0.0 else 0.0)) * _k if q.shown else 0.0
	elif Cosmetics.worn(tool) == "forge":
		_glow = 0.8 * _k if q.shown else 0.0


func _draw() -> void:
	var o := size / 2
	var k := minf(size.x / 48.0, size.y / 34.0)
	if _glow > 0.0:  # aura, derrière l'icône
		glow(self, o + _icon.position, 17.0 * k, _glow, "neon" if id == "surge" else "fire", _t)
	if id == "teleport" and _k < DeployAnims.APPEAR + ToolBits.FADE:
		var cols := SkinPalettes.tool(tool).values().filter(func(v): return v is Color)
		var fly := 1.0 - pow(1.0 - clampf(_k / DeployAnims.APPEAR, 0.0, 1.0), 3.0)
		var fade := 1.0 - clampf((_k - DeployAnims.APPEAR) / ToolBits.FADE, 0.0, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in SQUARES:  # des carrés qui convergent sur l'icône
			var to := Vector2(rng.randf_range(-9, 9), rng.randf_range(-12, 12)) * k
			var from := to + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14, 24) * k
			var side := 3.0 * k * fade
			draw_rect(Rect2(o + from.lerp(to, fly) - Vector2.ONE * side / 2, Vector2.ONE * side), cols[i % cols.size()])


## Aura dessinée (cartes du terminal) : disques fondus du bord vers le centre, aux teintes de ToolAura.MODES.
static func glow(ci: CanvasItem, at: Vector2, radius: float, level: float, mode: String, t: float) -> void:
	var p: Dictionary = ToolAura.MODES[mode]
	var speed: float = p.speed
	var tint: Color = p.tints[0].lerp(p.tints[1], (sin(t * speed) * sin(t * speed * 0.63 + 1.7) + 1.0) / 2.0)
	for i in 10:
		ci.draw_circle(at, radius * (1.0 - i * 0.08), Color(tint, minf(level, 1.0) * 0.07), true, -1.0, true)
