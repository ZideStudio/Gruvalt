class_name TerminalTabs
extends RefCounted
## Contenu des onglets du terminal (Terminal) : le titre, le bloc d'état (ce qu'aucun achat de l'onglet ne change),
## puis une ligne par achat (TerminalRow) avec son effet chiffré, de la valeur actuelle à la suivante : la stat se lit
## là où on l'améliore, jamais deux fois. Les pioches se forgent, et tout s'achète ou se débloque, avec de l'argent et
## souvent des pépites prises dans le stockage personnel (pas dans l'inventaire). Gants et pioche sont fournis : leurs
## améliorations s'achètent d'emblée. Onglets des outils ici, des machines dans TerminalMachineTabs.

## Picto de chaque achat (Icon).
const PICTOS := {"grab": "glove", "grab_assist": "target", "forge": "pickaxe", "swing": "speed",
	"bucket": "bucket", "bucket_grab": "bucket", "bucket_reach": "range", "bucket_size": "crate", "bucket_pour": "speed", "vacuum": "vacuum", "suction": "suction", "range": "range", "send": "throw", "throw_range": "range", "backpack": "bag",
	"backpack_size": "bag", "slot": "slot",
	"slot_speed": "speed", "slot_bet": "bill", "slot_heat": "flame", "slot_cool": "power", "roombot": "roombot",
	"roombot_count": "roombot", "roombot_size": "crate", "roombot_speed": "speed", "roombot_brain": "gear",
	"ar_glasses": "glasses", "ar_alerts": "missions", "ar_missions": "star_full", "ar_market": "cube", "ar_needs": "food", "ar_boss": "target", "ar_bonus": "bonus_vein",
	"elevator_speed": "speed", "elevator_down": "down", "elevator_up": "up", "pick_auto": "pickaxe", "splash": "range", "pick_column": "down", "pick_layer": "right",
	"fuse": "bag"}
## Effet chiffré d'une amélioration : format de la valeur (ou cas à part, voir _fx) et unité (clé de langue, ou icône).
const FX := {"grab": ["%d", "UNIT_NUGGETS"], "grab_assist": ["cm", "UNIT_CM"], "swing": ["rate", "UNIT_HITS_S"],
	"suction": ["%.1f", "UNIT_M_S"], "range": ["%.1f", "UNIT_M"], "send": ["%.1f", "UNIT_PER_S"], "throw_range": ["%.1f", "UNIT_M"],
	"backpack_size": ["%d", "UNIT_NUGGETS"], "bucket_size": ["%d", "UNIT_NUGGETS"], "bucket_grab": ["%d", "UNIT_NUGGETS"],
	"bucket_reach": ["cm", "UNIT_CM"], "bucket_pour": ["%.1f", "UNIT_PER_S"],
	"slot_speed": ["×%.2f", ""], "slot_bet": ["bet", "{bill}"], "slot_heat": ["%d", "UNIT_SPINS"], "slot_cool": ["clock", ""],
	"elevator_speed": ["×%.2f", ""], "roombot_count": ["%d", "UNIT_ROBOTS"], "roombot_size": ["%d", "UNIT_NUGGETS"],
	"roombot_speed": ["%.1f", "UNIT_M_S"], "roombot_brain": ["brain", ""], "splash": ["splash", ""], "fuse": ["fuse", "UNIT_NUGGETS"],
	"pick_column": ["pct", ""], "pick_layer": ["pct", ""]}


static func build(t: Terminal, id: String) -> void:
	if not GameState.available(id):  # onglet fermé, cliquable : on sait où aller
		TerminalKit.state(t, t.tr("TAB_GO_FLOOR") % Economy.unlock_at(id)[1])
		return
	match id:
		"glove":
			TerminalKit.title(t, t.tr("GLOVES"))
			upgrade(t, "grab")
			upgrade(t, "grab_assist")
		"pickaxe":
			_pickaxe(t)
		"bucket":
			TerminalKit.title(t, t.tr("BUCKET").to_upper())
			if not GameState.bucket_unlocked():
				upgrade(t, "bucket", "%d %s" % [GameState.bucket_capacity(), t.tr("UNIT_NUGGETS")])
				hidden(t, ["bucket_grab", "bucket_reach", "bucket_size", "bucket_pour"])
				return
			TerminalKit.state(t, t.tr("BUCKET_COUNT") % [GameState.bucket_count(), GameState.bucket_capacity()])
			upgrade(t, "bucket_grab")
			upgrade(t, "bucket_reach")
			upgrade(t, "bucket_size")
			upgrade(t, "bucket_pour")
		"vacuum":
			TerminalKit.title(t, t.tr("VACUUM").to_upper())
			if not GameState.vacuum_unlocked():
				upgrade(t, "vacuum")
				hidden(t, ["suction", "range", "send", "throw_range", "fuse"])
				return
			TerminalKit.state(t, t.tr("VACUUM_TANK") % int(Economy.data.vacuum_bag))
			upgrade(t, "suction")
			upgrade(t, "range")
			upgrade(t, "send")
			upgrade(t, "throw_range")
			upgrade(t, "fuse")
		"backpack":
			_backpack(t)
		"ar_glasses":
			TerminalKit.title(t, t.tr("AR_GLASSES").to_upper())
			_ar(t, TerminalUpgrades.ROWS.ar_glasses)
		_:  # machines : machine à sous, Roombot, ascenseur
			TerminalMachineTabs.build(t, id)


