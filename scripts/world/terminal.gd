class_name Terminal
extends StaticBody3D
## Terminal d'améliorations : écran cathodique bleu incliné vers l'arrière (ScreenUI), visé au réticule
## (clic ou E). Onglets (contenu : TerminalTabs) : gants, pioche, seau, aspirateur, inventaire (le sac à dos), machine
## à sous, Roombot, collecteur, extracteur (phase 2) ; les sept derniers se débloquent dans cet ordre en montant (balance.json,
## "unlocks"). On voit
## les onglets ouverts et le prochain, grisé. Sous les onglets : le bloc d'état, puis une ligne par achat
## (TerminalRow) ; en bas, la description de ce que vise le réticule (ligne ou onglet). L'écran suit l'argent et les
## pépites en temps réel : un achat devient cliquable dès qu'on peut se l'offrir. Marche/arrêt : TerminalPower.

const RES := Vector2i(400, 240)  # assez large pour le nom, la jauge, l'effet et un prix en pépites sur une ligne
const SCREEN := Vector2(1.125, 0.675)  # même densité de pixels qu'en hauteur
const TAB_W := 38  # les neuf onglets tiennent sur la largeur de l'écran, sans flèches
const TABS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot", "collector", "extractor"]
const ICONS := {"glove": "glove", "pickaxe": "pickaxe", "bucket": "bucket", "vacuum": "vacuum", "backpack": "bag", "slot": "slot",
	"roombot": "roombot", "collector": "collector", "extractor": "extractor"}
const TAB_NAMES := {"glove": "GLOVES", "pickaxe": "PICKAXE", "bucket": "BUCKET", "vacuum": "VACUUM", "backpack": "BACKPACK",
	"slot": "SLOT_MACHINE", "roombot": "ROOMBOT", "collector": "COLLECTOR", "extractor": "EXTRACTOR"}
## Onglets qui affichent des pépites (inventaire, stockage, coûts en pépites) : reconstruits quand elles changent.
const SHOWS_ITEMS := ["glove", "pickaxe", "bucket", "vacuum", "backpack", "slot", "roombot"]

const ICON := 16  # taille des icônes dans le texte (billet, pépites)
var world: MineFloor
var screen := ScreenUI.new()
var header := Label.new()
var money := Label.new()
var desc := Label.new()  # barre du bas : description de ce que vise le réticule
var row := HBoxContainer.new()
var content := VBoxContainer.new()
var tab := 0
var flash := ""  # achat qui vient d'être fait : sa ligne s'illumine à la reconstruction
var _state: VBoxContainer  # bloc d'état de l'onglet, créé à sa première ligne
var _described: Array[Control] = []  # lignes et onglets qui portent une description
var _checks: Array[Control] = []  # parts de prix (argent, chaque pépite) : en rouge tant qu'il en manque
var _pending := 0  # 1 : états des boutons à revoir ; 2 : tout l'onglet à reconstruire
var power: TerminalPower
var glow := OmniLight3D.new()


