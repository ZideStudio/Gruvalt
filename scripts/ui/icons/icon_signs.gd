class_name IconSigns
extends RefCounted
## Icônes à part (Icon) : "archives" (tiroir à fiches), "boss" (bloc géant en colère) et "siren" (gyrophare : frénésie
## d'épreuves) au terminal ; "steam" (logo de Steam, bouton de la liste de souhaits) à l'écran de fin (EndScreen).

const INK := Color(0.06, 0.06, 0.08)
const PAPER := Color(0.93, 0.9, 0.8)
const STEEL := Color(0.5, 0.55, 0.62)
const RED := Color(0.95, 0.16, 0.1)


static func draw(ic: Icon, kind: String) -> void:
	match kind:
		"archives":  # trois fiches à onglet, de plus en plus proches, dans leur tiroir
			for k in 3:
				var y := -15.0 + k * 5.0
				ic._rect(-11 + k, y, 22 - k * 2 + k, 14, PAPER.darkened(0.3 - k * 0.15))
				ic._rect([-9, -1, 5][k], y - 2.0, 6, 3, [Color(0.35, 0.65, 1.0), Color(1.0, 0.72, 0.18), Color(0.4, 0.8, 0.45)][k])
			for y in [-1.0, 2.0]:
				ic._rect(-5, y - 1.0, 11, 1.2, Color(0.5, 0.5, 0.55))
			ic._rect(-15, 1, 30, 14, STEEL.darkened(0.35))
			ic._rect(-14, 2, 28, 12, STEEL)
			ic._rect(-14, 2, 28, 2, STEEL.lightened(0.3))
			ic._rect(-6, 5, 12, 3.5, PAPER)
			ic._rect(-4, 10.5, 8, 2, INK)
		"boss":  # bloc de roche, pépites rouges, regard furieux
			ic._rect(-15, -15, 30, 30, INK)
			ic._rect(-13.5, -13.5, 27, 27, Color(0.5, 0.5, 0.53))
			ic._rect(-13.5, -13.5, 27, 3, Color(0.64, 0.64, 0.67))
			ic._rect(-13.5, 9.5, 27, 4, Color(0.38, 0.38, 0.41))
			for p in [Vector2(-10, -9), Vector2(8, -10), Vector2(-11, 7), Vector2(9, 6)]:
				ic._rect(p.x - 2, p.y - 2, 5, 5, RED.darkened(0.35))
				ic._rect(p.x - 2, p.y - 2, 4, 4, RED)
			for s in [-1.0, 1.0]:  # yeux en biais, sourcils froncés
				ic._poly([Vector2(s * 9, -4), Vector2(s * 2, 0), Vector2(s * 3, 3), Vector2(s * 9, 2)], Color(1.0, 0.85, 0.3))
				ic._line([Vector2(s * 10, -6), Vector2(s * 1.5, -1)], INK, 2.4)
			ic._rect(-6, 6, 12, 4, INK)
			for x in [-4.0, 0.0, 4.0]:
				ic._rect(x - 1.2, 6, 2.4, 2, PAPER)
		"siren":  # gyrophare rouge sur son socle, éclats autour
			ic._rect(-12, 10, 24, 5, INK)
			ic._rect(-10, 6, 20, 4, STEEL)
			ic._rect(-8, -5, 16, 11, RED)
			ic._rect(-6, -8, 12, 3, RED)
			ic._rect(3, -5, 5, 11, RED.darkened(0.3))
			ic._rect(-5, -5, 3, 9, RED.lightened(0.55))
			var lit := Color(1.0, 0.72, 0.25)
			ic._line([Vector2(0, -16), Vector2(0, -11)], lit, 2.4)
			for s in [-1.0, 1.0]:
				ic._line([Vector2(s * 16, -1), Vector2(s * 11, -1)], lit, 2.4)
				ic._line([Vector2(s * 13, -13), Vector2(s * 9.5, -9.5)], lit, 2.4)
		"steam":
			_steam(ic)


## Logo de Steam : disque bleu en dégradé, la bielle blanche et ses deux articulations.
static func _steam(ic: Icon) -> void:
	const R := 16.5
	const STEP := 1.5
	var y := -R
	while y < R:  # dégradé par bandes : le disque reste net à toute taille
		var half := sqrt(maxf(R * R - pow(clampf(y + STEP / 2.0, -R, R), 2.0), 0.0))
		ic._rect(-half, y, half * 2.0, STEP + 0.2, Color(0.07, 0.12, 0.24).lerp(Color(0.08, 0.55, 0.78), (y + R) / (R * 2.0)))
		y += STEP
	var white := Color(0.97, 0.98, 1.0)
	ic._poly([Vector2(-16.4, -1.4), Vector2(-7.0, 2.4), Vector2(-9.2, 7.6), Vector2(-15.8, 4.8)], white)
	ic._poly([Vector2(-4.9, 1.6), Vector2(-0.8, -4.3), Vector2(5.4, 2.0), Vector2(-0.4, 6.2)], white)
	var blue := Color(0.08, 0.3, 0.5)
	for joint: Array in [[Vector2(-5.1, 6.4), 4.8, 3.3, 2.1], [Vector2(5.6, -4.4), 6.4, 4.5, 3.2]]:
		ic.draw_circle(ic._o + joint[0] * ic._k, joint[1] * ic._k, white)
		ic.draw_circle(ic._o + joint[0] * ic._k, joint[2] * ic._k, blue)
		ic.draw_circle(ic._o + joint[0] * ic._k, joint[3] * ic._k, white)
