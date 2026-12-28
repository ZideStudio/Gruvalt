class_name ToolInventory
extends CanvasLayer
## Inventaire des outils (touche « inventory », Tab par défaut) : fond flouté et assombri, un emplacement par outil
## sur soi, sur le même arc que la barre du HUD, chacun avec sa touche ; on les réordonne à la souris : l'outil saisi suit le curseur en petit, et les emplacements montent l'ordre obtenu en
## direct, enregistré au relâchement (GameState.order_tools). La partie continue derrière, le joueur ne bouge plus.

const FADE := 0.15
const ICON := 64.0
const STEP := 120.0
const GHOST := 34.0  # outil tenu sous le curseur
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	float lod = 3.0 * amount;
	vec2 px = SCREEN_PIXEL_SIZE * 5.0 * amount;
	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb * 0.4;
	c += textureLod(screen_tex, SCREEN_UV + px, lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV - px, lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), lod).rgb * 0.15;
	float dark = mix(0.42, 0.25, length(UV - 0.5));  // assombri, davantage sur les bords
	COLOR = vec4(c * mix(1.0, dark, amount), 1.0);
}
"""

var world: MineFloor
var is_open := false
var _bg := ColorRect.new()
var _mat := ShaderMaterial.new()
var _root := Control.new()
var _row := Control.new()  # centre de l'arc des emplacements
var _slots: Array[ToolSlot] = []
var _keys: Array[Label] = []
var _ghost := Icon.new()
var _order := []  # outils affichés (aperçu pendant un glissé)
var _drag := ""  # outil saisi
var _fade: Tween
var _head: VBoxContainer  # titre et consigne, retraduits à chaque ouverture


func _ready() -> void:
	layer = 40  # sous le menu d'Échap
	visible = false
	var sh := Shader.new()
	sh.code = BLUR_SHADER
	_mat.shader = sh
	_bg.material = _mat
	add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # textes passés par tr() à l'ouverture
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a = 0.0
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var head := VBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	head.offset_top = -150
	head.offset_bottom = -70
	head.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_row)
	_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_row.offset_top = 60
	_row.offset_bottom = 60
	for i in GameState.SLOT_IDS.size():
		var s := ToolSlot.new(ICON)
		s.icon.pivot_offset = Vector2(ICON, ICON) / 2
		_row.add_child(s)
		_slots.append(s)
		var k := UiKit.label(s, "", 14, UiKit.DIM)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.position = Vector2(0, s.size.y + 2)
		k.size.x = s.size.x
		_keys.append(k)
	_ghost.size = Vector2(GHOST, GHOST)
	_ghost.visible = false
	_root.add_child(_ghost)
	_head = head


func open() -> void:
	if is_open:
		return
	is_open = true
	world.player.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # souris libre, dessinée par le jeu (GameCursor)
	for c in _head.get_children():
		c.queue_free()
	UiKit.title(_head, tr("TOOLS"), 26).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_head, tr("TOOLS_REORDER"), 13, UiKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in _keys.size():
		var action := "tool_%d" % (i + 1)
		if not GameState.KEYS.has(action):  # une étiquette par sorte d'emplacement (SLOT_IDS), six touches seulement
			_keys[i].text = ""
			continue
		var button := Settings.mouse_button(action)
		_keys[i].text = "" if button else Settings.key_label(action)
		for c in _keys[i].get_children():
			c.free()
		if button:
			UiKit.icon(_keys[i], "mouse_%d" % button, 18).position.x = (_keys[i].size.x - 18) / 2
	_order = GameState.tool_slots()
	ToolBar.arc(_slots, _order.size(), minf(STEP, 560.0 / maxf(_order.size(), 1.0)), 10.0, 0.06, 0.05)  # autant d'emplacements que d'outils sur soi
	_drag = ""
	_refresh()
	visible = true
	_fade_to(1.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_drop()
	if not world.menu.is_open:
		world.player.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_fade_to(0.0).tween_callback(func():
		if not is_open:
			visible = false)


func _fade_to(v: float) -> Tween:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_method(func(a: float):
		_mat.set_shader_parameter("amount", a)
		_root.modulate.a = a, _root.modulate.a, v, FADE)
	return _fade


func _process(_delta: float) -> void:
	if is_open and world.player.locked:  # cinématique, vue écran : l'inventaire se referme
		close()


func _unhandled_input(e: InputEvent) -> void:
	var p := world.player
	if not is_open and e.is_action_pressed("inventory") and not p.locked and not p.menu_open:
		get_viewport().set_input_as_handled()
		open()


## Ouvert, l'inventaire prend tout : sa touche ou Échap le ferment, la souris réordonne.
func _input(e: InputEvent) -> void:
	if not is_open:
		return
	if e.is_action_pressed("inventory") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if e.pressed:
			var i := _at(true)
			if i >= 0 and _order[i] != "":  # un emplacement vide ne se déplace pas
				_drag = _order[i]
				_ghost.kind = GameState.slot_kind(_drag)
				_ghost.queue_redraw()
				_ghost.visible = true
		else:
			_drop()
		_move()
	elif e is InputEventMouseMotion:
		_move()


## Emplacement rempli sous la souris (exact : seulement s'il est dans son cadre), sinon le plus proche, ou -1.
func _at(exact: bool) -> int:
	var m := _row.get_local_mouse_position()
	var best := -1
	var dist := INF
	for i in _order.size():
		var s := _slots[i]
		var d := m.distance_to(s.position + s.size / 2)
		if d < dist and (not exact or Rect2(s.position, s.size).grow(8).has_point(m)):
			best = i
			dist = d
	return best


## Suit la souris : l'outil tenu sous le curseur, l'ordre obtenu en aperçu.
func _move() -> void:
	if _drag != "":
		_ghost.position = _root.get_local_mouse_position() - _ghost.size / 2
		var order := _order.filter(func(t): return t != _drag)
		order.insert(_at(false), _drag)
		if order != _order:
			_order = order
	_refresh()


func _drop() -> void:
	if _drag != "":
		GameState.order_tools(_order)
	_drag = ""
	_ghost.visible = false


func _refresh() -> void:
	var hover := -1 if _drag != "" else _at(true)
	for i in _slots.size():
		var s := _slots[i]
		var t: String = _order[i] if i < _order.size() else ""
		if t != s.id and t != "":
			s.icon.scale = Vector2.ONE * 0.8
			create_tween().tween_property(s.icon, "scale", Vector2.ONE, 0.12)
		s.show_tool(t)
		var held := t != "" and t == _drag
		s.light(held or i == hover)
		s.icon.modulate = Color(1, 1, 1, 0.25) if held else Color.WHITE  # place de l'outil tenu : en fantôme
