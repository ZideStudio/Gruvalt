class_name TerminalView
extends RefCounted
## Vue écran du terminal (Terminal) : s'en servir (clic ou E) l'allume et cadre la caméra pile devant son écran
## (ScreenUI.focus) ; la souris pilote l'interface sous une petite pioche (MenuCursor) ; action secondaire : page
## précédente, comme un appui bref sur Échap ; molette : la liste visée défile. Échap maintenu HOLD (le bouton rouge se
## remplit), Échap à l'accueil, ou le joueur emporté (Roombot, bloc qui le repousse) : la vue revient au joueur, l'écran
## reste allumé sur sa page. Le bouton rouge (TerminalNav) :
## pareil, et le terminal s'éteint, pour retrouver son accueil. Du HUD, seul le panneau d'information reste (cartes
## du tutoriel).

const CURSOR := 0.7  # pioche plus petite que celle du menu
const MOVED := 0.3  # le joueur déplacé de plus que ça (m) : la vue lui revient
const HOLD := 100  # Échap tenu ce temps (ms) : la vue revient au joueur ; relâché avant : page précédente

var t: Terminal
var _layer: CanvasLayer
var _at := Vector3.ZERO  # où se tenait le joueur en s'en servant
var _off := false  # sortie par le bouton rouge : le terminal s'éteint
var _esc_at := -1  # instant de l'appui sur Échap pas encore relâché (ms), -1 sinon


func _init(terminal: Terminal) -> void:
	t = terminal
	t.screen.key_handler = _key
	t.screen.focus_changed.connect(_on_focus)


func enter() -> void:
	var p := t.world.player
	if t.power.cut or t.screen.focused or p.locked:
		return
	if not t.power.on:
		t.power.on = true
		t.power.show()
	_at = p.global_position
	t.screen.focus(p)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # la pioche dessinée tient lieu de souris
	p.hud.visible = true
	p.hud.screen_view = true
	_layer = CanvasLayer.new()
	_layer.layer = 40  # sous le menu d'Échap (50)
	var cursor := MenuCursor.new()
	cursor.world = t.world
	cursor.size_k = CURSOR
	_layer.add_child(cursor)
	t.world.add_child(_layer)
	cursor.show_cursor(true)


## off : le terminal s'éteint aussi (bouton rouge).
func leave(off := false) -> void:
	_off = off
	if t.screen.focused:
		t.screen.unfocus()


## Chaque image de la vue écran (Terminal._process) : emporté loin du terminal, le joueur retrouve sa vue. À
## l'horizontale seulement : un saut en entrant retombe sans la quitter. Échap tenu : le bouton rouge se remplit.
func watch() -> void:
	if _esc_at >= 0:
		var held := Time.get_ticks_msec() - _esc_at
		if not Input.is_action_pressed("ui_cancel"):
			_esc_at = -1
			t.hold(0.0)
			t.back()
		elif held >= HOLD:
			leave()
		else:
			t.hold(held / float(HOLD))
	var d := t.world.player.global_position - _at
	if t.screen.focused and Vector2(d.x, d.z).length() > MOVED:
		leave()


func _on_focus(on: bool) -> void:
	t.desc_hint = on
	if on:
		return
	_esc_at = -1
	t.hold(0.0)
	t.world.player.hud.screen_view = false
	if is_instance_valid(t.world.items):
		t.world.items.forge_return()  # pioche forgée : l'ancienne part au stockage
	if _layer:
		_layer.queue_free()
		_layer = null
	if _off:
		_off = false
		t.path = []
		t.power.on = false
		t.power.show()


## Touches et clics avant l'interface : l'action secondaire revient en arrière ; Échap attend son relâchement (watch)
## pour savoir s'il est bref ou tenu, sauf à l'accueil, où il rend la vue au joueur tout de suite (ScreenUI).
func _key(e: InputEvent) -> bool:
	if e.is_action_pressed("alt"):
		t.back()
		return true
	if e.is_action_pressed("ui_cancel") and t.can_back():
		_esc_at = Time.get_ticks_msec()
		return true
	return false
