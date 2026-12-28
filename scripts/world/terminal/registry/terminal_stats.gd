class_name TerminalStats
extends RefCounted
## Registre › Statistiques (Terminal), en trois onglets. Épreuves : les totaux généraux (TerminalPrisonStats) ; Besoins :
## la gestion des besoins vitaux et les records des mini-jeux du lit (TerminalNeedsStats), brouillés tant que le
## sommeil n'est pas débloqué ; Multijoueur : ce qu'on a fait en groupe (TerminalGroupStats), brouillé tant qu'on n'a
## jamais joué à plusieurs. Interrupteur à droite des onglets : Général (toutes les sauvegardes réunies, SaveTotals ; par
## défaut) ou Sauvegarde (celle-ci). Sections en deux colonnes (columns), lignes sans puce (line).

## Onglet (Terminal.sub) -> son titre.
const TABS := {"": "STATS_TRIALS", "needs": "STATS_NEEDS", "group": "STATS_GROUP"}

static var whole := true  ## interrupteur : toutes les sauvegardes (Général), sinon celle-ci


static func build(t: Terminal) -> void:
	var tab: String = t.sub if TABS.has(t.sub) else ""
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for k: String in TABS:
		var b := Button.new()
		b.text = " %s " % t.tr(TABS[k]).to_upper()
		b.modulate = Color.WHITE if k == tab else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = k
			t._queue(2))
		top.add_child(b)
	var push := Control.new()
	push.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(push)
	scope(t, top, whole, func() -> void:
		whole = not whole
		t._queue(2))
	t.tail = t.tr(TABS[tab]).to_upper()
	var col := TerminalKit.scroller(t.content)
	var j := SaveTotals.journal() if whole else GameState.journal
	match tab:
		"needs":
			TerminalNeedsStats.build(t, col, j, SaveTotals.records() if whole else GameState.records)
		"group":
			TerminalGroupStats.build(t, col, j)
		_:
			TerminalPrisonStats.build(t, col, j)


## Deux colonnes de même largeur, ajoutées à col : [gauche, droite].
static func columns(col: Control) -> Array[VBoxContainer]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	var out: Array[VBoxContainer] = []
	for k in 2:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 1)
		row.add_child(c)
		out.append(c)
	return out


## Une ligne de chiffres, sans puce, renvoyée à la ligne dans sa colonne ; brouillée (Scramble) si open est faux.
static func line(t: Terminal, col: Control, text: String, open := true) -> void:
	if not open:
		Scramble.make(col, text, 12)
		return
	var l := TerminalKit.line(t, text, col)
	l.modulate = TerminalPrisonFacts.SOFT
	if l is Label:
		(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Sauvegarde [interrupteur] Général (ToggleSwitch, activé : all, Général) ; flip bascule (et refait la page). Aussi
## pour la carrière (TerminalCareer).
static func scope(t: Terminal, top: Control, all: bool, flip: Callable) -> void:
	_side(t, top, t.tr("STATS_SCOPE_SAVE").to_upper(), not all, flip)
	var b := ToggleSwitch.make(top, all, flip, 2)
	t.describe(b, t.tr("STATS_SCOPE_DESC"))
	_side(t, top, t.tr("STATS_SCOPE_ALL").to_upper(), all, flip)


## Intitulé cliquable d'un côté de l'interrupteur, clair s'il est celui choisi.
static func _side(t: Terminal, top: Control, text: String, lit: bool, fn: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.text = text
	b.modulate = Color.WHITE if lit else Color(1, 1, 1, 0.4)
	b.pressed.connect(fn)
	top.add_child(b)
	t.describe(b, t.tr("STATS_SCOPE_DESC"))
