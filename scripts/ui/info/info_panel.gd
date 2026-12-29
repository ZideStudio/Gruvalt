class_name InfoPanel
extends Control
## Panneau « information » du HUD, en haut à droite : fond noir translucide aux coins à peine arrondis, une image
## (facultative), un titre et une description ({bill}, {ore:m} : icônes, lignes vides : respirations). Une carte à la
## fois (card), les suivantes attendent leur tour (push). Une carte minutée (time) a sa ligne du bas pleine, en vert,
## qui se vide ; vide, la carte s'efface. Les autres se ferment à leur complétion (complete : objectif du tutoriel) ;
## linger : le temps qu'elles restent ensuite, passables, la ligne verte se vidant de même. Complétée ou passée (Échap,
## si elle le permet), la ligne est pleine d'un coup et la carte s'efface aussitôt.
## hold : toutes attendent (premier bonus) ; celle en cours s'efface et reviendra ensuite, entière.
## Une carte minutée qui arrive pendant un objectif passe devant lui : il revient ensuite. tip : une carte d'astuce,
## montrée une seule fois par joueur (paramètre « tips »). Le temps ne s'écoule pas menu ouvert.
## Jamais plus haute que la moitié de l'écran : ses textes rapetissent jusqu'à tenir (_fit).
## Devant un écran (Hud.screen_view) : réduite à un onglet en bas à droite, une flèche et le titre seul, temps
## suspendu ; sous la souris (libre), presque effacée : on voit et on clique ce qu'elle couvre (elle ne prend jamais
## la souris).

const WIDTH := 200.0
const IMAGE := Vector2(184, 61)  # basse : la place va au texte
const DRAWN := Vector2(184, 92)  # taille des dessins qui ne s'adaptent pas (InfoArt.fixed) : réduits pour tenir
const MARGIN := 8.0  # au bord de l'écran
const MIN_SCALE := 0.55  # textes au plus petit, pour tenir dans la moitié de l'écran
const PAD := 8.0  # marge intérieure
const RADIUS := 4
const BG := Color(0, 0, 0, 0.75)
const IMAGE_BG := Color(0.06, 0.065, 0.075)  # opaque : le cadre sert de masque à l'image (son alpha la rendrait transparente)
const TITLE := 16  # tailles des textes (UiKit.size)
const TEXT := 12
const SMALL := 9
const TEXT_COLOR := Color(0.8, 0.81, 0.82)
const GREEN := Color(0.3, 0.95, 0.45)
const RED := Color(1.0, 0.35, 0.3)
const LINE := 2.0  # épaisseur de la ligne du bas
const IN := 0.3  # apparition (s)
const OUT := 0.35  # effacement (s)
const SHIFT := 12.0  # glissement à l'apparition et à l'effacement (px)
const SETTLE := 4  # images au moins avant l'apparition d'une carte (mise en page, images rendues : InfoShot)
const WARN := 2.5  # durée d'un avertissement (s)
const HOVER_ALPHA := 0.15  # souris dessus
const FADE := 8.0  # vitesse du passage d'une opacité à l'autre (/s)

var world: MineFloor
var current := {}
var _queue: Array[Dictionary] = []
var _column := VBoxContainer.new()
var _box := PanelContainer.new()
var _body := VBoxContainer.new()
var _tab: InfoTab  # carte réduite, devant un écran
var _k := 1.0  # échelle des textes de la carte en cours
var _measured := 0.0  # hauteur de la carte à l'image d'avant : on n'ajuste qu'une mise en page posée
var _fade := 0.0  # opacité de la carte (apparition, effacement)
var _warn: Label
var _hint: Label
var _state := ""  # "show", "linger", "close"
var _left := 0.0  # temps restant de la carte, ou de son maintien (s)
var _span := 0.0
var _full := false  # ligne pleine pendant l'effacement (complétée ou passée)
var _shift := 0.0
var _warn_left := 0.0
var _tween: Tween
var _held := false  # aucune carte ne s'affiche (hold)
var _settle := 0  # images restantes avant l'apparition : la carte se met en page (et à l'échelle) cachée


## Carte : titre, texte, image (Control, libérée avec la carte), durée (0 : jusqu'à complete), passable par Échap,
## maintien après complétion (s). on_end (facultatif) : appelé quand elle s'en va, quelle qu'en soit la raison.
static func card(title: String, text := "", image: Control = null, time := 0.0, skip := false, linger := 0.0) -> Dictionary:
	return {"title": title, "text": text, "image": image, "time": time, "skip": skip, "linger": linger, "done": false}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	add_child(_column)
	var style := UiKit.flat(BG, RADIUS)
	style.content_margin_left = PAD
	style.content_margin_right = PAD
	style.content_margin_top = PAD
	style.content_margin_bottom = PAD + LINE + 3
	_box.add_theme_stylebox_override("panel", style)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(_draw_line.bind(_box))
	_column.add_child(_box)
	_body.add_theme_constant_override("separation", 5)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_body)
	_tab = InfoTab.new(style, _draw_line)
	_column.add_child(_tab)
	_column.visible = false
	Net.members_changed.connect(_on_members)


