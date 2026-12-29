class_name BoardDino
extends Control
## Page du grand écran (Board) pendant la course du dino (DinoTrial) : en noir et blanc, à gros pixels, d'après la course
## b.dino (DinoRun), qui survit aux reconstructions de la page. Stalactites qui défilent lentement en haut, sol caillouteux,
## blocs de minerai cernés de blanc et piqués de pépites, oiseaux, dino casqué ; en haut, ce qu'il faut faire (sauter,
## s'accroupir), le temps qui reste et un cœur par choc encore possible. Au choc, l'image s'inverse un instant et
## l'obstacle heurté pâlit (GHOST).

const INK := {"#": Color(0.93, 0.93, 0.93), "+": Color(0.55, 0.55, 0.55), "o": Color(0, 0, 0)}
## Dino debout, de profil vers la droite (18 × 20 avec les jambes) : casque à lampe, gros œil, petits bras.
const HEAD := [
	"..........####....",
	".........######...",
	"........#######++.",
	".......##########.",
	"........#########.",
	"........#####o###.",
	"........#########.",
	"........######....",
	"........########..",
	".......######.....",
	"#.....#######.....",
	"##...#########....",
	"###.##########+...",
	".#############+...",
	"..###########.....",
	"....########......",
]
const LEGS := {
	"stand": [".....##...##......", ".....##...##......", ".....##...##......", ".....###..###....."],
	"run_a": [".....##...##......", ".....##...###.....", ".....##...........", ".....###.........."],
	"run_b": [".....##...##......", "....###...##......", "..........##......", "..........###....."],
}
## Dino baissé (24 × 12).
const DUCK_TOP := [
	"..................####..",
	".................######+",
	"#...............########",
	"##....###########o#####.",
	".##.##################..",
	"..####################..",
	"...#################....",
	"....###############+....",
	".....############.......",
]
const DUCK_LEGS := {
	"duck_a": [".....##....##...........", ".....##....###..........", ".....###................"],
	"duck_b": [".....##....##...........", "....###....##...........", "...........###.........."],
}
## Oiseau vers la gauche (16 × 12), ailes hautes ou basses.
const BIRDS := {
	"bird_up": ["......#.........", "......##........", "......###.......", "......####......", "...##.#####.....",
		"..#o##########..", "++############..", "....###########.", ".....########...", "................",
		"................", "................"],
	"bird_down": ["................", "................", "................", "................", "...##...........",
		"..#o##########..", "++############..", "....###########.", "......#####.....", "......####......",
		"......###.......", "......##........"],
}
const HEART := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
const HEART_Y := 15.0  # haut des cœurs, sous le décompte (u)
const GHOST := 0.28  # opacité d'un obstacle heurté
const TIMER := 44  # taille du décompte (px de l'écran, police des titres)
const HINT := 22  # taille des consignes (Jersey, avant UiKit.size)
const HINT_X := 62.0  # début des consignes, après le dino qui saute (u)

static var _tex := {}

var b: Board
var _icons: Array[Icon] = []


static func build(board: Board) -> void:
	var page := BoardDino.new()
	page.b = board
	page.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.screen.root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for name in ["jump", "crouch"]:
		var ic := Icon.new(name, INK["#"])
		page.add_child(ic)
		page._icons.append(ic)


## Icônes des consignes placées avant le dessin (pas pendant), à leur couleur du moment.
func _process(_delta: float) -> void:
	queue_redraw()
	if b.dino == null:
		return
	var s := size.y / DinoRun.HEIGHT
	var px := UiKit.size(HINT)
	var c := _ink(0.93, b.dino.flash > 0.0)
	for k in _icons.size():
		var ic := _icons[k]
		ic.position = Vector2(HINT_X * s, (7.0 + k * 7.0) * s - px * 0.8)
		ic.size = Vector2.ONE * px * 0.9
		if ic.color != c:
			ic.color = c
			ic.queue_redraw()


func _draw() -> void:
	var run := b.dino
	if run == null:
		return
	var s := size.y / DinoRun.HEIGHT  # px de l'écran par u
	var flip := run.flash > 0.0
	draw_rect(Rect2(Vector2.ZERO, size), _ink(0.03, flip))
	_scenery(run, s, flip)
	for o in run.obstacles:
		if o.bird:
			var frame := "bird_up" if fmod(run.time + o.seed * 0.01, 0.32) < 0.16 else "bird_down"
			_sprite(frame, o.x, o.y, s, flip, GHOST if o.ghost else 1.0)
		else:
			_block(o, s, flip)
	var pose := "stand"
	if run.dead:
		pose = "dead"
	elif run.ducking:
		pose = "duck_a" if fmod(run.scroll, 16.0) < 8.0 else "duck_b"
	elif run.y <= 0.0:
		pose = "run_a" if fmod(run.scroll, 14.0) < 7.0 else "run_b"
	_sprite(pose, DinoRun.DINO_X, run.y, s, flip)
	_texts(run, s, flip)


