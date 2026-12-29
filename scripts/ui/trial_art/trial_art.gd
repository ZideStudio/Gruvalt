class_name TrialArt
extends InfoArt
## Image dessinée de la fiche d'une épreuve (Archives du terminal, TerminalArchives), sans asset et figée : une petite
## scène par épreuve (Trials.KINDS), aux couleurs du jeu. Le dino reprend les dessins de BoardDino.

const FLOOR := Color(0.24, 0.25, 0.28)
const ROCK := Color(0.46, 0.46, 0.48)  # MineFloor.GREY
const DARK := Color(0.05, 0.055, 0.065)
const RED := Color(0.95, 0.12, 0.08)
const GREEN := Color(0.25, 1.0, 0.4)
const GOLD := Color(1.0, 0.72, 0.18)
const YELLOW := Color(0.85, 0.65, 0.1)
const ORE := [Color(0.85, 0.5, 0.25), Color(0.62, 0.66, 0.72), Color(0.25, 0.45, 0.95), Color(0.3, 0.85, 0.45)]


func _init(k: String) -> void:
	super(k)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # dino : gros pixels
	if k == "moves":
		for i in 3:
			var ic := Icon.new(["jump", "crouch", "jump"][i], INK if i != 1 else LIT)
			add_child(ic)
			ic.set_anchors_preset(Control.PRESET_CENTER)
			ic.offset_left = (i - 1) * 62.0 - 20.0
			ic.offset_right = (i - 1) * 62.0 + 20.0
			ic.offset_top = -24.0
			ic.offset_bottom = 16.0