## Images des cartes en attente : hors de l'arbre, personne d'autre ne les libère.
func _exit_tree() -> void:
	for c in _queue:
		if c.image and is_instance_valid(c.image) and not c.image.is_inside_tree():
			c.image.free()
	_queue.clear()


## first : devant toutes celles qui attendent.
func push(c: Dictionary, first := false) -> Dictionary:
	if first:
		_queue.push_front(c)
		_next()
	elif not current.is_empty() and c.time > 0.0 and current.time == 0.0 and _state == "show":  # passe devant un objectif
		_detach(current)
		_queue.push_front(current)
		_open(c)
	else:
		_queue.append(c)
		_next()
	return c


## Objectif atteint : la carte se ferme (ou reste son temps de maintien) ; en attente, elle s'en va sans bruit.
func complete(c: Dictionary) -> void:
	if c.done:
		return
	c.done = true
	if is_same(c, current):
		world.sfx.ui("step", -16.0)
		if c.linger > 0.0 and _state == "show":
			_state = "linger"
			_left = c.linger
			_span = c.linger
			_hint.text = tr("INFO_SKIP")
			_hint.visible = true
		elif _state != "close":
			_close(true)
	elif _queue.has(c):
		_queue.erase(c)
		_end(c)


## Retire une carte sans animation (son auteur disparaît : étage reconstruit).
func drop(c: Dictionary) -> void:
	c.erase("on_end")
	if is_same(c, current):
		if _tween:
			_tween.kill()
		_end(c)
		current = {}
		_column.visible = false
		_next()
	elif _queue.has(c):
		_queue.erase(c)
		_end(c)


## Astuce montrée une seule fois par joueur ; build : Callable qui fabrique la carte (seulement si elle sert).
func tip(id: String, build: Callable, first := false) -> void:
	var seen: Array = Settings.get_value("tips")
	if id in seen:
		return
	Settings.data.tips = seen + [id]
	Settings.save()
	push(build.call(), first)


## Retient toutes les cartes, ou les relâche : la carte en cours s'efface et repassera la première.
func hold(on: bool) -> void:
	if on == _held:
		return
	_held = on
	if not on:
		_next()
	elif _state == "show" and not current.is_empty():
		current.back = true
		_close(false)
	elif _state == "linger":
		_close(true)


## Avertissement en rouge sous la description de la carte en cours (« Non, pas ici ! »).
func warn(text: String) -> void:
	if current.is_empty():
		return
	_warn.text = text
	_warn.visible = true
	_warn_left = WARN


func _on_members() -> void:
	group()


## Info Multijoueur, une fois : seulement en groupe, jamais avant la fin du mot de la fin du tutoriel (InfoTips.tutorial_end).
func group() -> void:
	if Net.social() and world and GameState.tutorial >= Tutorial.STEPS.size() and not world.holos.hush:
		tip("group", func(): return InfoTips.group(world))


func _open(c: Dictionary) -> void:
	current = c
	_k = 1.0
	_measured = 0.0
	_fill(c, tr("INFO_SKIP") if c.skip and c.time > 0.0 else tr("INFO_CLOSE") if c.skip else "", "")
	_state = "show"
	_left = c.time
	_span = c.time
	_full = false
	_warn_left = 0.0
	_fade = 0.0
	_shift = SHIFT
	_settle = SETTLE
	if _tween:
		_tween.kill()


## Carte posée : elle apparaît, d'un seul tenant.
func _reveal() -> void:
	_settle = 0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_fade", 1.0, IN)
	_tween.tween_property(self, "_shift", 0.0, IN)


