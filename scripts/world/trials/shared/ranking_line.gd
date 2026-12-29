class_name RankingLine
extends RefCounted
## Lignes d'un classement d'épreuve commune, au grand écran (BoardRanking, en direct) comme au terminal (Registre ›
## Carrière, figé : TrialHistory) : place (médaille des trois premiers à la place du numéro, même colonne), carré à la
## teinte de son hologramme, pseudo (le nôtre en couleur), résultat écrit par TrialScore et gain (+, en vert) ou perte ;
## pas fini : trois carrés-pépites (dots fourni : ils s'allument tour à tour) ou « pas fini » ; parti : « déconnecté ».
## Perdu : toute la ligne en rouge. Une ligne d : {name, tint, done, gone, won, score (Vector2), stake} ; text : résultat
## déjà écrit (frénésie : FrenzyRanking).

const PALE := Color(0.4, 0.41, 0.43)
const WON := Color(0.45, 0.95, 0.5)
const LOST := Color(0.95, 0.45, 0.4)


static func build(col: Control, kind: String, d: Dictionary, place: int, px: int, me: bool, dots = null) -> void:
	var lost: bool = d.done and not d.won
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var wide := UiKit.size(px) * 1.6  # colonne des places : numéro ou médaille, calés à droite
	if place >= 1 and place <= 3:
		var cell := HBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_END
		cell.custom_minimum_size.x = wide
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cell)
		var side := roundi(UiKit.size(px) * 1.05)
		var medal := Control.new()
		medal.custom_minimum_size = Vector2.ONE * side
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(medal)
		var icon := UiKit.icon(medal, "medal_%d" % place, side)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var at := UiKit.label(row, "%d." % place if place > 0 else "", px, LOST if lost else UiKit.TEXT)
		at.custom_minimum_size.x = wide
		at.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tint: Color = d.tint
	var sq := square(row, tint.darkened(0.5) if d.gone else tint, UiKit.size(px) * 0.55)
	sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ink := LOST if lost else UiKit.ACCENT if me else PALE if d.gone else UiKit.TEXT
	var who := UiKit.label(row, str(d.name), px, ink)  # pseudo : texte simple, jamais un format
	who.custom_minimum_size.x = UiKit.size(px) * 8.0
	who.clip_text = true
	if d.done:
		var score := UiKit.label(row, d.text if d.has("text") else TrialScore.text(kind, d.won, d.score), px, LOST if lost else UiKit.TEXT)
		score.custom_minimum_size.x = UiKit.size(px) * 6.5  # les gains en colonne
		var stake: float = d.stake
		UiKit.label(row, ("+" if stake > 0.0 else "") + UiKit.money(stake), px, LOST if lost or stake < 0.0 else WON)
		var bill := UiKit.icon(row, "bill", roundi(UiKit.size(px) * 0.85))
		bill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif d.gone:
		UiKit.label(row, row.tr("RANK_GONE"), px, PALE)
	elif dots is Array:
		for k in 3:
			var dot := square(row, UiKit.DIM, UiKit.size(px) * 0.35)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dots.append(dot)
	else:
		UiKit.label(row, row.tr("RANK_UNFINISHED"), px, PALE)


## « Classement des débutants » au-dessus d'un tableau de niveau plus bas, puis son niveau en carrés (pleins, puis pâles
## jusqu'à 3), centré dans parent, un petit écart au-dessus.
static func subtitle(parent: Control, level: int, px: int, centered := true) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var t := UiKit.title(row, row.tr("RANK_BEGINNERS"), px, UiKit.DIM)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	levels(row, level, UiKit.size(px) * 0.32)


## Niveau en trois carrés : pleins jusqu'à level, pâles ensuite.
static func levels(parent: Control, level: int, side: float) -> HBoxContainer:
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lv)
	for k in 3:
		square(lv, UiKit.ACCENT if k < level else Color(UiKit.DIM, 0.35), side)
	return lv


static func square(row: Control, c: Color, side: float) -> ColorRect:
	var sq := ColorRect.new()
	sq.color = c
	sq.custom_minimum_size = Vector2.ONE * side
	sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sq)
	return sq
