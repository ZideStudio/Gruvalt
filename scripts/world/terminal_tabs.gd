class_name TerminalTabs
extends RefCounted
## Contenu des onglets du terminal (Terminal) : une ligne par information, un bouton par achat. Les pioches se
## forgent avec de l'argent et des pépites prises dans le stockage personnel (pas dans l'inventaire).


static func build(t: Terminal, id: String) -> void:
	match id:
		"glove":
			t.title(t.tr("GLOVES"))
			t.line(t.tr("CARRY_IN_HAND") % int(GameState.value("grab")))
			var assist := GameState.value("grab_assist")
			t.line(t.tr("DETECTION_AIM") if assist <= 0.0 else t.tr("DETECTION_RADIUS") % roundi(assist * 100))
			t.upgrade("grab")
			t.upgrade("grab_assist")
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
		hits.append("%s %d" % [t.tr(Economy.mat(m).name).to_upper(), Economy.hits_needed(m, GameState.pickaxe)])
	t.line(t.tr("HITS") + " " + "  ".join(hits))
	t.line(t.tr("SWING_RATE") % (1.0 / t.world.player.swing_cooldown()))
	var next := Economy.pickaxe(GameState.pickaxe + 1)
	if next.is_empty():
		t.line(t.tr("FORGE_BEST"))
	else:
		t.button(t.tr("FORGE") % [t.tr(next.name).to_upper(), _cost_text(t, next)], _forge.bind(t), _can_forge.bind(next))
		t.line(t.tr("ORES_FROM_STORAGE"))
	t.upgrade("swing")
	if not GameState.available("vacuum"):
		t.line(t.tr("VACUUM_UNLOCKS_FROM") % int(Economy.data.unlocks.vacuum))


static func _vacuum(t: Terminal) -> void:
	t.title(t.tr("VACUUM").to_upper())
	if not GameState.vacuum_unlocked():
		t.upgrade("vacuum")
		return
	var rates := t.world.player.send_rates()
	t.line(t.tr("SUCTION_RANGE") % [GameState.value("suction"), GameState.value("range")])
	t.line(t.tr("THROW_RATE") % [rates.x, rates.y])
	t.line(t.tr("VACUUM_TANK") % int(Economy.data.vacuum_bag))
	t.upgrade("suction")
	t.upgrade("range")
	t.upgrade("send")


## Le sac à dos, affiché « inventaire » : il s'ajoute à la réserve de l'aspirateur, qu'il faut avoir d'abord.
static func _backpack(t: Terminal) -> void:
	t.title(t.tr("INVENTORY").to_upper())
	if not GameState.vacuum_unlocked():
		t.line(t.tr("UNLOCK_VACUUM_FIRST"))
		return
	if not GameState.backpack_unlocked():
		t.line(t.tr("INVENTORY_BONUS") % int(GameState.value("backpack_size")))
		t.upgrade("backpack")
		return
	t.line(t.tr("INVENTORY_COUNT") % [GameState.bag_count(), GameState.bag_capacity()])
	t.upgrade("backpack_size")


static func _collector(t: Terminal) -> void:
	t.title(t.tr("COLLECTOR"))
	var power := GameState.value("collector_power")
	var reach := t.tr("FRONT_OF_MOUTH") if power <= 0.0 else t.tr("WHOLE_ROOM") if power >= 1.0 \
		else t.tr("PERCENT_OF_ROOM") % roundi(power * 100)
	t.line(t.tr("MOUTH_SUCTION") % [GameState.value("collector_size"), reach])
	t.upgrade("collector_size")
	t.upgrade("collector_power")


static func _slot(t: Terminal) -> void:
	t.title(t.tr("SLOT_MACHINE"))
	if GameState.level("slot") == 0:
		t.line(t.tr("OUT_OF_ORDER"))
		t.upgrade("slot")
		return
	t.line(t.tr("SLOT_SUMMARY") % [int(GameState.value("slot_bet")), int(GameState.value("slot_heat")),
		roundi(Economy.data.slot.period / 60.0)])
	t.upgrade("slot_speed")
	t.upgrade("slot_bet")
	t.upgrade("slot_heat")


## Coût d'une pioche : argent + pépites du stockage personnel.
static func _cost_text(t: Terminal, p: Dictionary) -> String:
	var parts := PackedStringArray([UiKit.money(p.cost_money) + " $"])
	for m in p.cost_fragments:
		parts.append("%d/%d %s" % [GameState.stored(m), int(p.cost_fragments[m]), t.tr(Economy.mat(m).name).to_lower()])
	return " + ".join(parts)


static func _can_forge(p: Dictionary) -> bool:
	if GameState.money < p.cost_money:
		return false
	for m in p.cost_fragments:
		if GameState.stored(m) < int(p.cost_fragments[m]):
			return false
	return true


static func _forge(t: Terminal) -> void:
	var next := Economy.pickaxe(GameState.pickaxe + 1)
	if next.is_empty() or not _can_forge(next):
		return
	for m in next.cost_fragments:
		for k in int(next.cost_fragments[m]):
			GameState.withdraw(m)
	GameState.pickaxe += 1
	GameState.money -= next.cost_money
	GameState.save_game()
	t.world.player.refresh_pickaxe()
	t._queue(2)