## Contenu de la carte, textes à l'échelle _k (refait quand elle ne tient pas : l'aide et l'avertissement suivent).
func _fill(c: Dictionary, hint: String, warning: String) -> void:
	_detach(c)
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if c.image:
		_body.add_child(_frame(c.image))
	UiKit.flow(_body, c.title, roundi(TITLE * _k), Color.WHITE)
	if not c.text.is_empty():
		UiKit.flow(_body, c.text, roundi(TEXT * _k), TEXT_COLOR)
	_warn = UiKit.label(_body, warning, roundi(TEXT * _k), RED)
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warn.visible = not warning.is_empty()
	_hint = UiKit.label(_body, hint, roundi(SMALL * _k), UiKit.DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.visible = not hint.is_empty()
	_tab.set_title(c.title, TEXT)


## Trop haute pour la moitié de l'écran : textes un cran plus petits, une fois la mise en page posée. Vrai quand
## elle tient, mise en page posée.
func _fit() -> bool:
	var h := _box.size.y
	var stable := is_equal_approx(h, _measured)
	_measured = h
	if not stable:
		return false
	if h > get_viewport_rect().size.y * 0.5 - MARGIN and _k > MIN_SCALE:
		_k = maxf(_k - 0.08, MIN_SCALE)
		_measured = 0.0
		_fill(current, _hint.text if _hint.visible else "", _warn.text if _warn.visible else "")
		return false
	return true


## Image dans un cadre aux coins arrondis, qui la rogne (le lent zoom des vues en déborde).
func _frame(image: Control) -> Control:
	var holder := Panel.new()
	holder.custom_minimum_size = IMAGE
	holder.add_theme_stylebox_override("panel", UiKit.flat(IMAGE_BG, RADIUS - 1))
	holder.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if image.get_parent():
		image.get_parent().remove_child(image)
	holder.add_child(image)
	if image is InfoArt and (image as InfoArt).fixed():
		var k := IMAGE.y / DRAWN.y
		image.size = DRAWN
		image.scale = Vector2(k, k)
		image.position = Vector2((IMAGE.x - DRAWN.x * k) / 2.0, 0.0)
	else:
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return holder


func _detach(c: Dictionary) -> void:
	if c.image and c.image.get_parent():
		c.image.get_parent().remove_child(c.image)


## full : complétée ou passée, la ligne s'efface pleine ; sinon (temps écoulé) elle est déjà vide.
func _close(full: bool) -> void:
	_state = "close"
	if _tween:
		_tween.kill()
	_fade = 1.0
	_shift = 0.0
	_full = full
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "_fade", 0.0, OUT)
	_tween.tween_property(self, "_shift", SHIFT, OUT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(_closed)


func _closed() -> void:
	var c := current
	current = {}
	_column.visible = false
	if c.erase("back") and not c.done:
		_detach(c)
		_queue.push_front(c)
	else:
		_end(c)
	_next()


func _end(c: Dictionary) -> void:
	if c.image and is_instance_valid(c.image):
		c.image.queue_free()
	if c.has("on_end"):
		c.on_end.call()


func _next() -> void:
	if not _held and current.is_empty() and not _queue.is_empty():
		_open(_queue.pop_front())


func _process(delta: float) -> void:
	_column.visible = not current.is_empty() and Settings.get_value("hud")
	_column.offset_left = -WIDTH - MARGIN + _shift
	_column.offset_right = -MARGIN + _shift
	_column.offset_top = MARGIN
	_column.offset_bottom = -MARGIN
	var hud := get_parent() as Hud
	var small := hud != null and hud.screen_view
	_column.alignment = BoxContainer.ALIGNMENT_END if small else BoxContainer.ALIGNMENT_BEGIN
	_box.visible = not small
	_tab.visible = small
	if current.is_empty():
		return
	if _settle > 0:  # cachée le temps de sa mise en page et de ses images : rien ne court
		_box.modulate.a = 0.0
		_tab.modulate.a = 0.0
		_settle = maxi(_settle - 1, 1)
		if small or (_fit() and _settle == 1):
			_reveal()
		return
	_box.modulate.a = _fade
	_tab.modulate.a = _fade
	var shown := _tab if small else _box
	var hover := Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and shown.get_global_rect().has_point(get_global_mouse_position())
	_column.modulate.a = move_toward(_column.modulate.a, HOVER_ALPHA if hover else 1.0, delta * FADE)
	if not small and _state != "close":
		_fit()
	var running: bool = (world == null or not world.menu.is_open) and not small
	if running and (_state == "linger" or (_state == "show" and _span > 0.0)):
		_left -= delta
		if _left <= 0.0:
			_close(false)
	if _warn_left > 0.0 and running:
		_warn_left -= delta
		_warn.visible = _warn_left > 0.0
	shown.queue_redraw()


## Ligne du bas, verte, sur son rail : elle se vide avec le temps qui reste, pleine à la fermeture d'une carte
## complétée ou passée.
func _draw_line(on: Control) -> void:
	var w := on.size.x - PAD * 2
	var y := on.size.y - PAD * 0.5 - LINE
	on.draw_rect(Rect2(PAD, y, w, LINE), Color(1, 1, 1, 0.1))
	var k := (1.0 if _full else 0.0) if _state == "close" else _left / _span if _span > 0.0 else 0.0
	if k > 0.0:
		on.draw_rect(Rect2(PAD, y, w * clampf(k, 0.0, 1.0), LINE), GREEN)


## Échap : passe la carte en cours si elle le permet (en jeu seulement : ni menu, ni chat, ni écran en main).
func _input(e: InputEvent) -> void:
	if current.is_empty() or _state == "close" or not e.is_action_pressed("ui_cancel"):
		return
	if not (current.skip or _state == "linger") or not _column.visible or world == null:
		return
	if world.player.locked or world.menu.is_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	get_viewport().set_input_as_handled()
	_close(true)
