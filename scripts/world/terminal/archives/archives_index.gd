class_name ArchivesIndex
extends RefCounted
## Archives du terminal (TerminalArchives) : leurs catégories, dans l'ordre où on les découvre, et les fiches de chacune.
## Une catégorie s'ouvre à sa première fiche vue. Fiches : « tuto: » étape du tutoriel passée ; « tip: » carte d'information,
## vue une fois par joueur (Settings « tips ») ; les autres au carnet de la partie : épreuve jouée (« trial: »), boss,
## frénésie d'épreuves, effet de bonus (« bonus: »). Une nouvelle carte d'information (InfoTips) se range dans TIPS.

const ORDER := ["start", "market", "tools", "trials", "boss", "story", "bonus", "needs"]
const ICONS := {"start": "guide", "market": "bill", "tools": "pickaxe", "trials": "target", "boss": "boss",
	"story": "elevator", "bonus": "bonus_star", "needs": "food"}
const TIPS := {
	"start": ["crouch", "missions", "group"], "market": ["copper", "shortage"], "tools": ["bucket_shake", "ar_glasses"],
	"boss": ["boss_won", "boss_lost"], "story": ["phase_2", "phase_2_news", "repair", "understood", "phase_3"],
	"bonus": ["bonus"], "needs": ["needs", "needs_food", "needs_toilet", "needs_sleep"],
}
## Phase où une catégorie arrive : fermée dans une édition qui s'arrête avant (Edition.last_phase).
const PHASE := {"story": 2, "bonus": 2, "needs": 2}
## Fiches ajoutées après coup à des faits que le carnet connaissait déjà : vues d'office dans une partie d'avant elles.
const ADDED := ["trial:cube", "trial:sort", "frenzy"]

static var _cards := {}  # catégorie -> ses fiches


## Fiches de la catégorie cat, dans l'ordre.
static func cards(cat: String) -> Array:
	if not _cards.has(cat):
		var out := []
		match cat:
			"start":
				out = Tutorial.STEPS.map(func(s): return "tuto:" + s)
			"trials":
				out = Economy.drawn_trials().map(func(k): return "trial:" + k) + [TrialFrenzy.FOUND]
			"boss":
				out = ["boss"]
		out += TIPS.get(cat, []).map(func(id): return "tip:" + id)
		if cat == "bonus":
			out += Bonuses.IDS.map(func(id): return "bonus:" + id)
		_cards[cat] = out
	return _cards[cat]


## Catégorie de la fiche id, "" si elle n'existe plus.
static func category(id: String) -> String:
	for cat in ORDER:
		if id in cards(cat):
			return cat
	return ""


static func seen(id: String) -> bool:
	if id.begins_with("tuto:"):
		return Tutorial.STEPS.find(id.substr(5)) < GameState.tutorial
	if id.begins_with("tip:"):
		return id.substr(4) in Settings.get_value("tips")
	return GameState.journal.has(id)


## L'édition en cours s'arrête avant cette catégorie.
static func later(cat: String) -> bool:
	return int(PHASE.get(cat, 1)) > Edition.last_phase()


## Catégorie ouverte : le tutoriel d'emblée, les autres à leur première fiche vue.
static func open(cat: String) -> bool:
	return not later(cat) and (cat == ORDER[0] or cards(cat).any(seen))


static func seen_count() -> int:
	var n := 0
	for cat in ORDER:
		if open(cat):
			n += cards(cat).filter(seen).size()
	return n


## Fiche qui ne se lit qu'ici, jamais montrée en jeu : elle porte une pastille tant qu'on ne l'a pas ouverte.
static func to_read(id: String) -> bool:
	return not id.begins_with("tuto:") and not id.begins_with("tip:")


## Clés de notification (TerminalNews) : catégories découvertes, fiches à lire.
static func news() -> Array:
	var out := []
	for cat in ORDER:
		if not open(cat):
			continue
		if cat != ORDER[0]:
			out.append("arch:" + cat)
		for id in cards(cat):
			if to_read(id) and seen(id):
				out.append("guide:" + id)
	return out


## Première ouverture de cette partie avec les Archives : ce qui y était déjà (partie d'avant elles, cartes que le joueur
## a vues dans une autre partie) passe pour vu, sans pastille ni bip.
static func adopt(j: Journal) -> void:
	if not j.see("arch"):
		return
	var known := news().filter(func(k): return k.begins_with("arch:") or k.trim_prefix("guide:") in ADDED)
	for k in known:
		j.see(k)
		j.see("heard:" + k)


## Nom d'une catégorie.
static func label(t: Node, cat: String) -> String:
	return t.tr("ARCH_" + cat.to_upper())


## Titre d'une fiche, sans en construire l'image.
static func title(t: Node, id: String) -> String:
	if id.begins_with("tuto:"):
		var step := id.substr(5)
		match step:
			"EARN":
				return t.tr("TUTO_EARN") % UiKit.money(TutorialSteps.cost())
			"STORE":
				return t.tr("TUTO_STORE") % TutorialSteps.frags_text()
		return t.tr("TUTO_" + step)
	if id.begins_with("tip:"):
		return t.tr("TIP_" + id.substr(4).to_upper())
	if id.begins_with("trial:"):
		return t.tr("TRIAL_NAME_" + id.substr(6).to_upper())
	if id.begins_with("bonus:"):
		return t.tr(Bonuses.title(id.substr(6)))
	return t.tr("GUIDE_FRENZY" if id == TrialFrenzy.FOUND else "GUIDE_BOSS")


## Le titre, sans ses icônes ({bill}, {ore:m}).
static func plain(t: Node, id: String) -> String:
	var re := RegEx.create_from_string("\\{[^}]*\\}")
	return re.sub(title(t, id), "", true).strip_edges()


## La fiche : titre, texte et image, comme une carte d'information (InfoPanel.card).
static func card(t: Terminal, id: String) -> Dictionary:
	var w := t.world
	if id.begins_with("tuto:"):
		return TutorialSteps.card(w, id.substr(5))
	if id.begins_with("tip:"):
		return InfoTips.card(w, id.substr(4))
	if id.begins_with("trial:"):
		var k := id.substr(6)
		var text := t.tr("GUIDE_TRIAL_" + k.to_upper())
		if k == "fill":  # la part à déposer vient de balance.json
			text = text % roundi(float(Economy.data.trials.fill.share) * 100.0)
		return InfoPanel.card(title(t, id), text, TrialArt.new(k))
	if id.begins_with("bonus:"):
		var k := id.substr(6)
		return InfoPanel.card(title(t, id), t.tr(Bonuses.title(k) + "_TEXT"), InfoArt.icon("bonus_" + k))
	if id == TrialFrenzy.FOUND:
		var text := t.tr("GUIDE_FRENZY_TEXT")
		if not Edition.locked("frenzy"):  # celles des salles n'existent pas dans toutes les éditions
			text += "\n\n" + t.tr("GUIDE_FRENZY_ROOM") % int(TrialFrenzy.cfg("count"))
		return InfoPanel.card(title(t, id), text, InfoArt.icon("siren"))
	return InfoPanel.card(title(t, id), t.tr("GUIDE_BOSS_TEXT"), InfoTips.board(w))
