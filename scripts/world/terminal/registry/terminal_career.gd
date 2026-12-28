class_name TerminalCareer
extends RefCounted
## Registre › Carrière (Terminal) : les dernières épreuves jouées (TrialHistory), la plus récente en haut ; une ligne
## chacune : seul ou en groupe (icônes "solo", "multi"), nom, niveau en carrés, médaille ou place en groupe (sinon
## RÉUSSI ou ÉCHEC), gain ou perte, il y a combien de temps. Un clic ouvre sa fiche (["registry", "career", date]) : le
## classement figé, un tableau par niveau (RankingLine, « Classement des débutants »), ou notre seul résultat.
## Interrupteur à droite : Sauvegarde (celle-ci, par défaut) ou Général (toutes les sauvegardes, SaveTotals).

const PX := 12  ## taille des lignes de la fiche (RankingLine)
const OUTCOME := 64.0  ## largeur de la colonne médaille, place ou RÉUSSI / ÉCHEC

static var whole := false  ## interrupteur : toutes les sauvegardes (Général) ; par défaut, celle-ci


static func build(t: Terminal) -> void:
	var h := (SaveTotals.journal() if whole else GameState.journal).history
	if t.path.size() > 2:
		_sheet(t, h.find(str(t.path[2]).to_int()))
		return
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(push)
	TerminalStats.scope(t, top, whole, func() -> void:
		whole = not whole
		t._queue(2))
	var col := TerminalKit.scroller(t.content, 2)
	if h.list.is_empty():
		TerminalStats.line(t, col, t.tr("CAREER_EMPTY"))
		return
	for e in h.list:
		_row(t, col, e)
	TerminalKit.keep(t, col, "career")


## Nom de l'épreuve d'une fiche (fil d'Ariane).
static func short(t: Terminal, id: String) -> String:
	var h := (SaveTotals.journal() if whole else GameState.journal).history
	var e := h.find(id.to_int())
	return t.tr(RoomTrial.TITLES.get(e.get("k", ""), "TRIAL_TITLE")).to_upper()


## Une épreuve de la liste : toute la ligne ouvre sa fiche.
static func _row(t: Terminal, col: Control, e: Dictionary) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 22
	b.add_theme_stylebox_override("hover", TerminalKit.box(TerminalKit.BUTTON, TerminalKit.EDGE))
	b.add_theme_stylebox_override("pressed", TerminalKit.box(TerminalKit.BUTTON.lightened(0.15), TerminalKit.EDGE))
	col.add_child(b)
	b.pressed.connect(t.go.bind(["registry", "career", str(int(e.d))]))
	t.describe(b, t.tr("CAREER_OPEN"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -4
	var rows: Array = e.r
	var icon := UiKit.icon(row, "solo" if rows.is_empty() else "multi", 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := _label(row, t.tr(RoomTrial.TITLES.get(e.k, "TRIAL_TITLE")), TerminalKit.TEXT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	RankingLine.levels(row, int(e.l), 5.0)
	_outcome(t, row, e)
	var stake := float(e.m)
	var ink := RankingLine.WON if stake > 0.0 else RankingLine.LOST
	var money := _label(row, ("+" if stake > 0.0 else "") + UiKit.money(stake), ink)
	money.custom_minimum_size.x = 56.0
	money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.icon(row, "bill", 12).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var when := _label(row, ago(t, int(e.d)), TerminalKit.DIM)
	when.custom_minimum_size.x = 76.0
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## En groupe : notre médaille ou notre place (aucune : seul dans son tableau) ; seul : RÉUSSI ou ÉCHEC.
static func _outcome(t: Terminal, row: Control, e: Dictionary) -> void:
	var cell := HBoxContainer.new()
	cell.custom_minimum_size.x = OUTCOME
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cell)
	var ink := RankingLine.WON if e.w else RankingLine.LOST
	var rows: Array = e.r
	if rows.is_empty():
		_label(cell, t.tr("TRIAL_WON" if e.w else "TRIAL_LOST"), ink)
		return
	var place := 0
	for x in rows:
		if x.me:
			place = int(x.p)
	if place >= 1 and place <= 3:
		UiKit.icon(cell, "medal_%d" % place, 15).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		_label(cell, "%d." % place if place > 0 else "-", ink)


## Fiche d'une épreuve : titre, niveau, seul ou en groupe, quand ; puis le classement figé, ou notre résultat.
static func _sheet(t: Terminal, e: Dictionary) -> void:
	var col := TerminalKit.scroller(t.content, 2)
	if e.is_empty():  # partie changée, ou interrupteur basculé : plus dans la liste
		TerminalStats.line(t, col, t.tr("CAREER_EMPTY"))
		return
	var rows: Array = e.r
	var name := t.tr(RoomTrial.TITLES.get(e.k, "TRIAL_TITLE"))
	TerminalKit.title(t, name if rows.is_empty() else "%s  ·  %s" % [t.tr("TRIAL_RANKING"), name], col, 14)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 8)
	col.add_child(info)
	RankingLine.levels(info, int(e.l), 6.0)
	var parts := [t.tr("CAREER_SOLO" if rows.is_empty() else "CAREER_GROUP"), ago(t, int(e.d))]
	if e.g:
		parts.append(t.tr("CAREER_BONUS"))
	_label(info, "  ·  ".join(parts), TerminalPrisonFacts.SOFT)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	col.add_child(gap)
	if rows.is_empty():
		RankingLine.build(col, e.k, {"name": t.tr("CAREER_YOU"), "tint": UiKit.ACCENT, "done": true, "gone": false,
			"won": e.w, "score": Vector2(e.s[0], e.s[1]), "stake": e.m}, 0, PX, true)
		return
	var level := -1
	for x in rows:
		if int(x.l) != level:
			if level >= 0:
				RankingLine.subtitle(col, int(x.l), PX, false)
			level = int(x.l)
		RankingLine.build(col, e.k, {"name": x.n, "tint": Color.html(x.c) if Color.html_is_valid(x.c) else Color.WHITE,
			"done": x.e == 0, "gone": x.e == 2, "won": x.w, "score": Vector2(x.s[0], x.s[1]), "stake": x.m}, int(x.p), PX, x.me)


## Il y a combien de temps : à l'instant, minutes, heures, puis jours.
static func ago(t: Terminal, d: int) -> String:
	var s := maxi(int(Time.get_unix_time_from_system()) - d, 0)
	if s < 60:
		return t.tr("CAREER_NOW")
	if s < 3600:
		return t.tr("CAREER_MIN") % floori(s / 60.0)
	if s < 86400:
		return t.tr("CAREER_HOURS") % floori(s / 3600.0)
	return t.tr("CAREER_DAYS") % floori(s / 86400.0)


static func _label(parent: Control, text: String, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.modulate = c
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l
