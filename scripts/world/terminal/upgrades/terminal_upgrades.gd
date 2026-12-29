class_name TerminalUpgrades
extends RefCounted
## Page Améliorations du terminal : la rangée d'onglets (gants, pioche, seau, aspirateur, inventaire, machine à sous,
## Roombot, ascenseur ; ceux de la phase en cours seulement, rien des suivantes ; des fermés, seul le prochain à
## s'ouvrir, en silhouette noire, cliquable : son contenu dit à quel étage aller), puis le contenu de l'onglet choisi
## (TerminalTabs, retenu dans la sauvegarde : GameState.upgrade_tab), dans une liste
## qui défile (position gardée quand la page se refait). Pastille sur un onglet tout juste ouvert, et tant qu'une de ses
## lignes a la sienne (plafond relevé : elle s'éteint à la sortie de son survol ou au clic, seen).

const TAB_W := 46  # neuf onglets tiennent sur la largeur de l'écran ; au-delà, la rangée défile à l'horizontale
const TABS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot", "ar_glasses", "elevator"]  # dans l'ordre des déblocages
const ICONS := {"glove": "glove", "pickaxe": "pickaxe", "bucket": "bucket", "vacuum": "vacuum", "backpack": "bag", "slot": "slot",
	"roombot": "roombot", "ar_glasses": "glasses", "elevator": "elevator"}
const TAB_NAMES := {"glove": "GLOVES", "pickaxe": "PICKAXE", "bucket": "BUCKET", "vacuum": "VACUUM", "backpack": "BACKPACK",
	"slot": "SLOT_MACHINE", "roombot": "ROOMBOT", "ar_glasses": "AR_GLASSES", "elevator": "ELEVATOR"}
## Améliorations de chaque onglet : leurs plafonds relevés allument sa pastille.
const ROWS := {"glove": ["grab", "grab_assist"],
	"pickaxe": ["swing", "pick_auto", "splash", "pick_column", "pick_layer"],
	"bucket": ["bucket", "bucket_grab", "bucket_reach", "bucket_size", "bucket_pour"],
	"vacuum": ["vacuum", "suction", "range", "send", "throw_range", "fuse"], "backpack": ["backpack", "backpack_size"],
	"slot": ["slot", "slot_bet", "slot_heat", "slot_cool", "slot_speed"],
	"roombot": ["roombot", "roombot_count", "roombot_size", "roombot_speed", "roombot_brain"],
	"ar_glasses": ["ar_glasses", "ar_needs", "ar_market", "ar_alerts", "ar_missions", "ar_bonus", "ar_boss"],
	"elevator": ["elevator_speed", "elevator_down", "elevator_up"]}
## Onglets qui affichent des pépites (inventaire, stockage, coûts en pépites) : reconstruits quand elles changent.
const SHOWS_ITEMS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot", "ar_glasses"]


## Onglets dévoilés (Cosmétiques : les skins d'un outil restent brouillés avant) : ceux qui sont ouverts, plus le
## prochain à se débloquer, s'il est de cette phase. La rangée, elle, les montre tous (fermés en silhouette).
static func shown() -> Array:
	var out := []
	for id in TABS:
		if Economy.unlock_at(id)[0] > GameState.phase:
			break
		out.append(id)
		if not GameState.available(id):
			break
	return out