static func _pickaxe(t: Terminal) -> void:
	TerminalKit.title(t, t.tr("PICKAXE_CURRENT") % t.tr(Economy.pickaxe(GameState.pickaxe).name).to_upper())
	var hits := PackedStringArray()
	for m in Economy.materials_until(GameState.max_floor):  # les minerais déjà croisés
		hits.append("{ore:%s} %d" % [m, Economy.hits_needed(m, GameState.pickaxe)])
	TerminalKit.state(t, t.tr("HITS") + " " + "  ".join(hits))
	_forge_row(t)
	upgrade(t, "swing")
	upgrade(t, "pick_auto")
	upgrade(t, "splash")
	upgrade(t, "pick_column")
	upgrade(t, "pick_layer")


## Forger la pioche suivante : l'effet se lit sur le dernier minerai croisé, le plus dur (coups par bloc).
static func _forge_row(t: Terminal) -> void:
	var tier := GameState.pickaxe
	var tiers: int = Economy.data.pickaxes.size() - 1
	var m: String = Economy.materials_until(GameState.max_floor).back()
	var fx := "{ore:%s} %d" % [m, Economy.hits_needed(m, tier)]
	var next := Economy.pickaxe(tier + 1)
	if GameState.forge_stage > 0:  # une forge à la fois : la pioche forgée doit d'abord sortir de la livraison
		TerminalRow.add(t, "forge", t.tr(Economy.pickaxe(tier).name).to_upper(), tier, tiers,
			fx + " " + t.tr("UNIT_HITS"), t.tr("DESC_FORGE"), [], Callable(), Callable(), true, "FORGE_DELIVERING")
		return
	if next.is_empty():
		TerminalRow.add(t, "forge", t.tr(Economy.pickaxe(tier).name).to_upper(), tier, tiers,
			fx + " " + t.tr("UNIT_HITS"), t.tr("FORGE_BEST"))
		return
	fx += " → %d %s" % [Economy.hits_needed(m, tier + 1), t.tr("UNIT_HITS")]
	var frags: Dictionary = next.cost_fragments
	TerminalRow.add(t, "forge", t.tr("FORGE") % t.tr(next.name).to_upper(), tier, tiers, fx, t.tr("DESC_FORGE"),
		cost(next.cost_money, frags), _forge.bind(t), affordable.bind(next.cost_money, frags))


## Le sac à dos, affiché « inventaire » : il s'ajoute à la réserve de l'aspirateur, qu'il faut avoir d'abord.
static func _backpack(t: Terminal) -> void:
	TerminalKit.title(t, t.tr("BACKPACK").to_upper())
	if not GameState.vacuum_unlocked():
		TerminalKit.state(t, t.tr("UNLOCK_VACUUM_FIRST"))
		for id in ["backpack", "backpack_size"]:  # aucune ligne : leurs plafonds passent pour vus, comme brouillées
			if TerminalUpgrades.row_news(id):
				GameState.journal.see("cap:" + id, GameState.cap(id))
		return
	if not GameState.backpack_unlocked():
		upgrade(t, "backpack", "+%d %s" % [int(GameState.value("backpack_size")), t.tr("UNIT_NUGGETS")])
		hidden(t, ["backpack_size"])
		return
	TerminalKit.state(t, t.tr("INVENTORY_COUNT") % [GameState.bag_count(), GameState.bag_capacity()])
	upgrade(t, "backpack_size")


