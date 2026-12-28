class_name SaleBadge
extends RefCounted
## « Vente recommandée » du Registre (conseil : MarketAdvice) : pastille dorée sur la pépite et sur l'étage qui rapportent le
## plus aux cours du moment, toujours présente dès que la Bourse est ouverte ; dans leurs fiches, ce qu'on y gagne.

const GOLD := Color(0.95, 0.72, 0.2)
const INK := Color(0.14, 0.08, 0.0)

static var _shown := {}  # conseil de la page affichée


## Conseil du moment, pour la page qui se construit.
static func advice() -> Dictionary:
	_shown = MarketAdvice.best()
	return _shown


## Étage recommandé de la page affichée, 0 si la Bourse est fermée (le 0 ne vend rien).
static func floor_num() -> int:
	return int(_shown.get("floor", 0))


## La page des pépites ou de la prison se refait quand le conseil change (nouveau cours, pénurie presque finie).
static func follow(t: Terminal) -> void:
	if t.path.size() < 2 or not t.path[1] in ["ores", "prison"] or not t.screen.visible:
		return
	var now := MarketAdvice.best()
	if now.get("floor") != _shown.get("floor") or now.get("ore") != _shown.get("ore"):
		t._queue(2)


## Pastille « VENTE RECOMMANDÉE » : texte sombre sur doré, coins droits. px : plus petit dans une case des pépites.
static func tag(t: Terminal, parent: Control, px := 9) -> void:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = GOLD
	s.content_margin_left = 4
	s.content_margin_right = 4
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	UiKit.label(p, t.tr("BEST_SALE"), px, INK).mouse_filter = Control.MOUSE_FILTER_IGNORE


## Bloc de la tour (TerminalPrison) : trop petit pour le texte, un billet sur un carré doré, dans son coin gauche.
static func corner(b: Control, h: float) -> void:
	var c := ColorRect.new()
	c.color = GOLD
	c.size = Vector2(h, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(c)
	var icon := Icon.new("bill", INK)
	icon.size = Vector2(h - 2, h - 2)
	icon.position = Vector2.ONE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(icon)


## Fiche de l'étage recommandé : le gain sur l'étage le plus haut, et la pénurie qui l'explique.
static func on_floor(t: Terminal, col: Control, best: Dictionary) -> void:
	if best.gain <= 0.0:
		UiKit.flow(col, t.tr("BEST_SALE_HERE"), 9, GOLD)
	else:
		UiKit.flow(col, t.tr("BEST_SALE_GAIN") % [roundi(best.gain * 100.0), MarketAdvice.home()], 9, GOLD)
	if best.ore == Shortage.ore():
		UiKit.flow(col, t.tr("BEST_SALE_SHORTAGE") % [best.ore, ceili(Shortage.left() / 60.0)], 9, GOLD)


## Fiche de la pépite recommandée : son prix du moment, et où en casser.
static func on_ore(t: Terminal, col: Control, best: Dictionary) -> void:
	var price := Market.price(best.ore, float(Economy.mat(best.ore).value))
	UiKit.flow(col, t.tr("BEST_SALE_ORE") % [UiKit.money(price), best.floor], 9, GOLD)
