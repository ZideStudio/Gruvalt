class_name CollectorTally
extends Node3D
## Petit écran de la façade du collecteur (enfant de Collector, à son échelle), au-dessus de la gueule, à droite des
## ouïes (CollectorModel) : la somme des ventes en cours (« +12,3K » et le billet). Sans vente pendant
## collector_tally s, il s'éteint et repart de zéro. Droit comme les écrans de la Bourse ; noir dans une salle voisine.

const SIZE := Vector2(0.44, 0.17)  # écran (m, avant l'échelle du collecteur)
const RES := Vector2i(176, 68)  # 400 px/m
const FRAME := 0.025
const AT := Vector3(0.42, 1.63, Collector.D + 0.02)  # milieu de l'écran, sur la façade
const FONT := 34
const BILL := 30  # icône du billet (px)
const GAIN := Color(0.55, 1.0, 0.6)

var w: MineFloor
var screen: ScreenUI
var _sum := 0.0
var _idle := 0.0  # s depuis la dernière vente
var _label: Label  # la somme, tant qu'il est allumé
var _dirty := false  # somme changée depuis le dernier dessin : un seul par image, même à 40 ventes par seconde


static func attach(c: Collector) -> CollectorTally:
	var t := CollectorTally.new()
	t.name = "CollectorTally"
	t.w = c.world
	t.scale = Vector3.ONE * c._k
	c.add_child(t)
	t._build()
	t._blank()
	t.set_process(false)
	if not t.w.rival.is_empty():
		t.screen.bake()
	return t


func _build() -> void:
	var holder := Node3D.new()
	holder.position = AT
	add_child(holder)
	var back := MeshInstance3D.new()
	back.mesh = Shapes.box(Vector3(SIZE.x + FRAME * 2, SIZE.y + FRAME * 2, 0.03))
	back.material_override = w.material(Color(0.13, 0.13, 0.14))
	back.position.z = 0.015
	holder.add_child(back)
	screen = ScreenUI.new()
	screen.position.z = 0.032
	holder.add_child(screen)
	screen.setup(RES, SIZE, ScreenUI.make_theme(18, Color.BLACK, Color.BLACK, UiKit.TEXT))


## Une vente : la somme monte, l'écran s'allume (dessiné à l'image suivante).
func add(paid: float) -> void:
	if not w.rival.is_empty():
		return
	_sum += paid
	_idle = 0.0
	_dirty = true
	set_process(true)


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_show()
	_idle += delta
	if _idle >= float(Economy.data.collector_tally):
		_sum = 0.0
		_blank()
		set_process(false)


func _clear() -> Control:
	var root := screen.root
	for c in root.get_children():
		c.free()
	_label = null
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.03)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return root


func _blank() -> void:
	_clear()


## Allumé : la somme roule (Roll) depuis la dernière affichée, ou depuis zéro.
func _show() -> void:
	if _label == null:
		var center := CenterContainer.new()
		_clear().add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		center.add_child(row)
		_label = UiKit.label(row, "", FONT, GAIN)
		var bill := UiKit.icon(row, "bill", BILL)
		bill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Roll.to(_label, 0.0, _plus)
	Roll.to(_label, _sum, _plus)


static func _plus(v: float) -> String:
	return "+" + UiKit.money(v)
