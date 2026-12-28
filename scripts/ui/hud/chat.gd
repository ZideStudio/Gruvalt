class_name Chat
extends VBoxContainer
## Chat du groupe (multijoueur) et ses avis (arrivées, départs, invitations), au milieu à gauche de l'écran, discret :
## chaque ligne entre en fondu, reste SHOW s puis sort en fondu ; texte blanc sur un fond noir très léger.
## « Pseudo  -7  P1 : message » : pseudo, étage et phase lus chez nous (Steam, données du groupe), jamais dans le
## message. Touche `chat` (Entrée par défaut) : la ligne de saisie s'ouvre, fige le joueur et montre l'historique de la
## session (ChatHistory) sous la pioche du jeu (GameCursor) ; molette ou Page haut / bas pour remonter ; Entrée envoie,
## Échap annule sans ouvrir le menu. Le tout pousse vers le haut depuis un bas fixe : la saisie ne bouge pas.
## Seulement en groupe ; vidé en entrant dans un groupe comme en le quittant, le journal sur le disque reste (ChatLog).
## Les textes reçus sont déjà inertes (Net, SafeText) ; ils ne servent jamais de format.

const SHOW := 5.0
const FADE_IN := 0.15
const FADE_OUT := 0.5
const LINES := 6
const BOTTOM := 40.0  # bas du chat, sous le milieu de l'écran (px)
const NOTICE := Color(0.78, 0.8, 0.84)  ## avis : un ton sous le blanc des messages

var _history := ChatHistory.new()
var _feed := VBoxContainer.new()  # lignes du moment, qui s'effacent seules
var _field := LineEdit.new()
var _log := ChatLog.new()
var _was_in := false  ## en groupe au dernier changement
var _error := ""  ## dernier échec déjà affiché


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # pseudos et messages : jamais des clés
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_top = BOTTOM
	offset_bottom = BOTTOM
	offset_left = 8
	offset_right = 8
	custom_minimum_size.x = ChatHistory.WIDTH
	add_theme_constant_override("separation", 2)
	add_child(_history)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.add_theme_constant_override("separation", 2)
	add_child(_feed)
	_field.visible = false
	_field.max_length = Net.CHAT_MAX
	_field.placeholder_text = tr("NET_CHAT_HINT")
	_field.context_menu_enabled = false
	_field.add_theme_font_size_override("font_size", UiKit.size(ChatHistory.FONT))
	for s in ["normal", "focus"]:
		_field.add_theme_stylebox_override(s, ChatHistory.box(Color(0, 0, 0, 0.5)))
	_field.text_submitted.connect(_send)
	add_child(_field)
	Net.chat.connect(_on_chat)
	Net.arrived.connect(func(id: int) -> void: _add(tr("NET_JOINED_PRISON") % Net.name_of(id), NOTICE))
	Net.departed.connect(func(id: int) -> void: _add(tr("NET_LEFT_PRISON") % Net.name_of(id), NOTICE))
	Net.invited.connect(func(id: int) -> void: _add(tr("NET_INVITE_HUD") % Net.name_of(id), NOTICE))
	Net.group_changed.connect(_on_group)
	Net.host_changed.connect(func(id: int) -> void:
		_add(tr("NET_YOU_HOST_NOW") if id == Net.me() else tr("NET_NEW_HOST") % Net.name_of(id), NOTICE))
	Net.received.connect(func(id: int, kind: int, bytes: PackedByteArray) -> void:
		if kind == Wire.CLIMB:
			_add(NetClimb.notice(WireClimb.read_climb(bytes), Net.name_of(id)), NOTICE))


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("chat") or _field.visible or not Net.social():
		return
	var p := _player()
	if p == null or p.locked or p.menu_open:
		return
	get_viewport().set_input_as_handled()
	_feed.visible = false
	_history.open()
	_field.visible = true
	_field.grab_focus()
	p.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # la pioche du jeu (GameCursor) tient lieu de souris


## Saisie ouverte : Échap la ferme sans ouvrir le menu ; molette (partout) et Page haut / bas font défiler.
func _input(e: InputEvent) -> void:
	if not _field.visible:
		return
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif e is InputEventMouseButton and e.pressed:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			get_viewport().set_input_as_handled()
			var k := b.factor if b.factor > 0.0 else 1.0  # pavé tactile : crans fractionnaires
			_history.scroll_by(ChatHistory.STEP * k * (-1.0 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		else:
			_field.grab_focus.call_deferred()  # un clic ailleurs ne coupe pas la saisie
	elif e is InputEventKey and e.pressed:
		var key := (e as InputEventKey).keycode
		if key == KEY_PAGEUP or key == KEY_PAGEDOWN:
			get_viewport().set_input_as_handled()
			_history.page(-1 if key == KEY_PAGEUP else 1)


func _send(text: String) -> void:
	if not text.strip_edges().is_empty() and not Net.say(text):
		_add(tr("NET_CHAT_SLOW"), NOTICE, false)
	_close()


func _close() -> void:
	_field.clear()
	_field.release_focus()
	_field.visible = false
	_history.close()
	_feed.visible = true
	var p := _player()
	if p:
		p.locked = false
		if not p.menu_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_chat(id: int, text: String) -> void:
	var head := Net.name_of(id)
	var where := NetPeople.where(id)
	_add(head + ("  " + where if not where.is_empty() else "") + " : " + text, Color.WHITE)


## Entrée dans un groupe (hébergé ou rejoint), sortie : chat vidé, puis un avis ; échec : un avis.
func _on_group() -> void:
	var now := Net.in_group()
	if now != _was_in:
		if not now and _field.visible:
			_close()
		_clear()
	if now and not _was_in:
		if not Net.host():
			_add(tr("NET_YOU_JOINED") % Net.name_of(Net.link.owner()), NOTICE)
		elif not Net.auto.hosted:  # hébergée d'elle-même : rien à dire tant qu'on y est seul
			_add(tr("NET_HOST_READY"), NOTICE)
	_was_in = now
	if Net.error != _error:
		_error = Net.error
		if not _error.is_empty():
			_add(tr(_error), NOTICE)


## keep : la ligne entre aussi au journal sur le disque (pas les simples rappels, « trop vite »).
func _add(text: String, color: Color, keep := true) -> void:
	_history.add(text, color)
	if keep:
		_log.write(text)
	var panel := ChatHistory.line(_feed, text, color)
	while _feed.get_child_count() > LINES:
		_feed.get_child(0).free()
	panel.modulate.a = 0.0
	var t := panel.create_tween()
	t.tween_property(panel, "modulate:a", 1.0, FADE_IN)
	t.tween_interval(SHOW)
	t.tween_property(panel, "modulate:a", 0.0, FADE_OUT)
	t.tween_callback(panel.queue_free)


func _clear() -> void:
	_history.clear()
	for c in _feed.get_children():
		c.free()


func _player() -> Player:
	var hud := get_parent() as Hud
	return hud.player if hud else null