## Onglet des lunettes RA (ArOverlay) : les lunettes, puis leurs modules, brouillés tant qu'elles ne sont pas achetées.
static func _ar(t: Terminal, ids: Array) -> void:
	for id in ids:
		if id == "ar_glasses" or GameState.level("ar_glasses") > 0:
			upgrade(t, id)
		elif not later(id):
			if TerminalUpgrades.row_news(id):  # brouillée : son plafond passe pour vu, comme hidden()
				GameState.journal.see("cap:" + id, GameState.cap(id))
			var lock := _lock(t, id) if not GameState.available(id) else t.tr("AR_GLASSES_FIRST")
			TerminalRow.hidden(t, id, t.tr(Economy.upgrade(id).name).to_upper(), Economy.upgrade_max(id, GameState.phase), lock)


## Effet d'une amélioration au niveau lvl : sa valeur, puis « → » la suivante tant qu'il en reste ; l'unité à la fin.
static func effect(t: Terminal, id: String, lvl: int) -> String:
	if not FX.has(id):
		return ""
	var out := _fx(t, id, Economy.upgrade_value(id, lvl))
	if lvl < GameState.cap(id):
		out += " → " + _fx(t, id, Economy.upgrade_value(id, lvl + 1))
	var unit: String = FX[id][1]
	return out if unit.is_empty() else out + " " + (unit if unit.begins_with("{") else t.tr(unit))


static func _fx(t: Terminal, id: String, v: float) -> String:
	var f: String = FX[id][0]
	match f:
		"cm":  # détection : rayon autour du réticule
			return t.tr("AIM_EXACT") if v <= 0.0 else str(roundi(v * 100))
		"rate":  # cadence : coups par seconde
			return "%.1f" % (v / Economy.data.swing_cooldown)
		"bet":  # mise maximale à l'étage le plus haut atteint
			return UiKit.money(SlotOdds.ceiling(v))
		"clock":
			return "%d:%02d" % [floori(v / 60.0), roundi(v) % 60]
		"splash":  # amplitude : chance de frapper les 4 voisins, puis les 4 diagonales (phase 3)
			var side := "%d %%" % roundi(minf(v, 1.0) * 100)
			return side if v <= 1.0 else side + " + %d %%" % roundi(minf(v - 1.0, 1.0) * 100)
		"pct":  # chance, au dixième près s'il le faut (0,2 %)
			var pct := v * 100.0
			if is_equal_approx(pct, roundf(pct)):
				return "%d %%" % roundi(pct)
			return ("%.1f %%" % pct).replace(".", t.tr("DECIMAL_SEP"))
		"brain":  # intelligence des Roombots : nom du niveau
			return t.tr("BRAIN_%d" % roundi(v))
		"fuse":  # fusion : pépites par place du sac
			return "%d → 1" % roundi(v)
		"%d":
			return str(roundi(v))
	return f % v


## Coût d'un achat, part par part (Terminal.button) : argent, puis pépites du stockage personnel (déjà là /
## demandées), chacune avec sa condition, pour ne rougir que ce qui manque.
static func cost(money: float, frags: Dictionary) -> Array:
	var parts := [[UiKit.money(money) + " {bill}", func() -> bool: return GameState.money >= money]]
	for m in frags:
		var n := int(frags[m])
		parts.append(["%d/%d {ore:%s}" % [GameState.stored(m), n, m], func() -> bool: return GameState.stored(m) >= n])
	return parts


static func affordable(money: float, frags: Dictionary) -> bool:
	if GameState.money < money:
		return false
	for m in frags:
		if GameState.stored(m) < int(frags[m]):
			return false
	return true


static func _pay(money: float, frags: Dictionary) -> void:
	for m in frags:
		for k in int(frags[m]):
			GameState.withdraw(m)
	GameState.money -= money


static func _bought(id: String, lvl: int, price: float, frags: Dictionary) -> void:
	GameState.journal.record("buy")
	Telemetry.note("buy", {"id": id, "lvl": lvl, "price": price, "frags": frags, "left": GameState.money})


static func _forge(t: Terminal) -> void:
	var next := Economy.pickaxe(GameState.pickaxe + 1)
	if next.is_empty() or GameState.forge_stage > 0 or not affordable(next.cost_money, next.cost_fragments):
		return
	GameState.pickaxe += 1
	GameState.upgrades["swing"] = 0  # chaque pioche a sa propre cadence, à faire monter de zéro
	GameState.forge_stage = 1  # l'ancienne pioche part au stockage à la sortie du terminal (Items.forge_return)
	_pay(next.cost_money, next.cost_fragments)
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	_bought("pickaxe", GameState.pickaxe, next.cost_money, next.cost_fragments)
	t.flash = "forge"
	t._queue(2)


