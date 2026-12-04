class_name SnackUse
extends Node
## Panini dans l'inventaire (un emplacement par panini : GameState.carried « panini_1 » à « panini_3 »), en main
## droite quand on l'équipe : l'action principale le mange (trois bouchées, la nutrition remonte de sa part, Needs),
## la touche de lancer (ToolThrow) le jette comme n'importe quel outil ; avalé par un collecteur ou le stockage, il
## est perdu pour de bon. On peut le manger partout, épreuves comprises. Le modèle (Snack) est porté par ToolDeploy.

const REST := Vector3(0.4, -0.3, -0.5)  # main droite de la vue
const MOUTH := Vector3(0.05, -0.12, -0.3)
const SIZE := 1.3
const EAT_TIME := 1.8  # de la main à la bouche, puis les trois bouchées (s)
const BITES := [0.7, 0.4, 0.12]  # taille après chaque bouchée

var p: Player
var model: Node3D
var eating := false  # bouchées en cours : on marche et on regarde librement, mais on ne le lance pas
var _t0 := 0  # début des bouchées (ms)


func build(player: Player) -> void:
	p = player
	model = Snack.model(p.world)
	model.name = "Panini"
	model.visible = false
	p.deploy.add_child(model)
	_reset()


func _reset() -> void:
	model.position = REST
	model.rotation = Vector3(0.1, 0.35, 0.12)
	model.scale = Vector3.ONE * SIZE


## Panini ramassé ou sorti du micro-ondes : dans le premier emplacement libre, et en main. Faux : inventaire plein.
func take() -> bool:
	var id := GameState.free_snack()
	if id == "":
		p.world.sfx.ui("error")
		p.hud.info.warn(p.tr("SNACK_FULL"))
		return false
	GameState.carry(id, true)
	p.slot = id
	p.tool = Player.Tool.NONE
	p.equip(Player.Tool.PANINI)
	return true


## Action principale, panini en main : le manger, sans s'arrêter (trois bouchées).
func eat() -> void:
	if eating or p.world.needs.busy() or not p.deploy.steady():
		return
	eating = true
	_t0 = Time.get_ticks_msec()
	var slot := p.slot
	var t := create_tween()
	t.tween_property(model, "position", MOUTH, 0.35).set_trans(Tween.TRANS_SINE)
	for s in BITES:
		t.tween_property(model, "scale", Vector3.ONE * SIZE * s, 0.38)
		t.tween_interval(0.06)
	t.tween_interval(maxf(EAT_TIME - 0.35 - BITES.size() * 0.44, 0.0))
	t.tween_callback(_eaten.bind(slot))


## Avancée des bouchées, de 0 à 1 (0 : pas en train de manger), envoyée aux autres (Pose.gesture).
func progress() -> float:
	return clampf((Time.get_ticks_msec() - _t0) / 1000.0 / EAT_TIME, 0.0, 1.0) if eating else 0.0


## Panini en main d'après l'avancée k des bouchées (vue d'un autre joueur, SpectateHand) : [position, taille].
static func pose_at(k: float) -> Array:
	var bite := clampf((k - 0.19) / 0.74, 0.0, 1.0) * BITES.size()  # après le trajet vers la bouche
	var i := mini(int(bite), BITES.size() - 1)
	var from: float = 1.0 if i == 0 else BITES[i - 1]
	var size := lerpf(from, BITES[i], clampf(bite - i, 0.0, 1.0)) if k > 0.0 else 1.0
	return [REST.lerp(MOUTH, clampf(k / 0.19, 0.0, 1.0)), SIZE * size]


## Dernière bouchée : le panini quitte l'inventaire ; s'il était encore en main, l'outil précédent revient.
func _eaten(slot: String) -> void:
	eating = false
	_reset()
	if not slot in GameState.carried:
		return
	GameState.carry(slot, false)
	if p.tool == Player.Tool.PANINI and p.slot == slot:
		p.slot = ""
		p.thrower._next()
	p.world.needs.relieve("food", float(Economy.data.needs.food.relief))
	p.world.needs.done.emit("food")