func setup(w: MineFloor) -> void:
	world = w
	var dark := w.material(Color(0.16, 0.16, 0.18))
	_mesh(self, Vector3(0.8, 0.95, 0.5), Vector3(0, 0.475, 0), dark)
	var head := Node3D.new()
	head.position.y = 0.95
	head.rotation.x = -0.26  # penché en arrière
	add_child(head)
	_mesh(head, Vector3(SCREEN.x + 0.15, 0.82, 0.45), Vector3(0, 0.41, 0), dark)
	# Collisions au plus près (socle, tête penchée) : le bouton dépasse de la tête et reste visable.
	_collide(Vector3(0.8, 0.95, 0.5), Transform3D(Basis(), Vector3(0, 0.475, 0)))
	_collide(Vector3(SCREEN.x + 0.15, 0.82, 0.45), head.transform * Transform3D(Basis(), Vector3(0, 0.41, 0)))
	screen.position = Vector3(0, 0.43, 0.226)
	head.add_child(screen)
	screen.setup(RES, SCREEN, ScreenUI.make_theme(10, Color(0.08, 0.2, 0.62), Color(0.6, 0.8, 1), Color(0.85, 0.92, 1)), true)
	power = TerminalPower.new(self, head)
	glow.light_color = Color(0.3, 0.5, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 2.5
	glow.position = Vector3(0, 0.45, 0.6)
	glow.distance_fade_enabled = true  # sans effet de loin : épargne les pixels du reste de la salle
	glow.distance_fade_begin = 12.0
	glow.distance_fade_length = 4.0
	head.add_child(glow)
	_build_ui()
	if not w.rival.is_empty():  # salle voisine : écran figé, allumé
		power.show()
		set_process(false)
		screen.bake()
		return
	power.show()
	Settings.changed.connect(_queue.bind(2))
	GameState.money_changed.connect(_queue.bind(1))
	GameState.items_changed.connect(func(): _queue(2 if TABS[tab] in SHOWS_ITEMS else 0))


func _collide(size: Vector3, at: Transform3D) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = at
	add_child(col)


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
		margin.add_theme_constant_override("margin_" + side, 8)
	screen.root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var top := HBoxContainer.new()  # en-tête : système à gauche, argent à droite, billet compris
	column.add_child(top)
	header.text = "GRUVALT-OS"
	top.add_child(header)
	UiKit.spacer(top)
	top.add_child(money)
	UiKit.rich(top, "{bill}", ICON)
	column.add_child(row)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL  # la description reste en bas
	column.add_child(content)
	var rule := ColorRect.new()
	rule.color = Color(0.6, 0.8, 1, 0.35)
	rule.custom_minimum_size.y = 1
	column.add_child(rule)
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.custom_minimum_size.y = 18  # vide, elle garde sa hauteur : le trait au-dessus ne bouge pas
	column.add_child(desc)
	_refresh()
	_describe_aimed()


func _process(_delta: float) -> void:
	var cam := world.player.cam
	screen.aim(cam.global_position, -cam.global_basis.z, Player.REACH)
	_describe_aimed()


## Barre du bas : description de la ligne ou de l'onglet visé (toute sa surface, pas une petite cible), sinon rien.
func _describe_aimed() -> void:
	var p := screen.cursor()
	var text := ""
	for c in _described:
		if c.get_global_rect().has_point(p):
			text = c.get_meta("desc")
			break
	if desc.text != text:
		desc.text = text


## c porte la description affichée en bas de l'écran quand le réticule le survole.
func describe(c: Control, text: String) -> void:
	c.set_meta("desc", text)
	_described.append(c)


func click() -> void:
	if screen.visible:
		screen.click()


func hovering() -> bool:
	return screen.visible and screen.hovering_clickable()


## Regroupe les mises à jour d'une frame (l'argent peut bouger plusieurs fois) : 1 = états des boutons, 2 = tout.
func _queue(level: int) -> void:
	if level <= _pending or not screen.visible:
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
	money.text = UiKit.money(GameState.money)
	for b in content.find_children("*", "Button", true, false):
		if b.has_meta("can"):
			b.disabled = not b.get_meta("can").call()
	for c in _checks:
		_tint(c)


## Onglets affichés : ceux qui sont ouverts, plus le prochain à se débloquer (grisé), s'il est de cette phase.
func _shown() -> Array[int]:
	var out: Array[int] = []
	for i in TABS.size():
		if Economy.unlock_at(TABS[i])[0] > GameState.phase:
			break
		out.append(i)
		if not GameState.available(TABS[i]):
			break
	return out


func _select(i: int) -> void:
	tab = i
	_queue(2)


func _refresh() -> void:
	money.text = UiKit.money(GameState.money)
	var shown := _shown()
	if not GameState.available(TABS[tab]) or not tab in shown:
		tab = 0
	_described.clear()
	_checks.clear()
	for c in row.get_children():
		c.free()
	for i in shown:
		var b := Button.new()
		b.custom_minimum_size = Vector2(TAB_W, 30)
		b.pressed.connect(_select.bind(i))
		var icon := Icon.new(ICONS[TABS[i]])
		b.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var open := GameState.available(TABS[i])
		b.disabled = not open
		b.modulate = Color(1, 1, 1, 1.0 if tab == i else 0.6) if open else Color(0.45, 0.45, 0.5)
		row.add_child(b)
		describe(b, tr(TAB_NAMES[TABS[i]]).to_upper() if open else tr("TAB_LOCKED") % Economy.unlock_at(TABS[i])[1])
	for c in content.get_children():
		c.free()
	_state = null
	TerminalTabs.build(self, TABS[tab])
	TerminalRow.align(self)
	flash = ""


## Ligne de texte (dans content, ou parent) ; « {bill} » et « {ore:m} » y deviennent des icônes (rich).
func line(text: String, parent: Control = null) -> void:
	parent = parent if parent else content
	if "{" in text:
		UiKit.rich(parent, text, ICON)
		return
	var l := Label.new()
	l.text = text
	parent.add_child(l)


## Ligne du bloc d'état, encadré sous le titre : ce qu'aucun achat de l'onglet ne change, à part des achats.
func state(text: String) -> void:
	if _state == null:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.01, 0.04, 0.22)
		s.border_color = Color(0.6, 0.8, 1, 0.5)
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		s.content_margin_left = 6
		s.content_margin_right = 6
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", s)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # aussi large que son texte
		content.add_child(panel)
		_state = VBoxContainer.new()
		_state.add_theme_constant_override("separation", 0)
		panel.add_child(_state)
	line(text, _state)


## Titre de l'onglet, en Rubik Pixels.
func title(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.TITLE_FONT)
	l.add_theme_font_size_override("font_size", 12)
	UiKit.backed(l, 12, Color.WHITE)  # fond blanc : lisible sur l'écran du terminal
	content.add_child(l)


## Bouton d'achat (dans content, ou parent) ; can : vrai s'il est abordable, réévalué dès que l'argent ou les
## pépites changent. parts : le prix, part par part ([texte, Callable vrai s'il y en a assez]), jointes par « + ».
func button(parts: Array, fn: Callable, can: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = " "  # le prix passe dans une rangée posée sur le bouton, qui garde sa hauteur d'une ligne
	b.pressed.connect(fn)
	b.set_meta("can", can)
	b.disabled = not can.call()
	(parent if parent else content).add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in parts.size():
		if k > 0:
			UiKit.rich(row, "+", ICON)
		var part := UiKit.rich(row, parts[k][0], ICON)
		part.set_meta("ok", parts[k][1])
		_checks.append(part)
		_tint(part)
	b.custom_minimum_size.x = row.get_combined_minimum_size().x + 8  # aussi large que son texte
	return b


## Part d'un prix : son texte en rouge s'il en manque (argent, ou pépites de ce minerai dans le stockage) ; l'icône
## garde sa couleur, celle du minerai.
static func _tint(part: Control) -> void:
	var c := Color.WHITE if part.get_meta("ok").call() else Color(1, 0.4, 0.35)
	for l in part.get_children():
		if l is Label:
			l.modulate = c
