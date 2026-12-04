class_name SleepScreen
extends CanvasLayer
## Écran de sommeil, sous les yeux fermés : le fond (DreamBackdrop) apparaît, puis un mini-jeu tiré au hasard
## (SleepGame, chronométré, dur) ; la souris est la pioche du jeu (MenuCursor, curseur natif caché). Gagné, son score
## et le record de ce jeu (GameState.records, montré au terminal) puis le réveil ; perdu, réveil tout de suite (un
## flash rouge). Le score ne rapporte rien : seul le record compte.

signal finished(won: bool)

const TITLE := 4.0  # durée de la carte du jeu (s) : le temps de lire la règle
const RESULT := 2.6
const WOKEN := 3.2  # durée du message de réveil forcé (s)
const FLASH := 1.3  # flash rouge du réveil (s)
const MARGIN := 28.0  # marge du texte dans le plateau (px)

var game_id: String = SleepGame.IDS[randi() % SleepGame.IDS.size()]
var player: Player
var _root := Control.new()
var _stage := Control.new()
var _label := Label.new()
var _game: SleepGame
var _mouse := Input.MOUSE_MODE_CAPTURED
var _cursor := MenuCursor.new()


func _init(p: Player) -> void:
	player = p
	layer = 20


func _ready() -> void:
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.modulate.a = 0.0
	add_child(_root)
	_root.add_child(DreamBackdrop.new())
	_stage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stage.custom_minimum_size = SleepGame.STAGE
	_stage.size = SleepGame.STAGE
	_stage.position = -SleepGame.STAGE / 2
	_root.add_child(_stage)
	var frame := ColorRect.new()  # fond du plateau, à peine plus clair que le rêve
	frame.color = Color(0, 0, 0, 0.62)
	frame.size = SleepGame.STAGE
	_stage.add_child(frame)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = -SleepGame.STAGE / 2 + Vector2(MARGIN, 0)
	_label.size = SleepGame.STAGE - Vector2(MARGIN * 2, 0)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # la règle tient dans le plateau
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", UiKit.size(22))
	_root.add_child(_label)
	_cursor.world = player.world
	add_child(_cursor)
	_cursor.show_cursor(true)
	create_tween().tween_property(_root, "modulate:a", 1.0, 1.2)
	_label.text = "%s\n\n%s" % [tr("SLEEP_" + game_id.to_upper()), tr("SLEEP_" + game_id.to_upper() + "_HOW")]
	get_tree().create_timer(TITLE).timeout.connect(_play)


func _process(_delta: float) -> void:
	if not player.menu_open and Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _play() -> void:
	_label.text = ""
	_game = SleepGame.make(game_id)
	_game.done.connect(_result)
	_stage.add_child(_game)


func _result(score: int, won: bool) -> void:
	var best := int(GameState.records.get(game_id, 0))
	var fresh := score > best
	if fresh:
		GameState.records[game_id] = score
		GameState.save_game()
	_game.queue_free()
	if not won:  # réveillé en sursaut : pas de bilan, juste un flash
		_label.text = "%s\n%s" % [tr("SLEEP_WOKEN"), tr("SLEEP_SCORE") % score]
		_label.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
		var flash := ColorRect.new()
		flash.color = Color(0.9, 0.05, 0.05, 0.5)
		flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(flash)
		create_tween().tween_property(flash, "color:a", 0.0, FLASH)
		get_tree().create_timer(WOKEN).timeout.connect(_end.bind(false))
		return
	_label.text = "%s\n%s%s" % [tr("SLEEP_SCORE") % score, tr("SLEEP_BEST") % maxi(best, score), "\n" + tr("SLEEP_RECORD") if fresh else ""]
	get_tree().create_timer(RESULT).timeout.connect(_end.bind(true))


func _end(won: bool) -> void:
	_cursor.show_cursor(false)
	Input.mouse_mode = _mouse if _mouse == Input.MOUSE_MODE_CAPTURED or player.menu_open else Input.MOUSE_MODE_CAPTURED
	finished.emit(won)
	queue_free()
