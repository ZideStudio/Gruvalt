class_name GlassWords
extends Node
## Mots sur les vitres de la cabine au 0 (Surface), dès la phase 2 : une phrase sur toute la largeur des portes
## fermées, lue de l'intérieur, un bout après l'autre : en flash (d'un coup, au centre, le temps de le lire) ou en
## défilement (il traverse la vitre de droite à gauche), durées selon le nombre de mots ; la phrase est partie avant
## que les portes ne s'ouvrent (duration). Phase 2, toujours : « Vous n'auriez pas dû » avant qu'elles s'ouvrent (say),
## « Sage décision » une fois refermées à la main (after). Phase 3 : un message tiré au hasard (MESSAGES), sa première
## moitié avant, la seconde après. Texte rendu dans un SubViewport en trois canaux (halo, bord noir, lettre blanche :
## SurfaceShaders.GLASS_WORDS, sur un pan collé à chaque panneau). Le halo, bordure des lettres, montre le cratère vert,
## figé : une image prise une fois depuis la cabine, qui ne suit ni la vue ni ce qu'il y a derrière.

const SIZE := Vector2i(700, 1000)  # texture, aux proportions des portes (DOOR_W × DOOR_H)
const LINE := 0.36  # hauteur du texte (part de la hauteur des portes, depuis le haut)
const FONT := 110  # défilement (il traverse : la largeur n'y compte pas)
const FLASH_PX := 300  # flash : réduit jusqu'à tenir dans la largeur des portes (mots courts : très gros)
const BIG := 360  # « big » : de même
const MARGIN := 40  # flash : marge totale dans la largeur des portes (px)
const HALO := 26  # bordure autour des lettres (px)
const EDGE := 6
const FLASH := Vector2(0.7, 0.45)  # flash : durée de base, et par mot (s)
const SCROLL := Vector2(1.1, 0.5)  # défilement : durée de base, et par mot (s)
const GAP := 0.1  # avant le premier bout (s)
const OVERLAP := 0.3  # un bout commence avant que le précédent soit parti (s)
## Vitres qui scintillent tant que la phrase s'écrit : durée du mensonge, puis du vrai (s), au début et à la fin.
const LIE := Vector2(0.45, 0.07)
const TRUTH := Vector2(0.06, 0.4)
## Bouts d'une phrase : [clé, "flash" ou "scroll", "big" en option].
const SCRIPTS := {
	"GLASS_SHOULD_NOT": [["GLASS_SHOULD_NOT_1", "scroll"], ["GLASS_SHOULD_NOT_2", "flash", "big"], ["GLASS_SHOULD_NOT_3", "scroll"]],
	"GLASS_WISE": [["GLASS_WISE_1", "flash"], ["GLASS_WISE_2", "scroll"]],
}
## Phase 3 : [avant l'ouverture, après la fermeture], chacun en bouts comme SCRIPTS.
const MESSAGES := [
	[[["GLASS_REPEAT_1", "scroll"], ["GLASS_REPEAT_2", "flash", "big"]], [["GLASS_REPEAT_3", "flash"], ["GLASS_REPEAT_4", "scroll"]]],
	[[["GLASS_NOTHING_1", "scroll"], ["GLASS_NOTHING_2", "flash", "big"]], [["GLASS_NOTHING_3", "scroll"]]],
	[[["GLASS_WASTE_1", "flash"], ["GLASS_WASTE_2", "scroll"]], [["GLASS_WASTE_3", "flash"], ["GLASS_WASTE_4", "scroll"]]],
	[[["GLASS_DANGER_1", "flash"], ["GLASS_DANGER_2", "flash", "big"]], [["GLASS_DANGER_3", "scroll"], ["GLASS_DANGER_4", "flash", "big"]]],
	[[["GLASS_FAILURE_1", "flash"], ["GLASS_FAILURE_2", "scroll"]], [["GLASS_FAILURE_3", "flash"], ["GLASS_FAILURE_4", "scroll"]]],
	[[["GLASS_KNOW_1", "flash"], ["GLASS_KNOW_2", "scroll"]], [["GLASS_KNOW_3", "scroll"]]],
	[[["GLASS_NOBODY_1", "flash"], ["GLASS_NOBODY_2", "scroll"]], [["GLASS_NOBODY_3", "flash", "big"], ["GLASS_NOBODY_4", "scroll"]]],
	[[["GLASS_GREEN_1", "scroll"], ["GLASS_GREEN_2", "flash", "big"]], [["GLASS_GREEN_3", "scroll"], ["GLASS_GREEN_4", "flash", "big"]]],
]
const CHANNELS := [[Color(1, 0, 0), HALO], [Color(0, 1, 0), EDGE], [Color(0, 0, 1), 0]]  # halo, bord, lettre
const SHOT := Vector2i(350, 500)  # image figée du cratère vert, aux proportions des portes
const EYE := Vector3(0, 1.55, 0)  # d'où elle est prise : au milieu de la cabine, vers le dehors (+z)

