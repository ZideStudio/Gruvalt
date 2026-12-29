class_name TrialSketches
extends RefCounted
## Fiches dessinées des épreuves ajoutées après les neuf premières (TrialArt leur passe la main) : même manière, aux
## couleurs du jeu, sans asset.

const KINDS := ["echo", "lasers", "flight", "gas", "stealth", "flood", "cube", "sort"]
const WATER := Color(0.2, 0.45, 0.85)
const GAS := Color(0.75, 0.85, 0.25)
const BEAM := Color(1.0, 0.18, 0.12)


static func draw(a: TrialArt, kind: String) -> void:
	var c := a.size / 2.0
	var ground := a.size.y - 12.0
	match kind:
		"echo":
			for i in 9:  # touches blanches, une jouée (or), une juste (vert)
				var col: Color = TrialArt.GOLD if i == 3 else TrialArt.GREEN if i == 6 else a.INK
				a._round(Rect2(c.x - 72.0 + i * 16.0, 34.0, 15.0, 40.0), col, 2)
			for i in [0, 1, 3, 4, 5, 7]:
				a._round(Rect2(c.x - 61.0 + i * 16.0, 34.0, 10.0, 24.0), TrialArt.DARK, 2)
			for k in 2:  # deux croches au-dessus
				var at := Vector2(c.x - 20.0 + k * 34.0, 22.0 - k * 6.0)
				a.draw_circle(at, 4.5, a.LIT)
				a.draw_line(at + Vector2(4, 0), at + Vector2(4, -16), a.LIT, 2.0)
				a.draw_line(at + Vector2(4, -16), at + Vector2(11, -10), a.LIT, 2.0)
		"lasers":
			for s in [-1.0, 1.0]:  # émetteurs et leurs faisceaux, bas et haut
				a._round(Rect2(c.x + s * 78.0 - 5.0, ground - 52.0, 10.0, 48.0), a.CAP, 2)
			a.draw_line(Vector2(c.x - 73.0, ground - 8.0), Vector2(c.x + 73.0, ground - 8.0), BEAM, 3.0)
			a.draw_line(Vector2(c.x - 73.0, ground - 42.0), Vector2(c.x + 73.0, ground - 42.0), Color(BEAM, 0.35), 3.0)
			a._figure(Vector2(c.x - 10.0, ground - 14.0), a.LIT, 0.6)  # il saute le faisceau bas
			a._arrow(Vector2(c.x + 14.0, ground - 6.0), Vector2(c.x + 14.0, ground - 30.0), a.INK)
		"flight":
			for i in 3:  # cerceaux, un seul allumé
				var at := Vector2(c.x - 30.0 + i * 38.0, 26.0 + (i % 2) * 18.0)
				a.draw_arc(at, 12.0, 0.0, TAU, 24, TrialArt.GREEN if i == 2 else a.CAP_EDGE.lightened(0.3), 3.0)
			var bot := Vector2(c.x - 62.0, ground - 22.0)
			a._round(Rect2(bot - Vector2(16, 4), Vector2(32, 9)), TrialArt.ROCK, 4)
			for s in [-1.0, 1.0]:
				a.draw_line(bot + Vector2(s * 20.0 - 6.0, -6.0), bot + Vector2(s * 20.0 + 6.0, -6.0), a.INK, 2.0)
			a._figure(bot + Vector2(0, -5), a.LIT, 0.45)
			a._arrow(bot + Vector2(22, -24), Vector2(c.x + 30.0, 40.0), a.INK)
		"gas":
			for i in 7:  # nappes de gaz
				a.draw_circle(Vector2(c.x - 66.0 + i * 22.0, 30.0 + (i % 3) * 12.0), 16.0, Color(GAS, 0.18))
			a.draw_rect(Rect2(c.x - 80.0, ground - 20.0, 70.0, 8.0), a.CAP)  # tuyau et volant
			var wheel := Vector2(c.x - 18.0, ground - 16.0)
			a.draw_arc(wheel, 13.0, 0.0, TAU, 24, TrialArt.RED, 3.0)
			for k in 3:
				a.draw_line(wheel, wheel + Vector2.from_angle(k * TAU / 3.0) * 12.0, TrialArt.RED, 2.0)
			for k in 3:  # sifflement
				a.draw_arc(wheel + Vector2(8, -6), 10.0 + k * 7.0, -1.2, -0.3, 8, Color(a.INK, 0.6 - k * 0.15), 2.0)
			a._figure(Vector2(c.x + 48.0, ground), a.LIT, 0.7)
		"stealth":
			var cam := Vector2(c.x + 70.0, 10.0)
			a._round(Rect2(cam - Vector2(10, 4), Vector2(16, 9)), a.CAP, 2)
			var spot := Vector2(c.x + 20.0, ground - 2.0)
			a.draw_colored_polygon(PackedVector2Array([cam, spot + Vector2(-28, 0), spot + Vector2(28, 0)]), Color(TrialArt.RED, 0.22))
			a.draw_line(spot - Vector2(28, 0), spot + Vector2(28, 0), TrialArt.RED, 3.0)
			for i in 3:
				a._block(Vector2(c.x - 60.0 + i * 34.0, ground - 9.0), 16.0)
			a._figure(Vector2(c.x - 30.0, ground), a.LIT, 0.55)
		"flood":
			for i in 4:  # escalier de blocs
				for j in i + 1:
					a._block(Vector2(c.x - 40.0 + i * 20.0, ground - 9.0 - j * 18.0), 18.0)
			a._figure(Vector2(c.x + 20.0, ground - 74.0), a.LIT, 0.5)
			a.draw_rect(Rect2(c.x - 82.0, ground - 22.0, 164.0, 24.0), Color(WATER, 0.55))
			for i in 8:  # vaguelettes
				a.draw_arc(Vector2(c.x - 74.0 + i * 21.0, ground - 22.0), 6.0, PI, TAU, 8, Color(a.INK, 0.6), 1.5)
			for i in 6:  # les petits extracteurs du plafond
				a._round(Rect2(c.x - 80.0 + i * 27.0, 2.0, 25.0, 8.0), a.CAP, 2)
		"cube":
			var gone := [Vector2i(2, 0), Vector2i(0, 1)]  # trous du modèle, à gauche : à casser dans la pleine, à droite
			for full in [false, true]:
				for x in 3:
					for y in 3:
						var at := Vector2(c.x + (30.0 if full else -64.0) + x * 17.0, c.y + (y - 1) * 17.0)
						var hole := Vector2i(x, y) in gone
						if full or not hole:
							a._block(at, 16.0)
						if hole:
							var r := Rect2(at - Vector2.ONE * 8.0, Vector2.ONE * 16.0)
							a.draw_rect(r, Color(TrialArt.GREEN, 0.4 if full else 0.08))
							a.draw_rect(r, Color(TrialArt.GREEN, 1.0 if full else 0.4), false, 2.0)
			a._arrow(Vector2(c.x - 14.0, c.y), Vector2(c.x + 15.0, c.y), a.INK)
		"sort":
			var belt := c.y + 4.0
			a.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 5.0, 0), Vector2(c.x + 5.0, 0), Vector2(c.x + 22.0, belt),
				Vector2(c.x - 22.0, belt)]), Color(a.LIT, 0.16))  # la lampe, sur la pépite à trier
			a._round(Rect2(c.x - 84.0, belt, 168.0, 10.0), a.CAP, 4)
			for i in 9:
				a.draw_circle(Vector2(c.x - 76.0 + i * 19.0, belt + 5.0), 2.6, a.CAP_EDGE)
			for i in 5:
				var side := 14.0 if i == 2 else 11.0
				a.draw_rect(Rect2(c.x + (i - 2) * 34.0 - side / 2.0, belt - side, side, side), TrialArt.RED if i == 2 else TrialArt.ORE[i % 4])
			for s in [-1.0, 1.0]:  # vert : la garder ; rouge : au feu
				a._round(Rect2(c.x + s * 24.0 - 14.0, ground - 9.0, 28.0, 14.0), a.CAP_EDGE, 4)
				a._round(Rect2(c.x + s * 24.0 - 11.0, ground - 13.0, 22.0, 10.0), TrialArt.GREEN.darkened(0.15) if s < 0.0 else TrialArt.RED, 3)
