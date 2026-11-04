class_name Terminal
extends StaticBody3D
## Terminal d'améliorations : écran cathodique bleu incliné vers l'arrière (ScreenUI), visé au réticule
## (clic ou E). Onglets (contenu : TerminalTabs) : gants, pioche, aspirateur, inventaire (le sac à dos), machine à
## sous, collecteur ; les quatre derniers se débloquent dans cet ordre en montant (balance.json, "unlocks"). On voit
## les onglets ouverts et le prochain, grisé ; des flèches font défiler la rangée quand elle déborde. L'écran suit
## l'argent et les pépites en temps réel : un achat devient cliquable dès qu'on peut se l'offrir.

const RES := Vector2i(320, 240)
const SCREEN := Vector2(0.9, 0.675)
const TABS := ["glove", "pickaxe", "vacuum", "backpack", "slot", "collector"]
const ICONS := {"glove": "glove", "pickaxe": "pickaxe", "vacuum": "vacuum", "backpack": "bag", "slot": "slot", "collector": "collector"}
const FIT := 5  # onglets qui tiennent sans flèches
const WINDOW := 4  # onglets visibles entre les flèches
## Onglets qui affichent des pépites (inventaire, stockage) : reconstruits quand elles changent.
const SHOWS_ITEMS := ["pickaxe", "vacuum", "backpack"]

const ICON := 16  # taille des icônes dans le texte (billet, pépites)
var world: MineFloor
var screen := ScreenUI.new()
var header := Label.new()
var row := HBoxContainer.new()
var content := VBoxContainer.new()
var tab := 0
var first := 0  # premier onglet visible quand la rangée défile
var _pending := 0  # 1 : états des boutons à revoir ; 2 : tout l'onglet à reconstruire


func setup(w: MineFloor) -> void:
	world = w
	var dark := w.material(Color(0.16, 0.16, 0.18))
	_mesh(self, Vector3(0.8, 0.95, 0.5), Vector3(0, 0.475, 0), dark)
	var head := Node3D.new()
	head.position.y = 0.95
	head.rotation.x = -0.26  # penché en arrière
	add_child(head)
	_mesh(head, Vector3(1.05, 0.82, 0.45), Vector3(0, 0.41, 0), dark)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.05, 1.8, 0.6)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)
	screen.position = Vector3(0, 0.43, 0.226)
	head.add_child(screen)
	screen.setup(RES, SCREEN, ScreenUI.make_theme(10, Color(0.08, 0.2, 0.62), Color(0.6, 0.8, 1), Color(0.85, 0.92, 1)), true)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.3, 0.5, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 2.5
	glow.position = Vector3(0, 0.45, 0.6)
	glow.distance_fade_enabled = true  # sans effet de loin : épargne les pixels du reste de la salle
	glow.distance_fade_begin = 12.0
	glow.distance_fade_length = 4.0
	head.add_child(glow)
	_build_ui()
	if not w.rival.is_empty():  # salle voisine : écran figé
		set_process(false)
		screen.bake()
		return
	Settings.changed.connect(_queue.bind(2))
	GameState.money_changed.connect(_queue.bind(1))
	GameState.items_changed.connect(func(): _queue(2 if TABS[tab] in SHOWS_ITEMS else 0))


func _mesh(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.rounded_box(size)
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.08, 0.36)
	screen.root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	screen.root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var top := HBoxContainer.new()  # en-tête : système et argent, billet compris
	column.add_child(top)
	top.add_child(header)
	_icon(top, "bill")
	column.add_child(row)
	column.add_child(content)
	_refresh()


func _process(_delta: float) -> void:
	var cam := world.player.cam
	screen.aim(cam.global_position, -cam.global_basis.z, Player.REACH)


func click() -> void:
	screen.click()


func hovering() -> bool:
	return screen.hovering_clickable()


## Regroupe les mises à jour d'une frame (l'argent peut bouger plusieurs fois) : 1 = états des boutons, 2 = tout.
func _queue(level: int) -> void:
	if level <= _pending:
		return
	if _pending == 0:
		_flush.call_deferred()
	_pending = level


func _flush() -> void:
	var level := _pending
	_pending = 0
	if level >= 2:
		_refresh()
		return
	header.text = _header()
	for b in content.get_children():
		if b.has_meta("can"):
			b.disabled = not b.get_meta("can").call()
			_dim(b)


func _header() -> String:
	return "GRUVALT-OS        %s" % UiKit.money(GameState.money)


## Onglets affichés : ceux qui sont ouverts, plus le prochain à se débloquer (grisé).
func _shown() -> Array[int]:
	var out: Array[int] = []
	for i in TABS.size():
		out.append(i)
		if not GameState.available(TABS[i]):
			break
	return out


func _select(i: int) -> void:
	tab = i
	_queue(2)


