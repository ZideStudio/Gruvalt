class_name LoadingScreen
extends CanvasLayer
## Écran de chargement du démarrage, dans la continuité de l'écran de démarrage de Godot (application/boot_splash :
## même fond, même logo au pixel près). Le monde, déjà construit, reste en pause derrière le temps que ses shaders
## se compilent : chargé quand les images redeviennent fluides. Le logo reste au moins MIN_TIME ; une barre de blocs
## n'apparaît sous lui que si le chargement traîne au-delà de BAR_AFTER. Puis l'écran s'efface et la partie démarre.

const BLOCKS := 12  # barre de chargement, en pixels de l'image du logo
const BLOCK := 14
const GAP := 8
const BAR_Y := 514  # le mot occupe y = 268 à 450 dans l'image
const MIN_TIME := 0.5  # le logo reste au moins autant (s)
const BAR_AFTER := 2.0  # la barre n'apparaît que si le chargement dure plus (s)
const SLOW := 0.07  # image plus longue : une compilation est en cours
const CALM := 0.25  # chargé une fois les images fluides depuis autant (s)
const LIMIT := 6.0  # au-delà, l'écran se lève quoi qu'il arrive ; la barre se remplit jusque-là
const FILL := 0.2  # la barre affichée se complète en autant avant le fondu
const FADE := 0.3

var _canvas := Control.new()
var _logo: Texture2D
var _bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.BLACK)
var _ink := Color.WHITE if _bg.get_luminance() < 0.5 else Color.BLACK  # barre lisible sur le fond
var _progress := 0.0
var _time := 0.0
var _calm := 0.0
var _bar := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var path: String = ProjectSettings.get_setting("application/boot_splash/image", "")
	if path:
		_logo = load(path)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel art : net à l'échelle entière
	_canvas.draw.connect(_draw_screen)
	add_child(_canvas)


func _process(delta: float) -> void:
	_time += delta
	_calm = 0.0 if delta > SLOW else _calm + delta
	_bar = _time >= BAR_AFTER
	_progress = minf(_time / LIMIT, 1.0)
	_canvas.queue_redraw()
	if _time < LIMIT and (_time < MIN_TIME or _calm < CALM):
		return
	set_process(false)
	var t := create_tween()
	if _bar and _progress < 1.0:
		t.tween_method(_fill, _progress, 1.0, FILL)
	t.tween_callback(func() -> void: get_tree().paused = PauseMenu.holding)  # le menu du lancement garde la pause
	t.tween_property(_canvas, "modulate:a", 0.0, FADE)
	t.tween_callback(queue_free)


func _fill(p: float) -> void:
	_progress = p
	_canvas.queue_redraw()


func _draw_screen() -> void:
	var c := _canvas
	c.draw_rect(Rect2(Vector2.ZERO, c.size), _bg)
	if not _logo:
		return
	# Dessin en pixels de l'écran, à 1:1 comme l'écran de démarrage : le logo ne change pas de taille entre les deux.
	var s := c.get_viewport().get_stretch_transform().get_scale().x
	var screen := c.size * s
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / s)
	var dim := _logo.get_size()
	var o := ((screen - dim) / 2.0).floor()
	c.draw_texture_rect(_logo, Rect2(o, dim), false)
	if not _bar:
		return
	var bar := BLOCKS * BLOCK + (BLOCKS - 1) * GAP
	o += Vector2(floorf((_logo.get_width() - bar) / 2.0), BAR_Y)
	for i in BLOCKS:
		var p := o + Vector2(i * (BLOCK + GAP), 0)
		var fill := clampf(_progress * BLOCKS - i, 0.0, 1.0)
		if fill < 1.0:  # bloc vide : trame de points, comme les gris du logo
			for y in range(0, BLOCK, 2):
				for x in range(0, BLOCK, 2):
					c.draw_rect(Rect2(p + Vector2(x, y), Vector2.ONE), _ink)
		if fill > 0.0:
			c.draw_rect(Rect2(p, Vector2(BLOCK, BLOCK)), Color(_ink, fill))