## Gris v, ou son inverse pendant le flash du choc.
func _ink(v: float, flip: bool, alpha := 1.0) -> Color:
	var k := 1.0 - v if flip else v
	return Color(k, k, k, alpha)


## Stalactites (lentes) au plafond, sol et cailloux (au pas de la course).
func _scenery(run: DinoRun, s: float, flip: bool) -> void:
	var span := run.width + 40.0
	for k in 9:
		var x := fposmod(k * 47.0 - run.scroll * 0.35, span) - 20.0
		var w := 6.0 + (k * 3) % 5
		var h := 3.0 + (k * 5) % 6
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0) * s, Vector2(x + w, 0) * s, Vector2(x + w / 2.0, h) * s]),
			_ink(0.16, flip))
	draw_rect(Rect2(0, DinoRun.GROUND * s, size.x, s), _ink(0.85, flip))
	for k in 24:
		var x := fposmod(k * 29.0 + (k * 7) % 11 - run.scroll, run.width + 10.0) - 5.0
		var depth := 2.0 + (k * 5) % 9
		var w := 1.0 + k % 3
		draw_rect(Rect2(Vector2(x, DinoRun.GROUND + depth) * s, Vector2(w, 1.0) * s), _ink(0.45 if k % 2 else 0.7, flip))


## Bloc de minerai (cols × rows cases) : roche sombre cernée de blanc, trois pépites par case.
func _block(o: Dictionary, s: float, flip: bool) -> void:
	var c := DinoRun.BLOCK
	var a := GHOST if o.ghost else 1.0
	for i in o.cols:
		for j in o.rows:
			var at := Vector2(o.x + i * c, DinoRun.GROUND - (j + 1) * c)
			draw_rect(Rect2(at * s, Vector2(c, c) * s), _ink(0.22, flip, a))
			draw_rect(Rect2(at * s, Vector2(c, c) * s).grow(-s * 0.5), _ink(0.9, flip, a), false, s)
			for n in 3:
				var h: int = (o.seed + i * 37 + j * 61 + n * 113) * 2654435761 % 4096
				var p := Vector2(2 + h % 7, 2 + (h >> 4) % 7)
				draw_rect(Rect2((at + p) * s, Vector2(2, 2) * s), _ink(1.0 if n == 0 else 0.68, flip, a))


## Dessin name, bas à gauche en (x, h) : x depuis la gauche, h au-dessus du sol (u).
func _sprite(name: String, x: float, h: float, s: float, flip: bool, alpha := 1.0) -> void:
	var tex := _texture(name)
	var sz := tex.get_size()
	var at := Vector2(x, DinoRun.GROUND - h - sz.y) * s
	draw_texture_rect(tex, Rect2(at, sz * s), false, Color(Color.BLACK if flip else Color.WHITE, alpha))


## Consignes en haut (après leur icône), décompte en haut à droite, cœurs dessous.
func _texts(run: DinoRun, s: float, flip: bool) -> void:
	var px := UiKit.size(HINT)
	var lines := [tr("TRIAL_DINO_JUMP"), tr("TRIAL_DINO_DUCK")]
	for k in lines.size():
		var at := Vector2(HINT_X * s + px * 1.1, (7.0 + k * 7.0) * s)
		draw_string(UiKit.TEXT_FONT, at, lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, px, _ink(0.75, flip))
	var left := RoomTrial.clock(run.length - run.time)
	draw_string(UiKit.TITLE_FONT, Vector2(0, 12.0 * s), left, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4.0 * s, TIMER, _ink(0.95, flip))
	var heart := _texture("heart")
	for k in 0 if run.dead else run.lives + 1:
		var at := Vector2(run.width - 4.0 - (k + 1) * (heart.get_width() + 2.0) + 2.0, HEART_Y)
		draw_texture_rect(heart, Rect2(at * s, heart.get_size() * s), false, Color.BLACK if flip else Color.WHITE)


## Texture d'un dessin, faite une fois : "stand", "run_a", "run_b", "dead" (œil éteint), "duck_a", "duck_b",
## "bird_up", "bird_down", "heart".
static func _texture(name: String) -> ImageTexture:
	if not _tex.has(name):
		var rows: Array
		if LEGS.has(name):
			rows = HEAD + LEGS[name]
		elif name == "dead":
			rows = HEAD + LEGS.stand
			rows[5] = rows[5].replace("o", "+")
		elif DUCK_LEGS.has(name):
			rows = DUCK_TOP + DUCK_LEGS[name]
		elif name == "heart":
			rows = HEART
		else:
			rows = BIRDS[name]
		var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var ch: String = rows[y][x]
				if INK.has(ch):
					img.set_pixel(x, y, INK[ch])
		_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]
