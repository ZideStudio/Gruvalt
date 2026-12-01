class_name TerminalTabs
extends RefCounted
## Contenu des onglets du terminal (Terminal) : le titre, le bloc d'état (ce qu'aucun achat de l'onglet ne change),
## puis une ligne par achat (TerminalRow) avec son effet chiffré, de la valeur actuelle à la suivante : la stat se lit
## là où on l'améliore, jamais deux fois. Les pioches se forgent, et tout s'achète ou se débloque, avec de l'argent et
## souvent des pépites prises dans le stockage personnel (pas dans l'inventaire). Les gants et la pioche se débloquent
## d'abord : les gants seuls permettent déjà d'en prendre deux à la fois ; la pioche débloquée ouvre ses améliorations.

## Picto de chaque achat (Icon).
const PICTOS := {"grab": "glove", "grab_assist": "target", "pick": "pickaxe", "forge": "pickaxe", "swing": "speed",
	"bucket": "bucket", "bucket_size": "bucket", "vacuum": "vacuum", "suction": "suction", "range": "range", "send": "throw", "throw_range": "range", "backpack": "bag",
	"backpack_size": "bag", "collector_size": "collector", "collector_power": "suction", "slot": "slot",
	"slot_speed": "speed", "slot_bet": "bill", "slot_heat": "flame", "extractor": "extractor", "roombot": "roombot",
	"roombot_count": "roombot", "roombot_size": "crate", "roombot_speed": "speed", "roombot_brain": "gear"}
## Effet chiffré d'une amélioration : format de la valeur (ou cas à part, voir _fx) et unité (clé de langue, ou icône).
const FX := {"grab": ["%d", "UNIT_NUGGETS"], "grab_assist": ["cm", "UNIT_CM"], "swing": ["rate", "UNIT_HITS_S"],
	"suction": ["%.1f", "UNIT_M_S"], "range": ["%.1f", "UNIT_M"], "send": ["%d", "UNIT_PER_S"], "throw_range": ["%.1f", "UNIT_M"],
	"backpack_size": ["%d", "UNIT_NUGGETS"], "bucket_size": ["%d", "UNIT_NUGGETS"], "collector_size": ["×%.1f", ""], "collector_power": ["reach", ""],
	"slot_speed": ["×%.2f", ""], "slot_bet": ["money", "{bill}"], "slot_heat": ["%d", "UNIT_SPINS"],
	"extractor": ["refill", "UNIT_S"], "roombot_count": ["%d", "UNIT_ROBOTS"], "roombot_size": ["%d", "UNIT_NUGGETS"],
	"roombot_speed": ["%.1f", "UNIT_M_S"], "roombot_brain": ["%d", ""]}


static func build(t: Terminal, id: String) -> void:
	match id:
		"glove":
			TerminalKit.title(t, t.tr("GLOVES"))
			upgrade(t, "grab")
			if GameState.level("grab") > 0:  # sans gants : une pépite à la fois, rien d'autre
				upgrade(t, "grab_assist")
		"pickaxe":
			_pickaxe(t)
		"bucket":
			TerminalKit.title(t, t.tr("BUCKET").to_upper())
			if not GameState.bucket_unlocked():
				upgrade(t, "bucket", "%d %s" % [GameState.bucket_capacity(), t.tr("UNIT_NUGGETS")])
				return
			TerminalKit.state(t, t.tr("BUCKET_COUNT") % [GameState.bucket_count(), GameState.bucket_capacity()])
			upgrade(t, "bucket_size")
		"vacuum":
			TerminalKit.title(t, t.tr("VACUUM").to_upper())
			if not GameState.vacuum_unlocked():
				upgrade(t, "vacuum")
				return
			TerminalKit.state(t, t.tr("VACUUM_TANK") % int(Economy.data.vacuum_bag))
			upgrade(t, "suction")
			upgrade(t, "range")
			upgrade(t, "send")
			upgrade(t, "throw_range")
		"backpack":
			_backpack(t)
		"roombot":
			TerminalKit.title(t, t.tr("ROOMBOT"))
			if GameState.level("roombot") == 0:
				upgrade(t, "roombot", "1 " + t.tr("UNIT_ROBOTS"))
				return
			upgrade(t, "roombot_count")
			upgrade(t, "roombot_size")
			upgrade(t, "roombot_speed")
			upgrade(t, "roombot_brain")
			_switch(t, "ROOMBOT_POWER", ["ON", "OFF"], func() -> int: return int(GameState.roombots_off),
				func(k: int) -> void: GameState.roombots_off = k == 1)
		"collector":
			TerminalKit.title(t, t.tr("COLLECTOR"))
			upgrade(t, "collector_size")
			upgrade(t, "collector_power")
			if GameState.level("collector_power") > 0:  # qui a la puissance d'aspiration : vente ou stockage
				_switch(t, "PULL_TARGET", ["PULL_SALE", "STORAGE"], func() -> int: return int(GameState.pull_storage),
					func(k: int) -> void: GameState.pull_storage = k == 1)
		"extractor":
			TerminalKit.title(t, t.tr("EXTRACTOR").to_upper())
			TerminalKit.state(t, t.tr("EXTRACTOR_SLAB") % Economy.data.slab_delay)
			var next := Economy.next_cap("extractor", GameState.max_floor)
			if next != 0:
				TerminalKit.state(t, t.tr("EXTRACTOR_CAP") % next)
			upgrade(t, "extractor")
		_:
			_slot(t)