func _draw() -> void:
	if kind in TrialSketches.KINDS:
		TrialSketches.draw(self, kind)
		return
	var c := size / 2.0
	var ground := size.y - 12.0
	match kind:
		"moves":
			for i in [-1, 1]:  # flèches entre les mouvements
				var tip := c + Vector2(i * 31.0 + 6.0, -4.0)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8, -5), tip + Vector2(-8, 5)]), Color(INK, 0.6))
			for i in 3:
				_round(Rect2(c + Vector2((i - 1) * 62.0 - 9.0, 24.0), Vector2(18, 6)), LIT if i == 1 else CAP, 2)
		"colors":
			var cols: Array = ColorsTrial.COLORS.slice(0, 4)
			_round(Rect2(c.x - 34.0, 6.0, 68.0, 20.0), CAP_EDGE, 3)
			_round(Rect2(c.x - 31.0, 9.0, 62.0, 14.0), cols[0], 2)
			for i in 10:
				for j in 3:
					var col: Color = cols[(floori(i / 2.0) + j) % cols.size()]
					draw_rect(Rect2(c.x - 75.0 + i * 15.0, 40.0 + j * 15.0, 14.0, 14.0), col.darkened(0.15))
			_figure(Vector2(c.x - 75.0 + 4 * 15.0 + 7.0, 66.0), LIT, 0.7)
		"fill":
			_block(Vector2(c.x - 60.0, ground - 13.0), 26.0)
			var cab := Rect2(c.x + 4.0, 14.0, 62.0, ground - 14.0)
			_round(cab, CAP_EDGE, 3)
			_round(cab.grow(-4.0), DARK, 2)
			for i in 14:  # pépites déposées
				var at := Vector2(cab.position.x + 8.0 + (i % 7) * 7.0, ground - 10.0 - floori(i / 7.0) * 7.0)
				draw_rect(Rect2(at, Vector2(6, 6)), ORE[i % ORE.size()])
			_arrow(Vector2(c.x - 42.0, ground - 20.0), Vector2(c.x + 2.0, ground - 20.0), INK)
			_round(Rect2(cab.position.x, 6.0, cab.size.x, 5.0), CAP, 2)
			_round(Rect2(cab.position.x, 6.0, cab.size.x * 0.9, 5.0), GREEN, 2)
		"pressure":
			draw_rect(Rect2(Vector2.ZERO, size), DARK)
			for k in 5:  # faisceau
				var w := 34.0 - k * 6.0
				draw_rect(Rect2(c.x + 20.0 - w / 2.0, 0, w, ground), Color(GOLD, 0.05 + k * 0.03))
			_round(Rect2(c.x + 20.0 - 24.0, ground - 4.0, 48.0, 8.0), GOLD, 3)
			var dirs := [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]  # touches mélangées
			for i in 4:
				var at := Vector2(c.x - 62.0 + (i % 2) * 24.0, 30.0 + floori(i / 2.0) * 24.0)
				_round(Rect2(at - Vector2(10, 10), Vector2(20, 20)), CAP, 3)
				_arrow(at - dirs[i] * 5.0, at + dirs[i] * 6.0, LIT)
		"targets":
			draw_rect(Rect2(0, 0, size.x, ground), Color(0.16, 0.17, 0.2))
			for i in 3:
				var at := Vector2(c.x - 40.0 + i * 50.0, 26.0 + (i % 2) * 14.0)
				var col := GREEN if i == 2 else RED
				draw_circle(at, 12.0, col.darkened(0.3))
				draw_circle(at, 8.0, Color(0.9, 0.9, 0.88))
				draw_circle(at, 4.0, col)
			for k in 7:  # tir de pépite vers la cible verte
				var u := k / 7.0
				var p := Vector2(lerpf(18.0, c.x + 58.0, u), lerpf(ground - 6.0, 40.0, u) - sin(u * PI) * 14.0)
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(LIT, 0.4 + u * 0.6))
		"dino":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03))
			draw_line(Vector2(0, ground), Vector2(size.x, ground), Color(0.93, 0.93, 0.93), 2.0)
			var tex := BoardDino._texture("run_a")
			var s := 2.0
			draw_texture_rect(tex, Rect2(Vector2(c.x - 60.0, ground - tex.get_height() * s), tex.get_size() * s), false)
			var box := Rect2(c.x + 30.0, ground - 22.0, 20.0, 22.0)
			draw_rect(box, Color(0.93, 0.93, 0.93), false, 2.0)
			draw_rect(Rect2(box.position + Vector2(6, 7), Vector2(4, 4)), Color(0.93, 0.93, 0.93))
		"rain":
			for i in 7:  # plafond de petits extracteurs
				var x := c.x - 84.0 + i * 24.0
				_round(Rect2(x, 0, 22.0, 12.0), CAP, 2)
				draw_rect(Rect2(x, 10.0, 22.0, 3.0), YELLOW)
			for x in [c.x - 60.0, c.x + 12.0]:  # zones annoncées, pile dessous
				draw_rect(Rect2(x, ground - 3.0, 22.0, 6.0), RED)
				for k in 3:
					draw_line(Vector2(x + 3.0 + k * 7.0, ground + 3.0), Vector2(x + 7.0 + k * 7.0, ground - 3.0), DARK, 2.0)
				draw_colored_polygon(PackedVector2Array([Vector2(x + 4.0, 13.0), Vector2(x + 18.0, 13.0),
					Vector2(x + 24.0, ground - 3.0), Vector2(x - 2.0, ground - 3.0)]), Color(RED, 0.12))
			_block(Vector2(c.x + 23.0, 38.0), 20.0)
			_figure(Vector2(c.x + 62.0, ground), LIT, 0.75)
			for k in 3:  # il s'écarte en courant
				draw_line(Vector2(c.x + 46.0 - k * 2.0, ground - 22.0 + k * 7.0), Vector2(c.x + 38.0 - k * 2.0, ground - 22.0 + k * 7.0), Color(INK, 0.5), 1.5)
		"freeze":
			var screen := Rect2(c.x - 42.0, 4.0, 84.0, 50.0)
			_round(screen, CAP_EDGE, 3)
			_round(screen.grow(-3.0), Color(0.035, 0.045, 0.065), 2)
			var face := Rect2(c.x - 20.0, 10.0, 40.0, 40.0)
			draw_rect(face, ROCK)
			for s in [-1.0, 1.0]:  # visage fâché : sourcils, yeux, dents serrées
				draw_line(Vector2(c.x + s * 14.0, 18.0), Vector2(c.x + s * 4.0, 23.0), DARK, 3.0)
				draw_rect(Rect2(c.x + s * 9.0 - 3.0, 25.0, 6.0, 5.0), DARK)
			draw_rect(Rect2(c.x - 11.0, 37.0, 22.0, 7.0), DARK, false, 2.0)
			draw_line(Vector2(c.x, 37.0), Vector2(c.x, 44.0), DARK, 2.0)
			for i in 9:  # ligne d'arrivée : les croix
				var at := Vector2(c.x - 80.0 + i * 20.0, ground + 2.0)
				draw_line(at + Vector2(-4, -3), at + Vector2(4, 3), GOLD, 2.0)
				draw_line(at + Vector2(-4, 3), at + Vector2(4, -3), GOLD, 2.0)
			for x in [c.x - 70.0, c.x + 54.0]:
				_block(Vector2(x, ground - 14.0), 16.0)
			_figure(Vector2(c.x - 30.0, ground - 6.0), LIT, 0.6)
		"anomaly":
			for i in 2:  # avant, après : le lit a disparu
				var r := Rect2(8.0 + i * (size.x / 2.0), 8.0, size.x / 2.0 - 16.0, size.y - 16.0)
				_round(r, Color(0.16, 0.17, 0.2), 3)
				draw_rect(Rect2(r.position.x + 4.0, r.end.y - 14.0, r.size.x - 8.0, 10.0), FLOOR)
				_round(Rect2(r.get_center().x - 16.0, r.position.y + 6.0, 32.0, 16.0), CAP_EDGE, 2)
				if i == 0:
					_round(Rect2(r.position.x + 8.0, r.end.y - 24.0, 26.0, 10.0), Color(0.55, 0.56, 0.58), 2)
				_round(Rect2(r.end.x - 20.0, r.end.y - 34.0, 12.0, 20.0), LIT.darkened(0.3), 2)
			var lens := Vector2(size.x / 2.0 + 30.0, size.y - 34.0)
			draw_arc(lens, 13.0, 0.0, TAU, 24, LIT, 2.5)
			draw_line(lens + Vector2(9, 9), lens + Vector2(18, 18), LIT, 4.0)
		_:
			super()


