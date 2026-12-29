class_name Icon
extends Control
## Icône dessinée en code, sans image : "glove", "bag", "pickaxe", "bucket", "vacuum", "collector", "slot", "bill", "gear",
## "power" (quitter), "crate" (stockage), "left" / "right" / "up" / "down" (flèches, de la couleur color), "cube" (de la
## couleur color), "screwdriver", "fuse_burnt" / "fuse_good" (IconFuse), "lock", "exit" (sortie, rouge) ; terminal : "upgrade", "records", "missions", "guide", "prestige" (couronne),
## "cosmetics" (palette), "room" / "elevator" (onglets des cosmétiques, ascenseur des améliorations), "random" (dés), "star" / "star_full" (suivi),
## "jump" / "crouch" (bonshommes de l'épreuve des mouvements, de la couleur color, cernés de sombre), "wave" /
## "starfish" (emotes, de même) ; "mouse_n"
## (souris au bouton n allumé, IconMouse) ; "eye" / "eye_off", "speaker" / "speaker_off", "kick", "ban" (liste des
## joueurs, IconNet), "solo" / "multi" (carrière, IconNet) ; "medal_1" / "medal_2" / "medal_3" (or, argent, bronze : IconMedal) ; "bonus_<id>" (IconBonus) ;
## "archives", "boss", "siren", "steam" (IconSigns) ;
## pictos des achats du terminal : "target", "speed", "suction", "range", "throw", "flame". Dessinée pour une boîte de
## 34 px, mise à l'échelle de la taille du contrôle.

const AIR := Color(0.6, 0.85, 1)  # souffle des pictos de l'aspirateur

var kind := "pickaxe"
var color := Color.WHITE
var skin := ""  # outils : skin dessiné (Cosmetics), celui porté si vide
var _k := 1.0
var _o := Vector2.ZERO


func _init(k := "pickaxe", c := Color.WHITE) -> void:
	kind = k
	if k == "pickaxe":
		add_to_group("pickaxe_icons")  # redessinée quand la pioche change (Pickaxe.refresh)
	if k in SkinPalettes.TOOLS:
		add_to_group("skin_icons")  # redessinée quand le skin porté change
	color = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _rect(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_o + Vector2(x, y) * _k, Vector2(w, h) * _k), c)


func _poly(points: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_o + v * _k)
	draw_colored_polygon(p, c)


## Tournevis en diagonale, d'un seul axe du manche (en bas à droite) à la lame (en haut à gauche) : manche rouge
## ombré d'un côté, bague jaune, tige d'acier, lame plate un peu plus large.
func _screwdriver() -> void:
	var a := Vector2(12, 12)
	var d := Vector2(-1, -1).normalized()
	var n := Vector2(1, -1).normalized()
	var strip := func(s0: float, s1: float, lo: float, hi: float) -> Array:  # le long de l'axe, de lo à hi en travers
		return [a + d * s0 + n * lo, a + d * s1 + n * lo, a + d * s1 + n * hi, a + d * s0 + n * hi]
	var red := Color(0.78, 0.12, 0.1)
	var gold := Color(0.95, 0.8, 0.15)
	var steel := Color(0.72, 0.74, 0.78)
	_poly(strip.call(-1.0, 0.5, -3.0, 3.0), red.darkened(0.2))  # bout arrondi
	_poly(strip.call(0.0, 13.0, -4.0, 4.0), red)
	_poly(strip.call(0.0, 13.0, 1.8, 4.0), red.darkened(0.35))
	_poly(strip.call(1.5, 11.5, -3.0, -1.8), red.lightened(0.3))
	_poly(strip.call(13.0, 15.5, -4.4, 4.4), gold)
	_poly(strip.call(13.0, 15.5, 2.0, 4.4), gold.darkened(0.3))
	_poly(strip.call(15.5, 29.0, -1.4, 1.4), steel)
	_poly(strip.call(15.5, 29.0, 0.3, 1.4), steel.darkened(0.35))
	_poly(strip.call(29.0, 33.0, -2.3, 2.3), steel.lightened(0.15))
	_poly(strip.call(29.0, 33.0, 0.6, 2.3), steel.darkened(0.25))


