class_name MarketScreens
extends Node3D
## Écrans de la Bourse (Market), un sur chaque flanc du collecteur (enfant de Collector, à son échelle) : une ligne
## par minerai croisé (pépite, nom, prix rond d'une pépite, flèche de tendance : MarketChart), sans en-tête, courbe
## ni chiffre de variation. Jusqu'à ROWS minerais, les deux écrans montrent la même chose ; au-delà, la page 1 à
## gauche et la page 2 à droite (vus de la salle). Un minerai qui vaut plus que sa valeur de base tourne lentement ;
## en pénurie (Shortage), sa ligne est dorée, son temps restant sous son nom.
## Noirs tant que la Bourse est fermée ; figés dans une salle voisine.

const ROWS := 4  # lignes par page
const SIZE := Vector2(0.95, 0.62)  # écran (m, avant l'échelle du collecteur)
const RES := Vector2i(380, 248)  # 400 px/m
const FRAME := 0.035
const Y := 1.38  # milieu de l'écran : au-dessus de la gueule, sous le capot
const SPIN := 0.25  # leur rotation (rad/s)
const FONT := 26
const ROW := 56  # hauteur d'une ligne (px) : ROWS lignes remplissent l'écran
const NUGGET := 52  # pépite ou icône (px)
const CLOCK_FONT := 16

var w: MineFloor
var screens: Array[ScreenUI] = []  # gauche (flanc -x local), droite (+x)
var _open := false
var _count := 0  # minerais affichés
var _rev := -1  # cours affiché (Market.rev)
var _clocks: Array[Label] = []  # temps restant de la pénurie, un par écran qui la montre


static func attach(c: Collector) -> MarketScreens:
	var m := MarketScreens.new()
	m.name = "MarketScreens"
	m.w = c.world
	m.scale = Vector3.ONE * c._k
	c.add_child(m)
	for s in [-1, 1]:
		m._screen(s)
	m.refresh()
	if not m.w.rival.is_empty():
		m.set_process(false)
		for sc in m.screens:
			sc.bake()
	return m


## Écran du flanc s (-1 : gauche vu de la salle, +1 : droite), dans son cadre de pavés.
func _screen(s: int) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(s * (Collector.W / 2 + 0.045), Y, Collector.D / 2)
	holder.rotation = Vector3(0.0, s * PI / 2, 0.0)  # face au dehors, centré et droit : un écran, pas un meuble
	add_child(holder)
	var steel := w.material(Color(0.13, 0.13, 0.14))
	var back := MeshInstance3D.new()
	back.mesh = Shapes.box(Vector3(SIZE.x + FRAME * 2, SIZE.y + FRAME * 2, 0.04))
	back.material_override = steel
	back.position.z = -0.02
	holder.add_child(back)
	for k in [-1, 1]:  # rebords haut et bas, plus épais
		var lip := MeshInstance3D.new()
		lip.mesh = Shapes.box(Vector3(SIZE.x + FRAME * 2, FRAME, 0.03))
		lip.material_override = steel
		lip.position = Vector3(0, k * (SIZE.y / 2 + FRAME / 2), 0.015)
		holder.add_child(lip)
	var sc := ScreenUI.new()
	sc.position.z = 0.006
	holder.add_child(sc)
	sc.setup(RES, SIZE, ScreenUI.make_theme(18, Color.BLACK, Color.BLACK, UiKit.TEXT))
	screens.append(sc)


func _process(_delta: float) -> void:
	if Market.is_open() != _open or Market.ores().size() != _count or Market.rev != _rev:
		refresh()
	for l in _clocks:
		l.text = tr("SHORTAGE_LEFT") % Shortage.clock()


## Redessine les deux écrans (nouveau cours, Bourse ouverte, minerai croisé).
func refresh() -> void:
	_rev = Market.rev
	_open = Market.is_open() and w.rival.is_empty()  # salle voisine : écran noir
	var ores := Market.ores()
	_count = ores.size()
	var paged := ores.size() > ROWS
	_clocks.clear()
	for k in screens.size():
		var root := screens[k].root
		for c in root.get_children():
			c.free()
		var bg := ColorRect.new()
		bg.color = MarketChart.BG
		root.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if not _open:
			continue
		var page := k if paged else 0
		_page(root, ores.slice(page * ROWS, page * ROWS + ROWS))


func _page(root: Control, ores: Array) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	for m in ores:
		_row(box, m, Market.high(m))


## Ligne d'un minerai : pépite (qui tourne si elle vaut plus que d'habitude), nom, prix, flèche.
func _row(box: VBoxContainer, m: String, spin: bool) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW
	row.add_theme_constant_override("separation", 8)
	var short := m == Shortage.ore()
	if short:
		var gold := PanelContainer.new()
		gold.add_theme_stylebox_override("panel", MarketChart.gold())
		box.add_child(gold)
		gold.add_child(row)
	else:
		box.add_child(row)
	if spin:
		var v := NuggetView.make(w, m)
		v.spin = SPIN
		v.custom_minimum_size = Vector2(NUGGET, NUGGET)
		row.add_child(v)
	else:
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(NUGGET, NUGGET)
		row.add_child(holder)
		UiKit.icon(holder, "cube", 30, Economy.color(m))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	UiKit.label(names, tr(Economy.mat(m).name), FONT).clip_text = true
	if short:
		var l := UiKit.label(names, tr("SHORTAGE_LEFT") % Shortage.clock(), CLOCK_FONT, MarketChart.GOLD)
		l.clip_text = true
		_clocks.append(l)
	var price := UiKit.rich(row, UiKit.money(Market.price(m, float(Economy.mat(m).value))) + " {bill}", FONT)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(MarketChart.arrow(Market.change(m)))
