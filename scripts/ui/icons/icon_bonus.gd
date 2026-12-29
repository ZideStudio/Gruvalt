class_name IconBonus
extends RefCounted
## Icônes des bonus (Bonuses.IDS ; Icon "bonus_<id>") : dessinées pixel par pixel, une lettre par encre, le violet des bonus
## commun à toutes ; "bonus_star" : l'étoile du bloc bonus. Les mêmes au grand écran (BoardBonus), sur les lunettes RA (ArBonus) et au terminal.

const SIDE := 34.0  # boîte d'une Icon
const INKS := {
	"V": Color(0.72, 0.42, 1.0), "v": Color(0.42, 0.18, 0.72), "W": Color(0.95, 0.95, 1.0), "G": Color(0.62, 0.65, 0.7),
	"g": Color(0.36, 0.38, 0.43), "K": Color(0.08, 0.07, 0.1), "N": Color(0.58, 0.38, 0.2), "Y": Color(1.0, 0.8, 0.25),
	"y": Color(0.78, 0.55, 0.12), "E": Color(0.42, 0.82, 0.48), "e": Color(0.2, 0.5, 0.28),
}
const MAPS := {
	"frenzy": [  # pioche entre deux élans
		".............", "....WWWWW....", "..WWWWWWWWW..", ".WWG..N..GWW.", ".WG...N...GW.", ".G....N....G.", "......N......",
		"V.....N.....V", "VV....N....VV", ".VV...N...VV.", "..V...N...V..", "......N......", "......N......"],
	"haste": [  # deux chevrons
		".............", ".V....W......", ".VV...WW.....", "..VV...WW....", "...VV...WW...", "....VV...WW..", ".....VV...WW.",
		"....VV...WW..", "...VV...WW...", "..VV...WW....", ".VV...WW.....", ".V....W......", "............."],
	"sale": [  # billet, valeur en hausse
		"..........V..", ".........VVV.", "........VVVVV", "..........V..", "..........V..", "EEEEEEEE..V..", "EeeeeeeE..V..",
		"EeeEEeeE.....", "EeEeeEeE.....", "EeEeeEeE.....", "EeeEEeeE.....", "EeeeeeeE.....", "EEEEEEEE....."],
	"sweep": [  # gueule du collecteur, pépites aspirées
		"V..........GG", "........GGGGG", "..Y...GGGKKKK", ".....GGKKKKKK", "V.V..GKKKKKKK", ".....GKKKKKKK", "..YV.GKKKKKKK",
		".....GKKKKKKK", "V.V..GKKKKKKK", ".....GGKKKKKK", "..Y...GGGKKKK", "........GGGGG", "V..........GG"],
	"pour": [  # trappes ouvertes, blocs en chute
		"GGGGGGGGGGGGG", "GYKYKYKYKYKYG", "G...........G", "G..VVV......G", "GG.VvV.....GG", ".G.VVV.....G.", ".......VVV...",
		".......VvV...", "..VVV..VVV...", "..VvV........", "..VVV........", ".............", "WWWWWWWWWWWWW"],
	"vacuum": [  # aspistolet, souffle doublé
		".............", ".........V..V", "GGG.....V..V.", "GGGGGG.V..V..", "GgGGGGG.V..V.", "ggggggG.V..V.", "GGGGGGG.V..V.",
		"GGGGGG.V..V..", "GGG.....V..V.", "gg.......V..V", "gg...........", "ggg..........", "............."],
	"column": [  # colonne de blocs fendue de haut en bas
		"...GGGWGGG...", "...GggWggG...", "...GgWgggG...", "...GGWGGGG...", "...GGGWGGG...", "...GgggWgG...", "...GggWggG...",
		"...GGWGGGG...", "...GgWgggG...", "V..GggWggG..V", "VV.GGGWGGG.VV", ".VV.......VV.", "..V.......V.."],
	"vein": [  # cristaux dans la roche
		".............", "......Y......", ".....YYY.....", "..V..YyY..V..", ".VVV.YyY.VVV.", ".VvV.YyY.VvV.", ".VvV.YyY.VvV.",
		"gVvVgYyYgVvVg", "ggVggYyYggVgg", "ggggggYgggggg", "ggKgggggKgggg", ".gggKggggggg.", "............."],
}


static func draw(ic: Icon, kind: String) -> void:
	if kind == "bonus_star":  # étoile du bloc bonus (carte d'information)
		var low := Vector2(0, SIDE / 4.0 * (1.0 - cos(PI / 5.0)))  # deux pointes en bas, moins loin que celle du haut : recentrée
		for ring: Array in [[SIDE / 2.0, INKS.v], [SIDE / 2.0 - 3.0, INKS.V]]:
			var points: Array[Vector2] = []
			for p in Shapes.star_points(ring[0], -1.0):
				points.append(p + low)
			ic._poly(points, ring[1])
		return
	var map: Array = MAPS.get(kind.trim_prefix("bonus_"), MAPS.frenzy)
	var px := SIDE / map.size()
	for y in map.size():
		var row: String = map[y]
		var x := 0
		while x < row.length():
			var end := x + 1
			while end < row.length() and row[end] == row[x]:
				end += 1
			if row[x] != ".":  # une seule bande par suite de pixels ; un soupçon de recouvrement entre les rangées
				ic._rect(x * px - SIDE / 2.0, y * px - SIDE / 2.0, (end - x) * px, px + 0.15, INKS[row[x]])
			x = end
