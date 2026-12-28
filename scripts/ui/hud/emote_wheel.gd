class_name EmoteWheel
extends Control
## Menu radial des emotes (Emotes), touche « emote » (G par défaut) maintenue : fond flouté et assombri (le même que
## l'inventaire, ToolInventory.BLUR_SHADER), anneau rond de quatre secteurs (haut, droite, bas, gauche : Emotes.ORDER),
## une icône dans chacun, le nom du secteur visé au centre. La souris, qui ne tourne plus la vue, vise un secteur (repère
## orange sur le bord intérieur) ; relâcher la touche ou cliquer lance l'emote visée, rien si la souris n'a pas bougé ;
## Échap referme. Grisés : la pioche ou le seau pas sur soi. S'ouvre en grandissant un peu.

const OUTER := 190.0  ## px, rayon extérieur de l'anneau
const INNER := 84.0  ## px, rayon intérieur
const POP := 8.0  ## px : le secteur visé déborde d'autant
const GAP := 0.05  ## rad de vide entre deux secteurs
const ICON := 58
const DEAD := 22.0  ## px de souris avant de viser un secteur
const REACH := 80.0  ## px de souris retenus au plus
const FADE := 0.12  ## s, ouverture
const ARC := 48  ## points d'un arc entier
const DIRS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

var player: Player
var _aim := Vector2.ZERO
var _pick := -1
var _bg := ColorRect.new()
var _blur := ShaderMaterial.new()
var _ring := Control.new()  ## anneau, icônes et nom : grandit à l'ouverture
var _icons: Array[Icon] = []
var _name: Label
var _open_t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = ToolInventory.BLUR_SHADER
	_blur.shader = sh
	_bg.material = _blur
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	for e: int in Emotes.ORDER:
		_icons.append(UiKit.icon(_ring, Emotes.ICONS[e], ICON, UiKit.TEXT))
	_name = UiKit.label(_ring, "", 13)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_name.size = Vector2(INNER * 2.0 - 28.0, INNER)
	resized.connect(_layout)
	visible = false


func _input(e: InputEvent) -> void:
	if not visible:
		if e.is_action_pressed("emote") and not e.is_echo() and player.emotes.can() \
				and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_open()
			get_viewport().set_input_as_handled()
		return
	if e.is_action_released("emote") or e.is_action_pressed("hit"):
		_close(true)
	elif e.is_action_pressed("ui_cancel"):
		_close(false)
	elif e is InputEventMouseMotion:
		_aim = (_aim + (e as InputEventMouseMotion).screen_relative).limit_length(REACH)
		_refresh()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if not player.emotes.can():
		_close(false)
		return
	_open_t = minf(_open_t + delta / FADE, 1.0)
	var s := smoothstep(0.0, 1.0, _open_t)
	_blur.set_shader_parameter("amount", s)
	_ring.modulate.a = s
	_ring.pivot_offset = _ring.size / 2.0
	_ring.scale = Vector2.ONE * lerpf(0.88, 1.0, s)


func _open() -> void:
	visible = true
	_open_t = 0.0
	_aim = Vector2.ZERO
	_pick = -1
	_layout()
	_refresh()


## go : lance l'emote visée, s'il y en a une de possible.
func _close(go: bool) -> void:
	visible = false
	if go and _pick >= 0 and player.emotes.usable(Emotes.ORDER[_pick]):
		player.world.sfx.ui("click")
		player.emotes.play(Emotes.ORDER[_pick])


## Icônes au milieu de leur secteur, nom au centre.
func _layout() -> void:
	var c := _ring.size / 2.0
	for i in _icons.size():
		_icons[i].position = c + DIRS[i] * (INNER + OUTER) / 2.0 - Vector2.ONE * ICON / 2.0
	_name.position = c - _name.size / 2.0


func _refresh() -> void:
	var was := _pick
	_pick = -1
	if _aim.length() >= DEAD:
		var best := -INF
		for i in DIRS.size():
			var d: float = _aim.normalized().dot(DIRS[i])
			if d > best:
				best = d
				_pick = i
	if _pick != was and _pick >= 0:
		player.world.sfx.ui("hover", Sfx.HOVER_DB)
	for i in _icons.size():
		var on := player.emotes.usable(Emotes.ORDER[i])
		_icons[i].modulate = Color(1, 1, 1, 1.0 if on else 0.3)
		_icons[i].scale = Vector2.ONE * (1.12 if i == _pick and on else 1.0)
		_icons[i].pivot_offset = Vector2.ONE * ICON / 2.0
	var shown := _pick if _pick >= 0 else -1
	_name.text = tr(Emotes.NAMES[Emotes.ORDER[shown]]) if shown >= 0 else tr("EMOTE")
	_name.add_theme_color_override("font_color", UiKit.ACCENT if shown >= 0 else UiKit.DIM)
	_ring.queue_redraw()


func _draw_ring() -> void:
	var c := _ring.size / 2.0
	for i in DIRS.size():
		var mid: float = (DIRS[i] as Vector2).angle()
		var on := player.emotes.usable(Emotes.ORDER[i])
		var hot := i == _pick and on
		var fill := Color(UiKit.ACCENT.darkened(0.35), 0.9) if hot else Color(UiKit.PANEL, 0.82 if on else 0.5)
		var out := OUTER + (POP if hot else 0.0)
		_sector(c, INNER, out, mid - PI / 4.0 + GAP, mid + PI / 4.0 - GAP, fill)
		var edge := UiKit.ACCENT if hot else Color(1, 1, 1, 0.14)
		_ring.draw_arc(c, out, mid - PI / 4.0 + GAP, mid + PI / 4.0 - GAP, ARC / 4, edge, 3.0 if hot else 2.0, true)
	_ring.draw_circle(c, INNER - 10.0, Color(UiKit.PANEL, 0.9))
	_ring.draw_arc(c, INNER - 10.0, 0.0, TAU, ARC, Color(1, 1, 1, 0.14), 2.0, true)
	if _aim.length() >= DEAD:  # repère de la visée, sur le bord intérieur
		var a := _aim.angle()
		_ring.draw_arc(c, INNER - 4.0, a - 0.22, a + 0.22, 8, UiKit.ACCENT, 5.0, true)


## Secteur d'anneau plein, de r0 à r1, d'a0 à a1 (rad).
func _sector(c: Vector2, r0: float, r1: float, a0: float, a1: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := maxi(int(ARC * (a1 - a0) / TAU), 2)
	for k in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, float(k) / n)) * r1)
	for k in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(a1, a0, float(k) / n)) * r0)
	_ring.draw_colored_polygon(pts, col)
