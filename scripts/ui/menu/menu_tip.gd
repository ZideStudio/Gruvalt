class_name MenuTip
extends RefCounted
## Infobulle du menu (PauseMenu), au-dessus du contrôle survolé (dessous s'il manque de place), centrée sur lui et
## bornée à l'écran : panneau sombre, texte court. Pas l'infobulle de Godot : c'est une fenêtre, dessinée par-dessus la
## pioche du curseur.

const DELAY := 0.15  ## s de survol avant qu'elle n'apparaisse
const FONT := 10
const GAP := 3.0
const EDGE := 4.0  ## marge au bord de l'écran


## text est lu au survol : une infobulle qui change (sourdine, masquage) suit l'état du moment.
static func attach(m: PauseMenu, c: Control, text: Callable) -> void:
	c.mouse_entered.connect(func() -> void:
		var t := c.create_tween()
		t.tween_interval(DELAY)
		t.tween_callback(_show.bind(m, c, text.call()))
		c.set_meta("tip_wait", t))
	c.mouse_exited.connect(_hide.bind(c))
	c.tree_exiting.connect(_hide.bind(c))


static func _show(m: PauseMenu, c: Control, text: String) -> void:
	_hide(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuTheme.panel(MenuTheme.EDGE, 1, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiKit.label(p, text, FONT, UiKit.TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.top().add_child(p)
	p.size = p.get_combined_minimum_size()
	var area := m.top().size
	var r := c.get_global_rect()
	var y := r.position.y - p.size.y - GAP
	if y < EDGE:
		y = r.end.y + GAP
	p.position = Vector2(clampf(r.get_center().x - p.size.x / 2, EDGE, area.x - p.size.x - EDGE), y)
	p.modulate.a = 0.0
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.08)
	c.set_meta("tip", p)


static func _hide(c: Control) -> void:
	if c.has_meta("tip_wait"):
		var t: Tween = c.get_meta("tip_wait")
		if t and t.is_valid():
			t.kill()
		c.remove_meta("tip_wait")
	if c.has_meta("tip"):
		var p = c.get_meta("tip")
		if is_instance_valid(p):
			p.queue_free()
		c.remove_meta("tip")