static func build(t: Terminal) -> void:
	var tabs := _tabs()
	t.tab = GameState.upgrade_tab  # retenu dans la sauvegarde : on reprend où on en était
	if not t.tab in tabs:
		t.tab = "glove"
	var here := GameState.available(t.tab)
	t.tail = t.tr(TAB_NAMES[t.tab]).to_upper() if here else "???"
	if here:  # vu en entrant ; ses lignes gardent leurs pastilles jusqu'au survol
		t.news.see("up:" + t.tab)
	t.set_meta("tab_dot", null)
	var buttons := {}
	var strip := ScrollContainer.new()  # la rangée défile à l'horizontale si les onglets ne tiennent plus
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	t.content.add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	strip.add_child(row)
	for id in tabs:
		var b := Button.new()
		b.custom_minimum_size = Vector2(TAB_W, 28)
		b.pressed.connect(func() -> void:
			t.tab = id
			GameState.upgrade_tab = id
			t.news.leave()
			t._queue(2))
		var icon := Icon.new(ICONS[id])
		b.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var open := GameState.available(id)
		b.modulate = Color(1, 1, 1, 1.0 if t.tab == id else 0.6) if open else Color(1, 1, 1, 1.0 if t.tab == id else 0.8)
		if not open:
			icon.modulate = Color(0, 0, 0, 0.9)  # silhouette : il reste à le débloquer
		row.add_child(b)
		t.cue.mark("tab:" + id, b)
		var at := Economy.unlock_at(id)
		t.describe(b, t.tr(TAB_NAMES[id]).to_upper() if open else t.tr("TAB_LOCKED") % at[1])
		buttons[id] = b
		if id == t.tab:  # une fois mise en page : l'onglet choisi visible
			var ref: WeakRef = weakref(strip)
			strip.get_tree().create_timer(0.0).timeout.connect(func() -> void:
				var sc: ScrollContainer = ref.get_ref()
				if sc:
					sc.ensure_control_visible(b))
	t.body = TerminalKit.scroller(t.content, 4)  # même écart que les lignes posées dans content
	TerminalKit.keep(t, t.body, "up:" + t.tab)
	TerminalTabs.build(t, t.tab)
	TerminalRow.align(t)
	var pend := TerminalNews.pending(["up:", "cap:"])  # après le contenu : ses lignes brouillées passent pour vues
	for id in buttons:
		if GameState.available(id) and _news(id, pend):
			var dot := NotifDot.on(buttons[id])
			if id == t.tab:
				t.set_meta("tab_dot", dot)


## Onglets de la rangée : ceux de la phase en cours (rien des suivantes) déjà ouverts, plus le ou les prochains à
## s'ouvrir (le plus proche étage de déblocage), en silhouette ; les autres fermés n'y sont pas encore.
static func _tabs() -> Array:
	var here := TABS.filter(func(id): return Economy.unlock_at(id)[0] <= GameState.phase)
	var shut := here.filter(func(id): return not GameState.available(id))
	if shut.is_empty():
		return here
	var next: int = shut.map(func(id): return Economy.unlock_at(id)[1]).min()
	return here.filter(func(id): return GameState.available(id) or Economy.unlock_at(id)[1] == next)


## Onglet tout juste ouvert, ou dont un plafond s'est relevé.
static func _news(id: String, pend: Array) -> bool:
	return "up:" + id in pend or ROWS[id].any(func(r): return "cap:" + r in pend)


## Ligne dont le plafond s'est relevé (cap:), pas encore vue : sa pastille reste jusqu'à la sortie du survol ou au clic.
static func row_news(id: String) -> bool:
	var cap := GameState.cap(id) if Economy.data.upgrades.has(id) else 0
	return cap > 0 and GameState.journal.news("cap:" + id, cap)


## Ligne vue (survol quitté, Terminal.on_leave ; clic : TerminalTabs._buy) : sa pastille s'éteint, celle de son
## onglet aussi s'il n'en reste plus.
static func seen(t: Terminal, id: String, dot: Object = null) -> void:  # Object : la pastille peut être déjà libérée
	GameState.journal.see("cap:" + id, GameState.cap(id))
	if is_instance_valid(dot):
		dot.queue_free()
	var tab_dot = t.get_meta("tab_dot") if t.has_meta("tab_dot") else null
	if is_instance_valid(tab_dot) and not _news(t.tab, TerminalNews.pending(["up:", "cap:"])):
		tab_dot.queue_free()
	t.refresh_alert()  # c'était peut-être la dernière nouveauté : le voyant de la coque et la flèche de retour suivent
	if TerminalNews.pending().is_empty():
		for d in t.bar.find_children("*", "", true, false):
			if d is NotifDot:
				d.queue_free()