var s: Surface
var vp := SubViewport.new()
var _shot := SubViewport.new()
var _mat := ShaderMaterial.new()
var _quads: Array[MeshInstance3D] = []
var _t := 0.0
var _hold := 0.0  # avant que les vitres changent encore (s)
var _lying := false
var _parts := []  # [nœud, façon, durée (s), largeur (px)]


## Avant que les portes s'ouvrent, ou null. Phase 2 : « Vous n'auriez pas dû » (portes sur le grillé), « Sage
## décision » si leur fusible a déjà cédé (partie quittée pendant la chute douce), rien si elles forcent. Phase 3 : la
## première moitié d'un message tiré au hasard, jamais deux fois de suite le même (GameState.glass_said : 1 + son rang).
static func say(surface: Surface) -> GlassWords:
	var parts := []
	if GameState.phase == 2 and Fuses.doors() == "wide":
		parts = SCRIPTS.GLASS_SHOULD_NOT
	elif GameState.phase == 2 and Fuses.doors().is_empty() and Fuses.open():
		parts = SCRIPTS.GLASS_WISE
	elif GameState.phase >= 3:
		var last := GameState.glass_said - 1
		if last >= MESSAGES.size():
			last = -1
		var k := randi() % (MESSAGES.size() - (1 if last >= 0 else 0))
		if last >= 0 and k >= last:
			k += 1
		GameState.glass_said = k + 1
		parts = MESSAGES[k][0]
	return null if parts.is_empty() else show(surface, parts)


## Portes refermées à la main : phase 2, « Sage décision » ; phase 3, la seconde moitié du message de l'arrivée.
static func after(surface: Surface) -> GlassWords:
	if GameState.phase < 3:
		return show(surface, SCRIPTS.GLASS_WISE)
	return show(surface, MESSAGES[clampi(GameState.glass_said - 1, 0, MESSAGES.size() - 1)][1])


static func show(surface: Surface, parts: Array) -> GlassWords:
	var g := GlassWords.new()
	g.s = surface
	surface.add_child(g)
	g._build(parts)
	return g


## Temps qu'il faut pour tout écrire, phrase partie (s) : SurfaceArrival attend la fin avant d'ouvrir ou de chuter.
func duration() -> float:
	var t := GAP
	for p in _parts:
		t += p[2] - OVERLAP
	return t + OVERLAP


## Les vitres mentent-elles à cet instant ? Elles scintillent le temps de la phrase, le vrai gagne peu à peu ; après
## elle, plus que le vrai (Surface).
func lying() -> bool:
	return _lying


func _process(delta: float) -> void:
	_t += delta
	var k := _t / duration()
	if k >= 1.0:
		_lying = false
		return
	_hold -= delta
	if _hold > 0.0:
		return
	_lying = not _lying
	var span := LIE if _lying else TRUTH
	_hold = lerpf(span.x, span.y, k) * randf_range(0.6, 1.4)


