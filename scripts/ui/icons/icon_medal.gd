class_name IconMedal
extends RefCounted
## Médailles du classement des épreuves communes (Icon "medal_1", "medal_2", "medal_3" : or, argent, bronze) : un
## ruban en V et un disque à pans en pixels, cernés de sombre, un reflet clair ; aussi dans les statistiques du groupe.

const TINTS := [Color(0.98, 0.78, 0.2), Color(0.78, 0.82, 0.88), Color(0.82, 0.5, 0.26)]
const INK := Color(0.05, 0.05, 0.06, 0.9)
const RIBBON := [Color(0.85, 0.16, 0.14), Color(0.2, 0.45, 0.9)]


static func draw(ic: Icon, kind: String) -> void:
	var c: Color = TINTS[clampi(kind.substr(6).to_int(), 1, 3) - 1]
	for i in 2:  # ruban : deux bandes qui descendent vers le disque
		var x := -9.0 if i == 0 else 3.0
		ic._rect(x - 1, -16, 8, 13, INK)
		ic._rect(x, -15, 6, 11, RIBBON[i])
	for pass_k in 2:  # contour, puis le disque
		var g := 1.5 if pass_k == 0 else 0.0
		var k := INK if pass_k == 0 else c
		ic._rect(-5 - g, -6 - g, 10 + g * 2, 2 + g * 2, k)
		ic._rect(-9 - g, -4 - g, 18 + g * 2, 4 + g * 2, k)
		ic._rect(-11 - g, 0 - g, 22 + g * 2, 8 + g * 2, k)
		ic._rect(-9 - g, 8 - g, 18 + g * 2, 4 + g * 2, k)
		ic._rect(-5 - g, 12 - g, 10 + g * 2, 3 + g * 2, k)
	ic._rect(-3, 1, 6, 8, c.darkened(0.3))  # creux du centre
	ic._rect(-7, -2, 3, 3, c.lightened(0.5))  # reflet
