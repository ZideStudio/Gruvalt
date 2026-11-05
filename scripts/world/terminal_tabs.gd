class_name TerminalTabs
extends RefCounted
## Contenu des onglets du terminal (Terminal) : une ligne par information, un bouton par achat. Les pioches se
## forgent, et tout s'achète ou se débloque, avec de l'argent et souvent des pépites prises dans le stockage personnel
## (pas dans l'inventaire). Les gants et la pioche se débloquent d'abord : les gants seuls permettent déjà d'en
## prendre deux à la fois ; la pioche débloquée ouvre ses améliorations.


static func build(t: Terminal, id: String) -> void:
	match id:
		"glove":
			t.title(t.tr("GLOVES"))
			t.line(t.tr("CARRY_IN_HAND") % int(GameState.value("grab")))
			if GameState.level("grab") == 0:  # sans gants : une pépite à la fois
				upgrade(t, "grab")
				return
			var assist := GameState.value("grab_assist")
			t.line(t.tr("DETECTION_AIM") if assist <= 0.0 else t.tr("DETECTION_RADIUS") % roundi(assist * 100))
			upgrade(t, "grab")
			upgrade(t, "grab_assist")
		"pickaxe":
			_pickaxe(t)
		"vacuum":
			_vacuum(t)
		"backpack":
			_backpack(t)
		"collector":
			_collector(t)
		_:
			_slot(t)


static func _pickaxe(t: Terminal) -> void:
	t.title(t.tr("PICKAXE_CURRENT") % t.tr(Economy.pickaxe(GameState.pickaxe).name).to_upper())
	var hits := PackedStringArray()
	for m in Economy.materials_until(GameState.max_floor):  # les minerais déjà croisés
		hits.append("{ore:%s} %d" % [m, Economy.hits_needed(m, GameState.pickaxe)])
	t.line(t.tr("HITS") + " " + "  ".join(hits))
	t.line(t.tr("SWING_RATE") % (1.0 / t.world.player.swing_cooldown()))
	if GameState.level("pick") == 0:
		upgrade(t, "pick")
		return
	var next := Economy.pickaxe(GameState.pickaxe + 1)
	if next.is_empty():
		t.line(t.tr("FORGE_BEST"))
	else:
		var frags: Dictionary = next.cost_fragments
		t.button(t.tr("FORGE") % [t.tr(next.name).to_upper(), cost_text(next.cost_money, frags)], _forge.bind(t),
			affordable.bind(next.cost_money, frags))
		t.line(t.tr("ORES_FROM_STORAGE"))
	upgrade(t, "swing")
	if not GameState.available("vacuum"):
		t.line(t.tr("VACUUM_UNLOCKS_FROM") % int(Economy.data.unlocks.vacuum))


static func _vacuum(t: Terminal) -> void:
	t.title(t.tr("VACUUM").to_upper())
	if not GameState.vacuum_unlocked():
		upgrade(t, "vacuum")
		return
	var rates := t.world.player.send_rates()
	t.line(t.tr("SUCTION_RANGE") % [GameState.value("suction"), GameState.value("range")])
	t.line(t.tr("THROW_RATE") % [rates.x, rates.y])
	t.line(t.tr("VACUUM_TANK") % int(Economy.data.vacuum_bag))
	upgrade(t, "suction")
	upgrade(t, "range")
	upgrade(t, "send")


## Le sac à dos, affiché « inventaire » : il s'ajoute à la réserve de l'aspirateur, qu'il faut avoir d'abord.
static func _backpack(t: Terminal) -> void:
	t.title(t.tr("BACKPACK").to_upper())
	if not GameState.vacuum_unlocked():
		t.line(t.tr("UNLOCK_VACUUM_FIRST"))
		return
	if not GameState.backpack_unlocked():
		t.line(t.tr("INVENTORY_BONUS") % int(GameState.value("backpack_size")))
		upgrade(t, "backpack")
		return
	t.line(t.tr("INVENTORY_COUNT") % [GameState.bag_count(), GameState.bag_capacity()])
	upgrade(t, "backpack_size")


static func _collector(t: Terminal) -> void:
	t.title(t.tr("COLLECTOR"))
	var power := GameState.value("collector_power")
	var reach := t.tr("FRONT_OF_MOUTH") if power <= 0.0 else t.tr("WHOLE_ROOM") if power >= 1.0 \
		else t.tr("PERCENT_OF_ROOM") % roundi(power * 100)
	t.line(t.tr("MOUTH_SUCTION") % [GameState.value("collector_size"), reach])
	upgrade(t, "collector_size")
	upgrade(t, "collector_power")


static func _slot(t: Terminal) -> void:
	t.title(t.tr("SLOT_MACHINE"))
	if GameState.level("slot") == 0:
		t.line(t.tr("OUT_OF_ORDER"))
		upgrade(t, "slot")
		return
	t.line(t.tr("SLOT_SUMMARY") % [int(GameState.value("slot_bet")), int(GameState.value("slot_heat")),
		roundi(Economy.data.slot.period / 60.0)])
	upgrade(t, "slot_speed")
	upgrade(t, "slot_bet")
	upgrade(t, "slot_heat")


## Coût d'un achat : argent, puis pépites du stockage personnel (déjà là / demandées).
static func cost_text(money: float, frags: Dictionary) -> String:
	var parts := PackedStringArray([UiKit.money(money) + " {bill}"])
	for m in frags:
		parts.append("%d/%d {ore:%s}" % [GameState.stored(m), int(frags[m]), m])
	return " + ".join(parts)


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
	if next.is_empty() or not affordable(next.cost_money, next.cost_fragments):
		return
	GameState.pickaxe += 1
	_pay(next.cost_money, next.cost_fragments)
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	t.world.player.refresh_pickaxe()
	t._queue(2)


## Achat d'une amélioration (ou d'un déblocage : max 1, ou le niveau 0 d'une amélioration qui a un nom "unlock").
static func upgrade(t: Terminal, id: String) -> void:
	var u := Economy.upgrade(id)
	var lvl := GameState.level(id)
	var title := t.tr(u.name)
	if lvl >= int(u.max):
		t.line(t.tr("UPGRADE_MAX") % title.to_upper())
		return
	var cost := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	if lvl == 0 and u.has("unlock"):
		title = t.tr(u.unlock)
	elif int(u.max) > 1:
		var from := int(u.get("from", 0))  # niveau affiché au départ (la taille du collecteur part de 1)
		title = "%s %d/%d" % [title, lvl + from, int(u.max) + from]
	t.button(t.tr("UPGRADE_COST") % [title.to_upper(), cost_text(cost, frags)], _buy.bind(t, id), affordable.bind(cost, frags))


static func _buy(t: Terminal, id: String) -> void:
	var lvl := GameState.level(id)
	var cost := Economy.upgrade_cost(id, lvl)
	var frags := Economy.upgrade_fragments(id, lvl)
	if not affordable(cost, frags):
		return
	GameState.upgrades[id] = lvl + 1
	_pay(cost, frags)  # après le niveau : l'écran se reconstruit avec le nouveau
	GameState.save_game()
	t.world.sfx.ui("upgrade", -6.0)
	t._queue(2)