static func _pickaxe(t: Terminal) -> void:
	TerminalKit.title(t, t.tr("PICKAXE_CURRENT") % t.tr(Economy.pickaxe(GameState.pickaxe).name).to_upper())
	var hits := PackedStringArray()
	for m in Economy.materials_until(GameState.max_floor):  # les minerais déjà croisés
		hits.append("{ore:%s} %d" % [m, Economy.hits_needed(m, GameState.pickaxe)])
	TerminalKit.state(t, t.tr("HITS") + " " + "  ".join(hits))
	if GameState.level("pick") == 0:
		upgrade(t, "pick")
		return
	if not GameState.available("bucket"):
		TerminalKit.state(t, t.tr("BUCKET_UNLOCKS_FROM") % Economy.unlock_at("bucket")[1])
	_forge_row(t)
	upgrade(t, "swing")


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
		return
	if not GameState.backpack_unlocked():
		upgrade(t, "backpack", "+%d %s" % [int(GameState.value("backpack_size")), t.tr("UNIT_NUGGETS")])
		return
	TerminalKit.state(t, t.tr("INVENTORY_COUNT") % [GameState.bag_count(), GameState.bag_capacity()])
	upgrade(t, "backpack_size")


## Switch sous la ligne line : une case par libellé, toujours une enfoncée, celle de pick() ; choose(k) au changement.
static func _switch(t: Terminal, line: String, labels: Array, pick: Callable, choose: Callable) -> void:
	TerminalKit.line(t, t.tr(line))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	t.content.add_child(row)
	var group := ButtonGroup.new()
	for k in labels.size():
		var b := Button.new()
		b.text = t.tr(labels[k]).to_upper()
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = pick.call() == k
		b.pressed.connect(func() -> void:
			if pick.call() == k:
				return
			choose.call(k)
			GameState.save_game()
			t.world.sfx.ui("upgrade", -12.0)
			t._queue(2))
		row.add_child(b)


static func _slot(t: Terminal) -> void:
	TerminalKit.title(t, t.tr("SLOT_MACHINE"))
	if GameState.level("slot") == 0:
		TerminalKit.state(t, t.tr("OUT_OF_ORDER"))
		upgrade(t, "slot")
		return
	TerminalKit.state(t, t.tr("SLOT_PERIOD") % roundi(Economy.data.slot.period / 60.0))
	upgrade(t, "slot_speed")
	upgrade(t, "slot_bet")
	upgrade(t, "slot_heat")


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
		"refill":  # recharge des cases vidées : rien au niveau 0, sinon son délai
			return t.tr("REFILL_OFF") if v >= float(Economy.upgrade("extractor").base) else "%.1f" % v
		"reach":  # aspiration du collecteur : part de la salle
			return t.tr("REACH_MOUTH") if v <= 0.0 else t.tr("REACH_ROOM") if v >= 1.0 else "%d %%" % roundi(v * 100)
		"money":
			return UiKit.money(v)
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


static func _forge(t: Terminal) -> void:
	var next := Economy.pickaxe(GameState.pickaxe + 1)
	if next.is_empty() or GameState.forge_stage > 0 or not affordable(next.cost_money, next.cost_fragments):
		return
	GameState.pickaxe += 1
	GameState.forge_stage = 1  # l'ancienne pioche part au stockage à la sortie du terminal (Items.forge_return)
	_pay(next.cost_money, next.cost_fragments)
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	GameState.journal.record("buy")
	t.flash = "forge"
	t._queue(2)


## Ligne d'une amélioration (ou d'un déblocage : max 1, ou le niveau 0 d'une amélioration qui a un nom "unlock") ;
## fx remplace l'effet calculé.
static func upgrade(t: Terminal, id: String, fx := "") -> void:
	var u := Economy.upgrade(id)
	var lvl := GameState.level(id)
	var top := Economy.upgrade_max(id, GameState.phase)  # la jauge entière de la phase
	var unlocking := lvl == 0 and u.has("unlock")
	var title := t.tr(u.unlock if unlocking else u.name).to_upper()
	if fx.is_empty():
		fx = effect(t, id, lvl)
	var desc := t.tr("DESC_" + id.to_upper())
	if lvl >= GameState.cap(id):  # au maximum, ou retenue par l'étage atteint (caps : cadenas plutôt que « MAX »)
		TerminalRow.add(t, id, title, lvl, top, fx, desc, [], Callable(), Callable(), lvl < top)
		return
	var price := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	TerminalRow.add(t, id, title, lvl, 0 if unlocking else top, fx, desc, cost(price, frags), _buy.bind(t, id),
		affordable.bind(price, frags))


static func _buy(t: Terminal, id: String) -> void:
	var lvl := GameState.level(id)
	var price := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	if not affordable(price, frags):
		return
	GameState.upgrades[id] = lvl + 1
	_pay(price, frags)  # après le niveau : l'écran se reconstruit avec le nouveau
	GameState.journal.record("buy")
	Missions.arrive()  # un outil acheté ouvre ses faits d'armes
	if id in ["bucket", "vacuum"]:
		GameState.items_changed.emit()  # le grand écran montre désormais l'inventaire
		if lvl == 0 and is_instance_valid(t.world.dispenser):
			t.world.dispenser.deliver(id)  # l'outil sort de la livraison
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	t.flash = id
	t._queue(2)
