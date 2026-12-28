class_name GameCursor
extends CanvasLayer
## Le curseur est toujours celui du jeu, jamais celui de l'OS : une souris libre est cachée (MOUSE_MODE_HIDDEN, un
## mode VISIBLE ou CONFINED posé n'importe où est changé ici dès l'image suivante) et dessinée en pioche (MenuCursor).
## Menu, terminal et lit ont la leur ; ailleurs (chat, inventaire des outils, console…), celle-ci prend le relais tant
## qu'aucune autre n'est affichée (MenuCursor.shown).

const LAYER := 100  # par-dessus tout le reste

var _pointer := MenuCursor.new()


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pointer.world = get_parent() as MineFloor
	_pointer.fallback = true
	add_child(_pointer)


func _process(_dt: float) -> void:
	match Input.mouse_mode:
		Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		Input.MOUSE_MODE_CONFINED:
			Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	var free := Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	var want := free and MenuCursor.shown == 0
	if want != _pointer.visible:
		_pointer.show_cursor(want)
