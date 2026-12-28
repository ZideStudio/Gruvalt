class_name Arrival
extends Node3D
## Étage découvert (enfant de l'étage, comme BossTrial) : comme au tutoriel, salle éteinte sauf le panneau EXIT, sans
## bloc, grand écran, collecteurs et terminal coupés, jusqu'à ce que le joueur sorte de la cabine ; puis les lumières se
## relancent par à-coups (RoomLights.ignite) et les blocs tombent. Un boss s'annonce de même (BossTrial), en rouge :
## seule la couleur des lumières dit ce qui attend le joueur.

const DROP := 1.2  # de l'allumage au premier largage (s)

var w: MineFloor
var floor_num := 0
var lights: RoomLights
var lit := false  # lumières revenues (Comeback attend ce moment)


## Étage f encore à découvrir : pas encore atteint, ou atteint sans que la porte se soit refermée derrière le joueur
## (GameState.objective_seen). Ni les boss (BossTrial), ni l'étage d'une nouvelle partie (Tutorial) ne passent par ici.
static func pending(f: int) -> bool:
	if Economy.is_boss(f) or Economy.is_surface(f):
		return false
	if GameState.phase == 1 and f == int(Economy.data.floor_min) and GameState.tutorial < Tutorial.STEPS.size():
		return false
	return f > GameState.max_floor or (f == GameState.max_floor and not GameState.objective_seen)


## Le joueur est sorti de la cabine, sur l'étage f.
static func player_out(world: MineFloor, f: int) -> bool:
	var e := world.elevator
	return GameState.floor_num == f and not e.riding and not e._player_near() \
		and absf(world.player.global_position.y - world.level.global_position.y) < 3.0


func _init(world: MineFloor) -> void:
	w = world
	floor_num = world.level_floor


func _ready() -> void:
	lights = RoomLights.new(w)
	lights.power(false)
	_powered(false)


func _process(_delta: float) -> void:
	if player_out(w, floor_num):
		set_process(false)
		lights.ignite(self, _lit)


func _lit() -> void:
	lit = true
	_powered(true)
	get_tree().create_timer(DROP, false).timeout.connect(_drop)


func _drop() -> void:
	w.blocks.drop(w.blocks.field.empty_cells())
	queue_free()


## Grand écran, collecteurs et terminal (son bouton rouge, comme sur un boss) : coupés dans le noir.
func _powered(on: bool) -> void:
	w.board.screen.visible = on
	w.collector.set_powered(on)
	if is_instance_valid(w.storage):
		w.storage.set_powered(on)
	if w.terminal:
		w.terminal.power.on = on
		w.terminal.power.show()
