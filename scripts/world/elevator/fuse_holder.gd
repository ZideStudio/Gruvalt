class_name FuseHolder
extends StaticBody3D
## Porte-fusible du tableau électrique (FuseBox) : socle, nom au-dessus (LUMIÈRE, PORTES, MOTEUR), cartouche. E (ou
## l'action principale) retire le fusible dans un emplacement de l'inventaire et le met en main, pose celui qu'on
## tient, ou les échange (FuseBox.tap) ; celui du moteur ne se retire pas. Capot ouvert, cabine à l'arrêt seulement.
## Calque 1 : E le voit.

const SIZES := {"burnt": Vector2(0.024, 0.1), "good": Vector2(0.024, 0.1), "motor": Vector2(0.028, 0.11)}
const NAMES := {"light": "FUSE_LIGHT", "doors": "FUSE_DOORS", "motor": "FUSE_MOTOR"}
const GREY := Color(0.62, 0.63, 0.64)
const HOT := Color(0.95, 0.12, 0.05)  # bords du fusible grillé
const CHAR := Color(0.03, 0.03, 0.03)

var box: FuseBox
var id := ""
var _cart: Node3D
var _parts: Array[MeshInstance3D] = []
var _hovered := false


func build(b: FuseBox, holder: String) -> void:
	box = b
	id = holder
	collision_layer = 1
	collision_mask = 0
	var w := b.w
	_parts.append(FuseBox.part(self, Vector3(0.07, 0.17, 0.02), Vector3.ZERO, w.material(Color(0.86, 0.84, 0.78))))
	for y in [-1, 1]:  # pinces de laiton
		_parts.append(FuseBox.part(self, Vector3(0.04, 0.018, 0.02), Vector3(0, y * 0.055, 0.016), w.material(Color(0.75, 0.6, 0.3))))
	var label := _label(tr(NAMES[id]), 18, Color(0.95, 0.95, 0.9))
	label.position = Vector3(0, 0.105, 0.012)
	add_child(label)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.08, 0.2, 0.06)
	col.shape = shape
	col.position.z = 0.02
	add_child(col)
	set_process(b.live)


## Cartouche d'après la partie : fusible tenu, lâché ou non.
func refresh() -> void:
	if is_instance_valid(_cart):
		_cart.free()
	var f: String = GameState.fuses.get(id, "")
	if f.is_empty():
		return
	_cart = cartridge(box.w, f, f in GameState.broken)
	_cart.position.z = 0.03
	add_child(_cart)
	if _hovered:
		_overlay(true)


func _fuse() -> String:
	return GameState.fuses.get(id, "")


## Fusible en main (son genre : « burnt »…), ou "".
func _hand() -> String:
	var p := box.w.player
	return p.slot.trim_prefix("fuse_") if p.tool == Player.Tool.FUSE and GameState.is_fuse(p.slot) else ""


func _reachable() -> bool:
	var e := box.w.elevator
	return box.on() and not e.moving and not e.riding and box.cover.is_open() and not box.cover.dragging


func usable() -> bool:
	return _reachable() and id != "motor" and not (_fuse().is_empty() and _hand().is_empty())


func hint() -> String:
	if not _reachable():
		return ""
	if id == "motor":
		return tr("FUSE_STUCK")
	if not _hand().is_empty():
		return tr("SWAP_FUSE" if not _fuse().is_empty() else "PUT_FUSE")
	return tr("TAKE_FUSE") if not _fuse().is_empty() else tr("FUSE_EMPTY")


func interact() -> void:
	if usable():
		box.tap(id)


func _process(_delta: float) -> void:
	var hovered := usable() and box.w.player.target == self
	if hovered != _hovered:
		_hovered = hovered
		_overlay(hovered)


func _overlay(on: bool) -> void:
	for mi in _parts:
		mi.material_overlay = CelShading.hover() if on else null
	if is_instance_valid(_cart):
		for mi in _cart.get_children():
			if mi is MeshInstance3D:
				mi.material_overlay = CelShading.hover() if on else null


## Cartouche debout, toute simple : culots d'acier, corps gris. Le grillé (celui de la lumière) : rouge contre les
## culots, puis très noir, gris au milieu. Lâché pour de bon : corps noirci, fendu. Au calque layers (la cabine, ou la
## main).
static func cartridge(w: MineFloor, fuse: String, broken: bool, layers := MineFloor.CABIN) -> Node3D:
	var n := Node3D.new()
	var s: Vector2 = SIZES[fuse]
	var steel := w.surface("steel", Color(0.7, 0.72, 0.75))
	for y in [-1, 1]:
		FuseBox.part(n, Vector3(s.x + 0.006, 0.014, s.x + 0.006), Vector3(0, y * (s.y / 2 - 0.007), 0), steel)
	var body := s.y - 0.028
	FuseBox.part(n, Vector3(s.x, body, s.x), Vector3.ZERO, w.material(CHAR.lightened(0.12) if broken else GREY))
	if broken:  # fendu de part en part
		for k in 2:
			var c := FuseBox.part(n, Vector3(s.x * 0.8, 0.002, 0.002), Vector3(0, body * (0.15 - 0.3 * k), s.x / 2 + 0.002), w.material(Color(0.9, 0.9, 0.92)))
			c.rotation.z = 0.5 if k == 0 else -0.4
	elif fuse == "burnt":
		for y in [-1, 1]:
			FuseBox.part(n, Vector3(s.x + 0.002, body * 0.1, s.x + 0.002), Vector3(0, y * body * 0.45, 0), w.material(HOT, true))
			FuseBox.part(n, Vector3(s.x + 0.002, body * 0.17, s.x + 0.002), Vector3(0, y * body * 0.315, 0), w.material(CHAR))
	elif fuse == "motor":  # plomb : il ne se retire pas
		FuseBox.part(n, Vector3(0.012, 0.012, 0.006), Vector3(s.x * 0.6, s.y / 2 - 0.004, s.x / 2), w.material(Color(0.45, 0.46, 0.48)))
	for mi in n.get_children():
		(mi as VisualInstance3D).layers = layers
	return n


func _label(text: String, px: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.TEXT_FONT
	l.font_size = UiKit.size(px)
	l.pixel_size = 0.0007
	l.outline_size = UiKit.size(4)
	l.outline_modulate = Color(0, 0, 0)
	l.modulate = color
	l.layers = MineFloor.CABIN
	return l