## Ligne d'une amélioration (ou d'un déblocage : max 1) ; fx remplace l'effet calculé.
static func upgrade(t: Terminal, id: String, fx := "") -> void:
	if later(id):
		return
	if not GameState.available(id):  # débloquée plus loin dans la phase : brouillée
		hidden(t, [id])
		return
	var u := Economy.upgrade(id)
	var lvl := GameState.level(id)
	var top := Economy.upgrade_max(id, GameState.phase)  # le maximum de la phase : la jauge, crans rouges au-delà du plafond
	var reach := GameState.cap(id)
	var title := t.tr(u.name).to_upper()
	if fx.is_empty():
		fx = effect(t, id, lvl)
	var desc := t.tr("DESC_" + id.to_upper())
	var step := "DESC_%s_%d" % [id.to_upper(), mini(lvl + 1, top)]  # par niveau, s'il y en a : celui qu'on achète
	if t.tr(step) != step:
		desc = t.tr(step)
	if lvl >= GameState.cap(id):  # au maximum, ou retenue par l'étage atteint (caps : cadenas plutôt que « MAX »)
		TerminalRow.add(t, id, title, lvl, top, fx, desc, [], Callable(), Callable(), lvl < top, "", reach)
		if u.get("toggle", false) and lvl >= top:  # interrupteur : « ACTIVÉ » au lieu de « MAX », un clic le coupe
			TerminalRow.switch(t, id)
		return
	var price := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	TerminalRow.add(t, id, title, lvl, top, fx, desc, cost(price, frags), _buy.bind(t, id),
		affordable.bind(price, frags), false, "", reach)


## Lignes d'améliorations pas encore accessibles (déblocage plus loin, ou achat d'abord) : brouillées.
static func hidden(t: Terminal, ids: Array) -> void:
	for id in ids:
		if TerminalUpgrades.row_news(id):  # brouillée : son plafond passe pour vu, la pastille de l'onglet ne l'attend pas
			GameState.journal.see("cap:" + id, GameState.cap(id))
		if not later(id):
			TerminalRow.hidden(t, id, t.tr(Economy.upgrade(id).name).to_upper(), Economy.upgrade_max(id, GameState.phase), _lock(t, id))


## Amélioration d'une phase suivante (déblocage, ou aucun niveau dans celle-ci) : rien n'en paraît encore.
static func later(id: String) -> bool:
	return Economy.unlock_at(id)[0] > GameState.phase or Economy.upgrade_max(id, GameState.phase) == 0


## Pourquoi une ligne est brouillée : l'étage de son déblocage dans la phase ; en phase qui repart de zéro, à défaut
## celui de l'objet à acheter d'abord (seau, aspistolet…), jamais « accréditation insuffisante » : tout s'y rejoue.
static func _lock(t: Terminal, id: String) -> String:
	var at := Economy.unlock_at(id)
	if at[0] == GameState.phase and not GameState.available(id):
		return t.tr("TAB_LOCKED") % at[1]
	if not Economy.data.get("reset", false):
		return t.tr("TERM_SOON")
	var need := id
	for tab in TerminalUpgrades.ROWS:
		if id in TerminalUpgrades.ROWS[tab]:
			need = TerminalUpgrades.ROWS[tab][0]
	var nat := Economy.unlock_at(need)
	return t.tr("TAB_LOCKED") % (nat[1] if nat[0] == GameState.phase else int(Economy.data.floor_min))


static func _buy(t: Terminal, id: String) -> void:
	var lvl := GameState.level(id)
	var price := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	if not affordable(price, frags):
		return
	TerminalUpgrades.seen(t, id)  # le clic vaut lecture de sa pastille
	GameState.upgrades[id] = lvl + 1
	_pay(price, frags)  # après le niveau : l'écran se reconstruit avec le nouveau
	_bought(id, lvl + 1, price, frags)
	Missions.arrive()  # un outil acheté ouvre ses faits d'armes
	if id in ["bucket", "vacuum"]:
		GameState.items()  # le grand écran montre désormais l'inventaire
		if lvl == 0 and is_instance_valid(t.world.dispenser):
			t.world.dispenser.deliver(id)  # l'outil sort de la livraison
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	t.flash = id
	t._queue(2)
