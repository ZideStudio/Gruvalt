class_name Chat
extends VBoxContainer
## Chat du groupe (multijoueur) et ses avis (arrivées, départs, invitations), au milieu à gauche de l'écran, discret :
## chaque ligne entre en fondu, reste SHOW s puis sort en fondu ; texte blanc sur un fond noir très léger.
## « Pseudo  -7  P1 : message » : pseudo, étage et phase lus chez nous (Steam, données du groupe), jamais dans le
## message. Touche `chat` (Entrée par défaut) : la ligne de saisie s'ouvre au même endroit et fige le joueur ; Entrée
## envoie, Échap annule sans ouvrir le menu. Seulement en groupe. Les textes reçus sont déjà inertes (Net, SafeText) ;
## ils ne servent jamais de format.

const SHOW := 5.0
const FADE_IN := 0.15
const FADE_OUT := 0.5
const LINES := 6
const WIDTH := 240.0
const FONT := 10
const BG := Color(0, 0, 0, 0.3)
const NOTICE := Color(0.78, 0.8, 0.84)  ## avis : un ton sous le blanc des messages

var _field := LineEdit.new()
var _was_in := false  ## en groupe au dernier changement
var _error := ""  ## dernier échec déjà affiché


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # pseudos et messages : jamais des clés
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_left = 8
	offset_right = 8
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 2)
	_field.visible = false
	_field.max_length = Net.CHAT_MAX
	_field.placeholder_text = tr("NET_CHAT_HINT")
	_field.context_menu_enabled = false
	_field.add_theme_font_size_override("font_size", UiKit.size(FONT))
	for s in ["normal", "focus"]:
		_field.add_theme_stylebox_override(s, _box(Color(0, 0, 0, 0.5)))
	_field.text_submitted.connect(_send)
	add_child(_field)
	Net.chat.connect(_on_chat)
	Net.arrived.connect(func(id: int) -> void: _add(tr("NET_JOINED_PRISON") % Net.name_of(id), NOTICE))
	Net.departed.connect(func(id: int) -> void: _add(tr("NET_LEFT_PRISON") % Net.name_of(id), NOTICE))
	Net.invited.connect(func(id: int) -> void: _add(tr("NET_INVITE_HUD") % Net.name_of(id), NOTICE))
	Net.group_changed.connect(_on_group)
	Net.host_changed.connect(func(id: int) -> void:
		_add(tr("NET_YOU_HOST_NOW") if id == Net.me() else tr("NET_NEW_HOST") % Net.name_of(id), NOTICE))


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("chat") or _field.visible or not Net.social():
		return
	var p := _player()
	if p == null or p.locked or p.menu_open:
		return
	get_viewport().set_input_as_handled()
	_field.visible = true
	_field.grab_focus()
	p.locked = true


## Échap pendant la saisie : la ligne se ferme, le menu ne s'ouvre pas.
func _input(e: InputEvent) -> void:
	if _field.visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _send(text: String) -> void:
	if not text.strip_edges().is_empty() and not Net.say(text):
		_add(tr("NET_CHAT_SLOW"), NOTICE)
	_close()


func _close() -> void:
	_field.clear()
	_field.release_focus()
	_field.visible = false
	var p := _player()
	if p:
		p.locked = false


func _on_chat(id: int, text: String) -> void:
	var head := Net.name_of(id)
	var where := NetPeople.where(id)
	_add(head + ("  " + where if not where.is_empty() else "") + " : " + text, Color.WHITE)


## Entrée dans un groupe (hébergé ou rejoint), sortie, échec : un avis.
func _on_group() -> void:
	var now := Net.in_group()
	if now and not _was_in:
		if not Net.host():
			_add(tr("NET_YOU_JOINED") % Net.name_of(Net.link.owner()), NOTICE)
		elif not Net.auto.hosted:  # hébergée d'elle-même : rien à dire tant qu'on y est seul
			_add(tr("NET_HOST_READY"), NOTICE)
	elif not now and _field.visible:
		_close()
	_was_in = now
	if Net.error != _error:
		_error = Net.error
		if not _error.is_empty():
			_add(tr(_error), NOTICE)


func _add(text: String, color: Color) -> void:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", _box(BG))
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiKit.size(FONT))
	l.add_theme_color_override("font_color", color)
	panel.add_child(l)
	add_child(panel)
	move_child(panel, _field.get_index())  # au-dessus de la ligne de saisie
	var w := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.size(FONT)).x
	l.custom_minimum_size.x = minf(ceilf(w) + 2.0, WIDTH - 8.0)  # ligne courte : fond à sa mesure
	var lines := get_children().filter(func(c: Node) -> bool: return c != _field)
	while lines.size() > LINES:
		lines.pop_front().free()
	panel.modulate.a = 0.0
	var t := panel.create_tween()
	t.tween_property(panel, "modulate:a", 1.0, FADE_IN)
	t.tween_interval(SHOW)
	t.tween_property(panel, "modulate:a", 0.0, FADE_OUT)
	t.tween_callback(panel.queue_free)


func _player() -> Player:
	var hud := get_parent() as Hud
	return hud.player if hud else null


static func _box(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.content_margin_left = 4
	b.content_margin_right = 4
	b.content_margin_top = 1
	b.content_margin_bottom = 1
	return b
