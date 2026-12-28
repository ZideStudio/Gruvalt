class_name TerminalMachineTabs
extends RefCounted
## Onglets des machines du terminal (TerminalTabs) : machine à sous, Roombot (avec son switch marche/arrêt), ascenseur.


static func build(t: Terminal, id: String) -> void:
	match id:
		"roombot":
			TerminalKit.title(t, t.tr("ROOMBOT"))
			if GameState.level("roombot") == 0:
				TerminalTabs.upgrade(t, "roombot", "1 " + t.tr("UNIT_ROBOTS"))
				TerminalTabs.hidden(t, ["roombot_count", "roombot_size", "roombot_speed", "roombot_brain"])
				return
			TerminalTabs.upgrade(t, "roombot_count")
			TerminalTabs.upgrade(t, "roombot_size")
			TerminalTabs.upgrade(t, "roombot_speed")
			TerminalTabs.upgrade(t, "roombot_brain")
			_switch(t, "ROOMBOT_POWER", ["ON", "OFF"], func() -> int: return int(GameState.roombots_off),
				func(k: int) -> void: GameState.roombots_off = k == 1)
		"elevator":
			TerminalKit.title(t, t.tr("ELEVATOR").to_upper())
			TerminalTabs.upgrade(t, "elevator_speed")
			var far := t.tr("EXPRESS_FX") % int(Economy.data.elevator.express_after)
			TerminalTabs.upgrade(t, "elevator_down", far)
			TerminalTabs.upgrade(t, "elevator_up", far)
		_:
			_slot(t)


static func _slot(t: Terminal) -> void:
	TerminalKit.title(t, t.tr("SLOT_MACHINE"))
	if GameState.level("slot") == 0:
		TerminalKit.state(t, t.tr("OUT_OF_ORDER"))
		TerminalTabs.upgrade(t, "slot")
		TerminalTabs.hidden(t, ["slot_speed", "slot_bet", "slot_heat"])
		return
	TerminalKit.state(t, t.tr("SLOT_PERIOD") % roundi(Economy.data.slot.period / 60.0))
	TerminalTabs.upgrade(t, "slot_speed")
	TerminalTabs.upgrade(t, "slot_bet")
	TerminalTabs.upgrade(t, "slot_heat")


## Switch sous la ligne line : une case par libellé, toujours une enfoncée, celle de pick() ; choose(k) au changement.
static func _switch(t: Terminal, line: String, labels: Array, pick: Callable, choose: Callable) -> void:
	TerminalKit.line(t, t.tr(line))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	t.body.add_child(row)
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