func _scroll(by: int) -> void:
	first += by
	_queue(2)


func _refresh() -> void:
	header.text = _header()
	var shown := _shown()
	if not GameState.available(TABS[tab]) or not tab in shown:
		tab = 0
	var window := shown.size() if shown.size() <= FIT else WINDOW
	first = clampi(first, 0, shown.size() - window)
	for c in row.get_children():
		c.free()
	if shown.size() > window:
		_arrow(row, "left", first > 0, -1)
	for k in range(first, first + window):
		var i := shown[k]
		var b := Button.new()
		b.custom_minimum_size = Vector2(56, 34)
		b.pressed.connect(_select.bind(i))
		var icon := Icon.new(ICONS[TABS[i]])
		b.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var open := GameState.available(TABS[i])
		b.disabled = not open
		b.modulate = Color(1, 1, 1, 1.0 if tab == i else 0.6) if open else Color(0.45, 0.45, 0.5)
		row.add_child(b)
	if shown.size() > window:
		_arrow(row, "right", first + window < shown.size(), 1)
	for c in content.get_children():
		c.free()
	TerminalTabs.build(self, TABS[tab])


func _arrow(parent: Control, kind: String, on: bool, by: int) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(26, 34)
	b.disabled = not on
	b.pressed.connect(_scroll.bind(by))
	var icon := Icon.new(kind, Color.WHITE if on else Color(1, 1, 1, 0.3))
	b.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(b)


## Ligne de texte ; « {bill} » et « {ore:m} » y deviennent des icônes (rich).
func line(text: String) -> void:
	if "{" in text:
		rich(content, text)
		return
	var l := Label.new()
	l.text = text
	content.add_child(l)


## Titre de l'onglet, en Rubik Pixels.
func title(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.TITLE_FONT)
	l.add_theme_font_size_override("font_size", 12)
	content.add_child(l)


## Bouton d'achat ; can : vrai s'il est abordable, réévalué dès que l'argent ou les pépites changent.
func button(text: String, fn: Callable, can: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(fn)
	b.set_meta("can", can)
	b.disabled = not can.call()
	content.add_child(b)
	if "{" in text:  # icônes : le texte passe dans une rangée posée sur le bouton, qui garde sa hauteur d'une ligne
		b.text = " "
		var row := rich(b, text)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.custom_minimum_size.x = row.get_combined_minimum_size().x + 8  # aussi large que son texte, comme avant
		_dim(b)
	return b


## Texte et icônes en une rangée : « {bill} » devient le billet, « {ore:m} » une pépite du matériau m (cube à sa
## couleur). Rien n'y capte la souris : le bouton qui la porte reste cliquable.
func rich(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var rest := text
	while true:
		var i := rest.find("{")
		var j := rest.find("}", maxi(i, 0))
		if i < 0 or j < 0:
			break
		_text(row, rest.left(i))
		var token := rest.substr(i + 1, j - i - 1)
		if token == "bill":
			_icon(row, "bill")
		elif token.begins_with("ore:"):
			_icon(row, "cube", Economy.color(token.substr(4)))
		rest = rest.substr(j + 1)
	_text(row, rest)
	return row


func _text(row: HBoxContainer, text: String) -> void:
	if not text.is_empty():
		var l := Label.new()
		l.text = text
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)


func _icon(row: HBoxContainer, kind: String, c := Color.WHITE) -> void:
	var i := UiKit.icon(row, kind, ICON, c)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Rangée d'icônes d'un bouton : grisée avec lui (le thème ne grise que le texte des boutons).
static func _dim(b: Button) -> void:
	if b.get_child_count() > 0:
		b.get_child(0).modulate = Color(0.45, 0.45, 0.45) if b.disabled else Color.WHITE


func upgrade(id: String) -> void:
	var u := Economy.upgrade(id)
	var lvl := GameState.level(id)
	var title := tr(u.name)
	if lvl >= int(u.max):
		line(tr("UPGRADE_MAX") % title.to_upper())
		return
	var cost := Economy.upgrade_cost(id, lvl)
	if int(u.max) > 1:
		var from := int(u.get("from", 0))  # niveau affiché au départ (la taille du collecteur part de 1)
		title = "%s %d/%d" % [title, lvl + from, int(u.max) + from]
	button(tr("UPGRADE_COST") % [title.to_upper(), UiKit.money(cost)], _buy.bind(id), func(): return GameState.money >= cost)


func _buy(id: String) -> void:
	var cost := Economy.upgrade_cost(id, GameState.level(id))
	if GameState.money < cost:
		return
	GameState.upgrades[id] = GameState.level(id) + 1
	GameState.money -= cost  # après le niveau : l'écran se reconstruit avec le nouveau
	GameState.save_game()
	_queue(2)
