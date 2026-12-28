class_name IconNet
extends RefCounted
## Icônes de la liste des joueurs (Icon, GroupMembers), en pavés francs de la couleur de l'icône : "eye" / "eye_off"
## (hologramme montré, masqué), "speaker" / "speaker_off" (sourdine), "kick" (botte : exclure), "ban" (marteau :
## bannir) ; carrière du Registre : "solo" (un bonhomme), "multi" (trois, superposés). Cernées de sombre pour rester
## lisibles sur le fond éclairé du survol. Et "glasses" (lunettes RA, ArOverlay).

const INK := Color(0.05, 0.05, 0.06, 0.9)


static func draw(ic: Icon, kind: String) -> void:
	var c := ic.color
	match kind:
		"eye", "eye_off":
			for pass_k in 2:  # contour, puis l'œil
				var g := 1.5 if pass_k == 0 else 0.0
				var k := INK if pass_k == 0 else c
				ic._rect(-6 - g, -9 - g, 12 + g * 2, 2 + g * 2, k)
				ic._rect(-11 - g, -7 - g, 22 + g * 2, 3 + g * 2, k)
				ic._rect(-14 - g, -4 - g, 28 + g * 2, 8 + g * 2, k)
				ic._rect(-11 - g, 4 - g, 22 + g * 2, 3 + g * 2, k)
				ic._rect(-6 - g, 7 - g, 12 + g * 2, 2 + g * 2, k)
			ic._rect(-5, -5, 10, 10, INK)  # pupille
			ic._rect(-2, -3, 3, 3, c)  # reflet
			if kind == "eye_off":
				_slash(ic, c)
		"speaker", "speaker_off":
			ic._rect(-14, -6, 9, 12, INK)
			ic._rect(-13, -5, 7, 10, c)
			ic._poly([Vector2(-7, -6), Vector2(1, -13), Vector2(1, 13), Vector2(-7, 6)], c)
			if kind == "speaker":
				ic._rect(5, -4, 3, 8, c)
				ic._rect(10, -9, 3, 18, c)
			else:
				for i in 7:
					ic._rect(4 + i * 1.6, -6 + i * 1.6, 3, 3, c)
					ic._rect(4 + i * 1.6, 6 - i * 1.6, 3, 3, c)
		"kick":  # botte : tige, pied, semelle sombre, ligne de vitesse
			ic._rect(-6, -14, 10, 17, INK)
			ic._rect(-5, -13, 8, 16, c)
			ic._rect(-6, 2, 20, 9, INK)
			ic._rect(-5, 3, 18, 7, c)
			ic._rect(-5, 9, 18, 3, c.darkened(0.55))
			ic._rect(-5, -9, 8, 2, c.darkened(0.3))
			for y in [-8.0, -2.0, 4.0]:
				ic._rect(-15, y, 6, 2, Color(c, 0.6))
		"solo":
			_person(ic, 0, 2, 1.1, c)
		"multi":  # trois bonshommes : deux derrière, plus sombres, un devant
			_person(ic, -7, -1, 0.85, c.darkened(0.45))
			_person(ic, 7, -1, 0.85, c.darkened(0.45))
			_person(ic, 0, 4, 0.95, c)
		"ban":  # marteau : manche penché, tête en pavé
			ic._poly([Vector2(-12, 12), Vector2(-9, 15), Vector2(6, 0), Vector2(3, -3)], INK)
			ic._poly([Vector2(-11, 12), Vector2(-9, 14), Vector2(5, 0), Vector2(3, -2)], c.darkened(0.35))
			ic._poly([Vector2(-2, -9), Vector2(6, -17), Vector2(17, -6), Vector2(9, 2)], INK)
			ic._poly([Vector2(-1, -9), Vector2(6, -16), Vector2(16, -6), Vector2(9, 1)], c)
			ic._poly([Vector2(6, -16), Vector2(8, -14), Vector2(1, -7), Vector2(-1, -9)], c.lightened(0.3))
		"glasses":  # lunettes RA : bandeau sombre, deux verres qui luisent, branches
			ic._rect(-16, -7, 32, 12, INK)
			ic._rect(-15, -6, 30, 3, Color(0.75, 0.78, 0.8))
			for x in [-13.0, 2.0]:
				ic._rect(x, -3, 11, 7, Color(0.35, 0.85, 1.0))
				ic._rect(x + 1, -2, 3, 2, Color(0.85, 0.97, 1.0))  # reflet
			ic._rect(-17, -6, 2, 3, Color(0.75, 0.78, 0.8))
			ic._rect(15, -6, 2, 3, Color(0.75, 0.78, 0.8))


## Bonhomme en pavés (tête, épaules, buste) centré en (x, y), à l'échelle s, cerné de sombre.
static func _person(ic: Icon, x: float, y: float, s: float, c: Color) -> void:
	for k in 2:
		var g := 1.2 if k == 0 else 0.0
		var ink := INK if k == 0 else c
		ic._rect(x - 4 * s - g, y - 13 * s - g, 8 * s + g * 2, 8 * s + g * 2, ink)
		ic._rect(x - 7 * s - g, y - 3 * s - g, 14 * s + g * 2, 3 * s + g * 2, ink)
		ic._rect(x - 9 * s - g, y - g, 18 * s + g * 2, 13 * s + g * 2, ink)
	ic._rect(x - 2 * s, y - 11 * s, 2 * s, 2 * s, c.lightened(0.35))  # reflet


## Barre en travers (masqué), cernée.
static func _slash(ic: Icon, c: Color) -> void:
	ic._line([Vector2(-13, 13), Vector2(13, -13)], INK, 6.0)
	ic._line([Vector2(-13, 13), Vector2(13, -13)], c, 3.0)