func _build(parts: Array) -> void:
	vp.size = SIZE
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	vp.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for part in parts:
		var text := s.tr(part[0])
		var holder := Control.new()
		holder.visible = false
		vp.add_child(holder)
		var px := FONT
		if part[1] == "flash":  # le plus gros possible, sans dépasser la largeur des portes
			px = BIG if part.size() > 2 and part[2] == "big" else FLASH_PX
			while px > 24 and _width(text, px) > SIZE.x - MARGIN:
				px -= 8
		var size := _glyphs(holder, text, px)
		holder.position = Vector2((SIZE.x - size.x) / 2.0, SIZE.y * LINE - size.y / 2.0)
		var words := text.split(" ", false).size()
		var span: Vector2 = FLASH if part[1] == "flash" else SCROLL
		_parts.append([holder, part[1], span.x + span.y * words, size.x])
	_still()
	_glass()
	_play()


static func _width(text: String, px: int) -> float:
	return UiKit.TEXT_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.size(px)).x + 2 * HALO


## Les trois calques d'un texte, chacun dans son canal, dans parent ; sa taille, halo compris.
func _glyphs(parent: Control, text: String, px: int) -> Vector2:
	for ch in CHANNELS:
		var l := Label.new()
		l.text = text
		l.position = Vector2.ONE * HALO
		l.add_theme_font_override("font", UiKit.TEXT_FONT)
		l.add_theme_font_size_override("font_size", UiKit.size(px))
		l.add_theme_color_override("font_color", ch[0])
		l.add_theme_color_override("font_outline_color", ch[0])
		l.add_theme_constant_override("outline_size", ch[1] * 2)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		l.material = add
		parent.add_child(l)
	return UiKit.TEXT_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.size(px)) + Vector2.ONE * 2 * HALO


## Image figée du cratère vert pour la bordure des lettres : rendue une fois depuis la cabine, gardée ensuite.
func _still() -> void:
	_shot.size = SHOT
	_shot.world_3d = s.green_world_3d()
	_shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.fov = 62.0
	_shot.add_child(cam)
	add_child(_shot)
	var eye := EYE + Vector3(0, 0, Elevator.CABIN_Z)
	cam.look_at_from_position(eye, eye + Vector3(0, -0.12, 1))
	cam.current = true


## Un pan par panneau, collé à sa face intérieure, avec sa part du texte (lue de l'intérieur : -x à droite).
func _glass() -> void:
	var panel := Elevator.DOOR_W / 4
	var sh := Shader.new()
	sh.code = SurfaceShaders.GLASS_WORDS
	_mat.shader = sh
	_mat.set_shader_parameter("words", vp.get_texture())
	_mat.set_shader_parameter("view", _shot.get_texture())
	for g in s.w.elevator.glass:
		var q := QuadMesh.new()
		q.size = Vector2(panel, Elevator.DOOR_H)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _mat
		mi.position.z = -0.0265  # face intérieure
		mi.layers = MineFloor.CABIN
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("part", Vector2(0.5 - float(g.get_meta("closed_x")) / Elevator.DOOR_W + 0.125, -0.25))
		g.add_child(mi)
		_quads.append(mi)


## Un bout après l'autre, un peu les uns sur les autres (OVERLAP) : flash (d'un coup, puis parti) ou défilement (il
## traverse de droite à gauche).
func _play() -> void:
	var at := GAP
	for p in _parts:
		var node: Control = p[0]
		var t := create_tween()
		t.tween_interval(at)
		t.tween_callback(node.show)
		if p[1] == "scroll":
			t.tween_property(node, "position:x", -p[3], p[2]).from(float(SIZE.x))
		else:
			t.tween_interval(p[2])
		t.tween_callback(node.hide)
		at += p[2] - OVERLAP


## Départ du 0 : pans retirés.
func clear() -> void:
	queue_free()


func _exit_tree() -> void:
	for mi in _quads:
		if is_instance_valid(mi):
			mi.queue_free()
