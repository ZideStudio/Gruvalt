class_name SlotKey
extends StaticBody3D
## Bouton − ou + de la machine à sous, sur la tablette, sous la vitre : baisse ou monte la mise d'un cran (balance.json,
## slot.stakes). Sans effet au bout de sa course ou pendant le tirage, l'aide dit pourquoi ; machine éteinte, elle ne dit
## rien et son signe s'éteint aussi (SlotShow). Origine : le dessus de la tablette.

const SIZE := Vector3(0.08, 0.034, 0.08)
const SIGN := Vector2(0.044, 0.012)  # longueur et épaisseur d'une barre du signe

var machine: SlotMachine
var way := 1  # 1 : monte la mise ; -1 : la baisse


func setup(m: SlotMachine, w: MineFloor, by: int) -> void:
	machine = m
	way = by
	set_meta("out", Vector3.UP)  # effet poussoir (PlayerUse.push)
	Kiosk.mesh(self, SIZE, Vector3(0, SIZE.y / 2, 0), w.surface("steel", Color(0.62, 0.63, 0.66)))
	Kiosk.mesh(self, Vector3(SIGN.x, 0.006, SIGN.y), Vector3(0, SIZE.y, 0), m.signs)
	if way > 0:
		Kiosk.mesh(self, Vector3(SIGN.y, 0.006, SIGN.x), Vector3(0, SIZE.y, 0), m.signs)
	Kiosk.box(self, Vector3(0.13, 0.07, 0.12), Vector3(0, 0.035, 0))  # plus large que le bouton : facile à viser


func interact() -> void:
	if not usable():
		return
	PlayerUse.push(self)
	machine.stake(way)
	machine.world.sfx.at("synth_slot_notch", global_position, -9.0, 0.04)


func usable() -> bool:
	return machine.ready_to_play() and not _at_end()


func hint() -> String:
	if machine.state == SlotMachine.State.SPIN:
		return tr("STAKE_WAIT")
	if not machine.ready_to_play():
		return ""
	if _at_end():
		return tr("STAKE_MAX" if way > 0 else "STAKE_MIN")
	return tr("STAKE_UP" if way > 0 else "STAKE_DOWN")


## Plus de cran dans ce sens.
func _at_end() -> bool:
	return GameState.slot_stake == (SlotOdds.data().stakes.size() - 1 if way > 0 else 0)
