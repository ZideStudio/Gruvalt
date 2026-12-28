class_name MenuTheme
extends RefCounted
## Thème du menu Échap (PauseMenu) : textes sans fond, cernés de noir pour rester lisibles sur un fond clair ; survol
## orangé, option bloquée assombrie ; curseurs, crans et barres discrets. Fond flouté et assombri (BLUR_SHADER).
## Listes, infobulles et modales du menu : panneaux sombres cernés (panel).

const OFF := Color(0.36, 0.37, 0.39)  # option bloquée
const BG := Color(0.07, 0.075, 0.09, 0.97)  # panneaux par-dessus la page
const EDGE := Color(1, 1, 1, 0.16)
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	float lod = 3.0 * amount;
	vec2 px = SCREEN_PIXEL_SIZE * 5.0 * amount;
	vec3 c = textureLod(screen_tex, SCREEN_UV, lod).rgb * 0.4;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, SCREEN_UV - px, lod).rgb * 0.15;
	// Assombri, et plus encore à gauche, sous les textes : un fond clair ne les noie pas.
	float dark = mix(0.28, 0.5, smoothstep(0.1, 0.8, UV.x));
	COLOR = vec4(c * mix(1.0, dark, amount), 1.0);
}
"""


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = UiKit.TEXT_FONT
	t.default_font_size = UiKit.size(18)
	for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(s, "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", UiKit.TEXT)
	t.set_color("font_hover_color", "Button", UiKit.ACCENT)
	t.set_color("font_pressed_color", "Button", UiKit.ACCENT.lightened(0.3))
	t.set_color("font_hover_pressed_color", "Button", UiKit.ACCENT.lightened(0.3))
	t.set_color("font_disabled_color", "Button", OFF)
	for type in ["Button", "Label"]:
		t.set_color("font_outline_color", type, Color(0, 0, 0, 0.85))
		t.set_constant("outline_size", type, 4)
	var line := UiKit.flat(Color(1, 1, 1, 0.25), 2)
	line.content_margin_top = 2
	line.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", line)
	t.set_stylebox("grabber_area", "HSlider", UiKit.flat(UiKit.ACCENT, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", UiKit.flat(UiKit.ACCENT.lightened(0.2), 2))
	t.set_icon("tick", "HSlider", _tick())
	var bar := UiKit.flat(Color(1, 1, 1, 0.06), 2)
	bar.set_content_margin_all(2)
	t.set_stylebox("scroll", "VScrollBar", bar)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", UiKit.flat(Color(1, 1, 1, 0.35 if s == "grabber" else 0.55), 2))
	return t


## Cran d'un curseur à valeurs fixes (HSlider.tick_count) : un trait clair de 2 × 6 px.
static func _tick() -> ImageTexture:
	var img := Image.create_empty(2, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0.5))
	return ImageTexture.create_from_image(img)


## Panneau sombre cerné, à angles vifs (listes, infobulles, modales).
static func panel(border := EDGE, width := 1, margin := 6) -> StyleBoxFlat:
	var s := UiKit.flat(BG, 0, border)
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	return s
