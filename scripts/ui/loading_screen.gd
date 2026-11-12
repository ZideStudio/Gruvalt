class_name LoadingScreen
extends CanvasLayer
## Écran de chargement du démarrage, dans la continuité de l'écran de démarrage de Godot (application/boot_splash :
## même fond, même logo au pixel près). Le monde, déjà construit, reste en pause derrière le temps que ses shaders
## se compilent ; une barre de blocs sous le logo se remplit au rythme des images rendues, puis l'écran s'efface et
## la partie démarre.

const BLOCKS := 12  # barre de chargement, en pixels de l'image du logo
const BLOCK := 14
const GAP := 8
const BAR_Y := 514  # le mot occupe y = 268 à 450 dans l'image
const DURATION := 3.0  # durée minimale du chargement (s)
const MAX_STEP := 0.05  # une image lente (compilation) n'avance la barre que d'autant : l'écran attend que ça tourne
const LIMIT := 6.0  # au-delà, l'écran se lève quoi qu'il arrive
const FADE := 0.3

var _canvas := Control.new()
var _logo: Texture2D
var _bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.BLACK)
var _ink := Color.WHITE if _bg.get_luminance() < 0.5 else Color.BLACK  # barre lisible sur le fond
var _progress := 0.0
var _time := 0.0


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
	_progress = 1.0 if _time >= LIMIT else minf(_progress + minf(delta, MAX_STEP) / DURATION, 1.0)
	_canvas.queue_redraw()
	if _progress < 1.0:
		return
	set_process(false)
	get_tree().paused = PauseMenu.holding  # le menu du lancement garde la partie en pause
	var t := create_tween()
	t.tween_property(_canvas, "modulate:a", 0.0, FADE)
	t.tween_callback(queue_free)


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