func _line(points: Array, c: Color, width: float) -> void:
	var p := PackedVector2Array()
	for v in points:
		p.append(_o + v * _k)
	draw_polyline(p, c, width * _k)


## Bonhomme en traits (strokes) et tête ronde, de la couleur color, cerné de sombre pour se lire sur tout fond.
func _figure(strokes: Array, head: Vector2) -> void:
	for pass_k in 2:
		var c := color.darkened(0.8) if pass_k == 0 else color
		var thick := 4.2 if pass_k == 0 else 2.4
		for s in strokes:
			_line(s, c, thick)
		draw_circle(_o + head * _k, (3.6 + (0.9 if pass_k == 0 else 0.0)) * _k, c)


func _draw() -> void:
	_k = minf(size.x, size.y) / 34.0
	_o = size / 2
	if kind.begins_with("mouse_"):  # souris : tracé propre, à part
		IconMouse.paint(self, _o, _k, kind.substr(6).get_slice(":", 0).to_int(), kind.ends_with(":hold"))
		return
	if kind.begins_with("bonus_"):
		IconBonus.draw(self, kind)
		return
	if kind.begins_with("fuse_"):
		IconFuse.draw(self, kind)
		return
	match kind:
		"glove":
			var skin := Color(0.85, 0.65, 0.4)
			_rect(-7, -2, 14, 13, skin)
			for f in 4:
				_rect(-7 + f * 3.6, -12, 2.6, 10, skin)
			_rect(-12, 0, 5, 3, skin)
			_rect(-7, 9, 14, 3, Color(0.55, 0.35, 0.2))
		"bag":
			var leather := Color(0.6, 0.4, 0.22)
			_rect(-10, -6, 20, 18, leather)
			_rect(-10, -6, 20, 6, leather.darkened(0.3))
			_line([Vector2(-5, -6), Vector2(-5, -12), Vector2(5, -12), Vector2(5, -6)], leather, 2)
		"pickaxe":
			# Même dessin que le curseur du menu, centré et agrandi.
			MenuCursor.draw_pickaxe(self, Transform2D(MenuCursor.TILT, Vector2.ONE * _k * 1.33, 0.0, _o)
				* Transform2D(0.0, -MenuCursor.CENTER), Color.html(Economy.pickaxe(GameState.pickaxe).color),  # tête de la pioche forgée
				SkinPalettes.tool("pickaxe", skin))
		"bucket":
			# Comme en main : seau évasé, bord roulé, nervure, anse d'acier, pépites qui dépassent.
			var p := SkinPalettes.tool("bucket", skin)
			var body := SkinPalettes.part(p, "bucket", "body")
			_line([Vector2(-11, -6), Vector2(-9, -12), Vector2(-4, -15), Vector2(4, -15), Vector2(9, -12), Vector2(11, -6)],
				SkinPalettes.part(p, "bucket", "steel"), 1.5)
			for nug in [[-8, -10, Color(0.76, 0.42, 0.22)], [-3, -11, Color(0.6, 0.6, 0.6)], [2, -10, Color(0.66, 0.69, 0.72)]]:
				_rect(nug[0], nug[1], 5, 5, nug[2])
			_poly([Vector2(-12, -6), Vector2(12, -6), Vector2(9, 13), Vector2(-9, 13)], body)
			_rect(-13, -8, 26, 3, SkinPalettes.relief(body, 0.08) if not p.has("glow") else SkinPalettes.part(p, "bucket", "steel"))
			_rect(-10.5, 4, 21, 1.5, SkinPalettes.relief(body, 0.2) if not p.has("glow") else SkinPalettes.part(p, "bucket", "grip"))
		"vacuum":
			# Comme en main : corps à bande, réservoir vitré plein de pépites, buse évasée ; poignée inclinée, pontet,
			# gâchette.
			var p := SkinPalettes.tool("vacuum", skin)
			var slate := SkinPalettes.part(p, "vacuum", "slate")
			var brass := SkinPalettes.part(p, "vacuum", "brass")
			var metal := SkinPalettes.part(p, "vacuum", "metal")
			var grip := SkinPalettes.part(p, "vacuum", "grip")
			_rect(-3, 5, 1, 4, metal)  # pontet : devant, puis dessous jusqu'à la poignée
			_rect(-8.5, 8, 6.5, 1, metal)
			_rect(-5.5, 5, 1, 2.5, metal)  # gâchette
			_poly([Vector2(-13, 4), Vector2(-7, 4), Vector2(-10, 15), Vector2(-16, 15)], grip)
			_poly([Vector2(-12.5, 6), Vector2(-8.5, 6), Vector2(-10.5, 13), Vector2(-14.5, 13)],
				SkinPalettes.part(p, "vacuum", "plate"))
			_poly([Vector2(-16, -4), Vector2(2, -4), Vector2(4, 5), Vector2(-14, 5)], slate)
			_rect(-16, -1, 18, 3, SkinPalettes.part(p, "vacuum", "band"))
			_rect(-13, -12, 13, 7, Color(0.6, 0.85, 0.95, 0.45))
			for nug in [[-11, -9, Color(0.76, 0.42, 0.22)], [-7.5, -10, Color(0.6, 0.6, 0.6)], [-4, -8.5, Color(0.66, 0.69, 0.72)]]:
				_rect(nug[0], nug[1], 3, 3, nug[2])
			_rect(-15, -13, 2, 9, brass)
			_rect(-1, -13, 2, 9, brass)
			_rect(2, -2.5, 9, 4, metal)
			_rect(5, -3.5, 2, 6, brass)
			_poly([Vector2(11, -2.5), Vector2(16, -7), Vector2(16, 6), Vector2(11, 1.5)], metal.lightened(0.15))
			draw_circle(_o + Vector2(-3, 2) * _k, 1.4 * _k, Color(0.3, 1, 0.5))
		"collector":
			var brick := Color(0.32, 0.29, 0.27)
			_rect(-3, -16, 6, 9, brick)
			_rect(-13, -8, 26, 22, brick)
			_rect(-8, 0, 16, 9, Color(0.02, 0.02, 0.025))
		"eye", "eye_off", "speaker", "speaker_off", "kick", "ban", "solo", "multi", "glasses":  # joueurs : tracé propre, à part
			IconNet.draw(self, kind)
		"cosmetics", "room", "elevator", "random":  # cosmétiques : tracé propre, à part
			IconCosmetics.draw(self, kind)
		"food", "drink", "sleep", "bladder", "bowel", "panini", "stats":  # besoins vitaux : tracé propre, à part
			IconNeeds.draw(self, kind)
		"archives", "boss", "siren", "steam":  # tracé propre, à part
			IconSigns.draw(self, kind)
		"medal_1", "medal_2", "medal_3":  # médailles du classement : tracé propre, à part
			IconMedal.draw(self, kind)
		"roombot":  # robot rond : coque, verre et ses pépites, couvercle, antenne au voyant vert
			var p := SkinPalettes.tool("roombot", skin)
			var shell := SkinPalettes.part(p, "roombot", "shell")
			_rect(-14, 2, 28, 9, shell)
			_rect(-15, 6, 30, 3, SkinPalettes.part(p, "roombot", "dark"))
			_rect(-9, -5, 18, 7, Color(0.6, 0.85, 1.0, 0.6))
			for k in 4:
				_rect(-6 + k * 3.2, -1 - (k % 2) * 1.5, 2, 2, [Color(0.9, 0.7, 0.2), Color(0.3, 0.5, 0.9), Color(0.8, 0.4, 0.2), Color(0.5, 0.85, 0.4)][k])
			_rect(-10, -7.5, 20, 3, SkinPalettes.part(p, "roombot", "lid"))
			_line([Vector2(5, -7.5), Vector2(8, -14)], shell.lightened(0.3) if p.has("glow") else SkinPalettes.relief(shell, 0.0), 1.5)
			draw_circle(_o + Vector2(8, -15) * _k, 2.4 * _k, Color(0.3, 1, 0.4))
		"jump":  # mains en l'air, traits sous les pieds
			_figure([[Vector2(0, -5), Vector2(0, 4)], [Vector2(-6, -13), Vector2(0, -3), Vector2(6, -13)],
				[Vector2(-4, 10), Vector2(0, 4), Vector2(4, 10)], [Vector2(-6, 12), Vector2(-6, 16)], [Vector2(0, 13), Vector2(0, 17)],
				[Vector2(6, 12), Vector2(6, 16)]], Vector2(0, -9))
		"crouch":  # jambes en V, traits au-dessus de la tête
			_figure([[Vector2(-4, -17), Vector2(-4, -13)], [Vector2(0, -18), Vector2(0, -14)], [Vector2(4, -17), Vector2(4, -13)],
				[Vector2(0, -2), Vector2(0, 5)], [Vector2(-7, 4), Vector2(0, 0), Vector2(7, 4)],
				[Vector2(-3, 15), Vector2(-8, 9), Vector2(0, 5), Vector2(8, 9), Vector2(3, 15)]], Vector2(0, -6))
		"wave":  # emote : une main levée qui s'agite
			_figure([[Vector2(0, -5), Vector2(0, 5)], [Vector2(-5, 3), Vector2(0, -3), Vector2(6, -8), Vector2(6, -15)],
				[Vector2(-4, 15), Vector2(0, 5), Vector2(4, 15)], [Vector2(10, -17), Vector2(12, -13)], [Vector2(11, -9), Vector2(13, -7)]], Vector2(0, -9))
		"starfish":  # emote : couché bras et jambes écartés
			_figure([[Vector2(0, -4), Vector2(0, 5)], [Vector2(-13, -11), Vector2(0, -2), Vector2(13, -11)],
				[Vector2(-10, 16), Vector2(0, 5), Vector2(10, 16)]], Vector2(0, -9))
		"slot":
			_rect(-12, -13, 20, 27, Color(0.75, 0.12, 0.12))
			_rect(-9, -7, 14, 10, Color(0.96, 0.93, 0.85))
			for k in 3:
				draw_circle(_o + Vector2(-6.5 + k * 4.5, -2) * _k, 1.6 * _k, Color(0.85, 0.1, 0.15))
			_line([Vector2(8, 5), Vector2(14, -6)], Color(0.75, 0.78, 0.8), 2)
			draw_circle(_o + Vector2(14, -8) * _k, 2.6 * _k, Color(0.85, 0.1, 0.1))
		"bill":
			var green := Color(0.35, 0.65, 0.35)
			_rect(-15, -8, 30, 16, green)
			_rect(-12, -5, 24, 10, green.darkened(0.4))
			draw_circle(_o, 3.5 * _k, green)
		"gear":
			for t in 8:
				var a := t * TAU / 8
				var u := Vector2(cos(a), sin(a))
				var v := u.orthogonal()
				_poly([u * 7 - v * 2.5, u * 13 - v * 2.5, u * 13 + v * 2.5, u * 7 + v * 2.5], color)
			draw_circle(_o, 9.5 * _k, color)
			draw_circle(_o, 4 * _k, Color(0.02, 0.02, 0.025))
		"power":
			draw_arc(_o, 11 * _k, -PI / 2 + 0.7, 3 * PI / 2 - 0.7, 24, color, 3 * _k, true)
			_line([Vector2(0, -15), Vector2(0, -3)], color, 3)
		"cube":
			var q := 17.0
			_poly([Vector2(0, -q), Vector2(q, -q / 2), Vector2(0, 0), Vector2(-q, -q / 2)], color.lightened(0.25))
			_poly([Vector2(-q, -q / 2), Vector2(0, 0), Vector2(0, q), Vector2(-q, q / 2)], color)
			_poly([Vector2(0, 0), Vector2(q, -q / 2), Vector2(q, q / 2), Vector2(0, q)], color.darkened(0.3))
		"screwdriver":
			_screwdriver()
		"crate":
			# Caisse de stockage : planches, cornières sombres, croix de renfort.
			var wood := Color(0.62, 0.46, 0.26)
			_rect(-13, -11, 26, 24, wood)
			for y in [-4.0, 4.0]:
				_rect(-13, y - 0.5, 26, 1, wood.darkened(0.35))
			_line([Vector2(-11, -9), Vector2(11, 11)], wood.darkened(0.25), 2.5)
			for c in [Vector2(-13, -11), Vector2(10, -11), Vector2(-13, 10), Vector2(10, 10)]:
				_rect(c.x, c.y, 3, 3, Color(0.25, 0.25, 0.27))
		"target":  # détection : réticule
			draw_arc(_o, 10 * _k, 0, TAU, 32, color, 2.5 * _k, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_line([d * 6, d * 15], color, 2.5)
			draw_circle(_o, 2.2 * _k, Color(0.95, 0.68, 0.3))
		"speed":  # cadence : double chevron
			for x in [-8.0, 3.0]:
				_line([Vector2(x - 4, -10), Vector2(x + 6, 0), Vector2(x - 4, 10)], color, 3.5)
		"suction":  # pépites tirées vers la buse, à droite
			_nozzle(1)
			_rect(-16, -7, 5, 5, Color(0.76, 0.42, 0.22))
			_rect(-14, 3, 4, 4, Color(0.66, 0.69, 0.72))
			_line([Vector2(-7, -5), Vector2(-2, 0), Vector2(-7, 5)], AIR, 2.5)
		"throw":  # pépites chassées hors de la buse, à gauche
			_nozzle(-1)
			_line([Vector2(-1, -5), Vector2(4, 0), Vector2(-1, 5)], AIR, 2.5)
			_rect(9, -7, 5, 5, Color(0.76, 0.42, 0.22))
			_rect(11, 3, 4, 4, Color(0.66, 0.69, 0.72))
		"range":  # buse à gauche, ondes de plus en plus loin
			_nozzle(-1)
			for k in 3:
				draw_arc(_o + Vector2(-6, 0) * _k, (8 + k * 6) * _k, -0.75, 0.75, 12, Color(AIR, 1.0 - k * 0.25), 2.2 * _k, true)
		"flame":  # surchauffe
			_poly([Vector2(0, -15), Vector2(6, -5), Vector2(10, 4), Vector2(6, 12), Vector2(-6, 12), Vector2(-10, 4), Vector2(-5, -3)], Color(0.95, 0.4, 0.1))
			_poly([Vector2(0, -3), Vector2(4, 4), Vector2(3, 11), Vector2(-3, 11), Vector2(-4, 4)], Color(1, 0.85, 0.3))
		"upgrade":  # barres croissantes, flèche montante
			for k in 3:
				_rect(-14 + k * 7, 6 - k * 6, 5, 9 + k * 6, Color(0.55, 0.85, 1.0).darkened(0.3 - k * 0.15))
			_poly([Vector2(8, -15), Vector2(16, -6), Vector2(11, -6), Vector2(11, 2), Vector2(5, 2), Vector2(5, -6), Vector2(0, -6)], Color(0.45, 0.95, 0.5))
		"records":  # registre relié : couverture, tranche, pages, signet rouge
			_rect(-12, -14, 24, 28, Color(0.42, 0.3, 0.2))
			_rect(-12, -14, 4, 28, Color(0.3, 0.2, 0.13))
			_rect(-6, -11, 15, 22, Color(0.93, 0.9, 0.8))
			for y in [-7.0, -3.0, 1.0, 5.0]:
				_rect(-4, y, 11, 1.4, Color(0.55, 0.55, 0.6))
			_poly([Vector2(4, -14), Vector2(8, -14), Vector2(8, -4), Vector2(6, -6), Vector2(4, -4)], Color(0.85, 0.2, 0.15))
		"missions":  # planchette, pince, cases cochées
			_rect(-12, -12, 24, 27, Color(0.62, 0.46, 0.26))
			_rect(-9, -9, 18, 21, Color(0.93, 0.92, 0.88))
			_rect(-5, -15, 10, 5, Color(0.55, 0.57, 0.6))
			for k in 3:
				var y := -5.0 + k * 6
				_line([Vector2(-7, y), Vector2(-5, y + 2), Vector2(-2, y - 2)], Color(0.2, 0.7, 0.3) if k < 2 else Color(0.6, 0.6, 0.6), 1.6)
				_rect(0, y - 0.5, 7, 1.4, Color(0.45, 0.45, 0.5))
		"guide":  # bulle d'information : rond, « i »
			draw_circle(_o, 14 * _k, Color(0.3, 0.6, 1.0))
			draw_circle(_o + Vector2(0, -7) * _k, 2.4 * _k, Color.WHITE)
			_rect(-2, -2, 4, 11, Color.WHITE)
		"prestige":  # couronne dorée à trois pointes, joyaux
			var gold := Color(1.0, 0.78, 0.22)
			_poly([Vector2(-14, 10), Vector2(-15, -8), Vector2(-7, 0), Vector2(0, -13), Vector2(7, 0), Vector2(15, -8),
				Vector2(14, 10)], gold)
			_rect(-14, 8, 28, 6, gold.darkened(0.25))
			for tip in [Vector2(-15, -9), Vector2(0, -14), Vector2(15, -9)]:
				draw_circle(_o + tip * _k, 2.2 * _k, gold.lightened(0.3))
			draw_circle(_o + Vector2(0, 11) * _k, 2.2 * _k, Color(0.85, 0.15, 0.2))
			for x in [-8.0, 8.0]:
				draw_circle(_o + Vector2(x, 11) * _k, 1.6 * _k, Color(0.25, 0.55, 1.0))
		"star", "star_full":  # étoile de suivi : creuse, ou pleine
			var pts := []
			for k in 10:
				var a := -PI / 2 + k * PI / 5
				pts.append(Vector2(cos(a), sin(a)) * (15.0 if k % 2 == 0 else 6.5))
			if kind == "star_full":
				_poly(pts, Color(1.0, 0.82, 0.25))
			pts.append(pts[0])
			_line(pts, color if kind == "star" else Color(1.0, 0.9, 0.5), 2.0)
		"up":
			_poly([Vector2(-9, 5), Vector2(9, 5), Vector2(0, -6)], color)
		"down":
			_poly([Vector2(-9, -5), Vector2(9, -5), Vector2(0, 6)], color)
		"lock":  # cadenas
			draw_arc(_o + Vector2(0, -4) * _k, 7 * _k, PI, TAU, 16, color, 3 * _k, true)
			_line([Vector2(-7, -4), Vector2(-7, 0)], color, 3)
			_line([Vector2(7, -4), Vector2(7, 0)], color, 3)
			_rect(-11, 0, 22, 15, color)
			_rect(-1.5, 4, 3, 6, Color(0.05, 0.05, 0.06))
		"exit":  # sortie : porte rouge entrouverte, flèche qui en sort
			var red := Color(0.9, 0.2, 0.15)
			_rect(-12, -14, 15, 28, red.darkened(0.45))
			_poly([Vector2(-12, -14), Vector2(-2, -11), Vector2(-2, 15), Vector2(-12, 14)], red)
			_line([Vector2(1, 0), Vector2(14, 0)], Color.WHITE, 3.5)
			_poly([Vector2(9, -6), Vector2(16, 0), Vector2(9, 6)], Color.WHITE)
		"left":
			_poly([Vector2(5, -9), Vector2(5, 9), Vector2(-6, 0)], color)
		"right":
			_poly([Vector2(-5, -9), Vector2(-5, 9), Vector2(6, 0)], color)


## Buse évasée de l'aspirateur, ouverte vers le centre ; side : 1 à droite, -1 à gauche.
func _nozzle(side: int) -> void:
	var metal := Color(0.72, 0.75, 0.78)
	var pts := []
	for v in [Vector2(5, -9), Vector2(10, -3), Vector2(16, -3), Vector2(16, 3), Vector2(10, 3), Vector2(5, 9)]:
		pts.append(Vector2(v.x * side, v.y))
	_poly(pts, metal)
