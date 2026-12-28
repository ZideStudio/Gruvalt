class_name SaveNameField
extends Control
## Saisie du nom d'une sauvegarde (MenuSaves), sur une ligne : barre de saisie qui clignote, texte qui défile pour la
## garder visible (on voit la fin de ce qu'on tape) ; flèches, Début et Fin la déplacent (haut : au début, bas : à la
## fin) ; Retour arrière et Suppr effacent autour d'elle. Les touches arrivent par MenuSaves.key (PauseMenu._input).

const BLINK := 0.5  # s allumée, puis éteinte
const OUTLINE := Color(0, 0, 0, 0.85)  # comme les textes du menu (MenuTheme)

var text := ""
var caret := 0
var _size := 16
var _scroll := 0.0
var _t := 0.0


func _init(start: String, font: int) -> void:
	text = start
	caret = start.length()
	_size = UiKit.size(font)
	custom_minimum_size.y = UiKit.TEXT_FONT.get_height(_size)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func key(e: InputEventKey, max_length: int) -> void:
	match e.keycode:
		KEY_LEFT:
			caret = maxi(0, caret - 1)
		KEY_RIGHT:
			caret = mini(text.length(), caret + 1)
		KEY_HOME, KEY_UP:
			caret = 0
		KEY_END, KEY_DOWN:
			caret = text.length()
		KEY_BACKSPACE:
			if caret > 0:
				text = text.erase(caret - 1, 1)
				caret -= 1
		KEY_DELETE:
			text = text.erase(caret, 1)
		_:
			if e.unicode >= 32 and text.length() < max_length:
				text = text.insert(caret, String.chr(e.unicode))
				caret += 1
	_t = 0.0  # la barre se rallume à chaque touche


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	var font := UiKit.TEXT_FONT
	var room := size.x - 2.0
	var at := font.get_string_size(text.left(caret), HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	var full := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	_scroll = clampf(_scroll, at - room, at)  # la barre toujours dans le cadre
	_scroll = clampf(_scroll, 0.0, maxf(0.0, full - room))  # pas de vide à droite en effaçant
	var base := Vector2(-_scroll, (size.y + font.get_ascent(_size) - font.get_descent(_size)) * 0.5)
	draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 4, OUTLINE)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, UiKit.ACCENT)
	if fmod(_t, BLINK * 2.0) < BLINK:
		var top := base.y - font.get_ascent(_size) + 1.0
		draw_rect(Rect2(at - _scroll, top, 1.0, font.get_ascent(_size)), UiKit.ACCENT)