## Bloc de roche et ses pépites, de côté side.
func _block(at: Vector2, side: float) -> void:
	draw_rect(Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), ROCK)
	draw_rect(Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), ROCK.darkened(0.4), false, 1.5)
	var nub := maxf(side * 0.16, 3.0)
	for k in 4:
		var p := at + Vector2([-0.3, 0.25, -0.1, 0.3][k], [-0.25, -0.1, 0.3, 0.28][k]) * side
		draw_rect(Rect2(p - Vector2.ONE * nub / 2.0, Vector2.ONE * nub), ORE[k % ORE.size()])


## Prisonnier : corps arrondi, tête, à l'échelle k (pieds en at).
func _figure(at: Vector2, c: Color, k := 1.0) -> void:
	_round(Rect2(at + Vector2(-13, -34) * k, Vector2(26, 34) * k), c.darkened(0.35), roundi(9 * k))
	draw_circle(at + Vector2(0, -44) * k, 9.0 * k, c.darkened(0.2))


func _arrow(a: Vector2, b: Vector2, c: Color) -> void:
	var d := (b - a).normalized()
	draw_line(a, b - d * 4.0, c, 2.0)
	var n := d.orthogonal() * 4.0
	draw_colored_polygon(PackedVector2Array([b, b - d * 6.0 + n, b - d * 6.0 - n]), c)
