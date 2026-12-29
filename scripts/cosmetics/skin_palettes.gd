class_name SkinPalettes
extends RefCounted
## Couleurs de chaque skin (Cosmetics) : outils (pièces nommées comme dans leur modèle, `glow` : celles qui luisent,
## `pixel` : texture en gros pixels tramés, PIXEL),
## écran du terminal et borne pour la salle, teintes du collecteur (CollectorSkins). Un skin absent d'une table garde
## les couleurs d'origine.

## Écran du terminal : fond, boutons, liseré, texte, cadres des blocs, lueur de la lampe.
const SCREENS := {
	"concrete": {"bg": Color(0.02, 0.08, 0.36), "button": Color(0.08, 0.2, 0.62), "line": Color(0.6, 0.8, 1),
		"text": Color(0.85, 0.92, 1), "panel": Color(0.01, 0.04, 0.22), "glow": Color(0.3, 0.5, 1.0)},
	"newyear": {"bg": Color(0.01, 0.035, 0.16), "button": Color(0.05, 0.12, 0.38), "line": Color(0.6, 0.8, 1),  # nuit :
		"text": Color(0.85, 0.92, 1), "panel": Color(0.005, 0.02, 0.1), "glow": Color(0.25, 0.4, 0.9)},  # l'habituel, foncé
	"halloween": {"bg": Color(0.07, 0.025, 0.0), "button": Color(0.3, 0.11, 0.01), "line": Color(1, 0.6, 0.15),
		"text": Color(1, 0.88, 0.7), "panel": Color(0.04, 0.012, 0.0), "glow": Color(1.0, 0.5, 0.12)},
	"neon": {"bg": Color(0.02, 0.07, 0.15), "button": Color(0.07, 0.24, 0.38), "line": Color(0.55, 0.92, 1),
		"text": Color(0.9, 0.98, 1), "panel": Color(0.01, 0.04, 0.1), "glow": Color(0.45, 0.85, 1.0)},
}
## Éclairage de la salle (bandeaux et projecteurs), en fraction de celui d'origine : le béton propre du Néon renvoie
## plus de lumière.
const LIGHTS := {"neon": 0.75}
## Borne : peinture des coques, liseré.
const KIOSKS := {
	"concrete": [Color(0.11, 0.3, 0.31), Color(0.85, 0.65, 0.12)],
	"newyear": [Color(0.07, 0.1, 0.24), Color(0.95, 0.76, 0.26)],  # bleu nuit et or, sans violet
	"halloween": [Color(0.13, 0.09, 0.07), Color(1.0, 0.5, 0.08)],
	"neon": [Color(0.17, 0.18, 0.22), Color(0.42, 0.6, 1)],  # graphite : rien de blanc qui éblouisse
}
## Skin Pixel : trame d'un carreau de 4 × 4 (0 ombre, 1 couleur, 2 reflet), répété PIXEL_SCALE fois par unité du
## modèle (un pixel d'environ 1,5 cm).
const PIXEL := [[1, 1, 2, 1], [1, 0, 1, 1], [2, 1, 1, 0], [1, 1, 0, 1]]
const PIXEL_SCALE := 16.0

static var _pixels := {}  # couleur -> matériau en gros pixels

## Outils, pièce par pièce. D'origine : noir et gris (le blanc est celui du skin Prestige), jamais un noir pur, qui ne
## prendrait pas la lumière. Les couleurs d'origine d'un outil sont toutes différentes : tag y reconnaît ses pièces.
const TOOLS := {
	"pickaxe": {
		"stock": {"handle": Color(0.35, 0.24, 0.13), "hilt": Color(0.23, 0.16, 0.08)},
		"neon": {"handle": Color(0.2, 0.2, 0.25), "hilt": Color(0.12, 0.12, 0.16), "eye": Color(0.42, 0.6, 1),
			"ring": Color(0.5, 0.92, 1), "glow": ["eye", "ring"]},
		"pixel": {"handle": Color(0.8, 0.44, 0.16), "hilt": Color(0.2, 0.25, 0.78), "eye": Color(0.98, 0.84, 0.2), "pixel": true},
		"forge": {"handle": Color(0.42, 0.27, 0.17), "hilt": Color(0.27, 0.23, 0.21), "eye": Color(1, 0.42, 0.08),
			"ring": Color(1, 0.55, 0.12), "glow": ["eye", "ring"]},  # bois brûlé, fer chauffé au rouge ; assez clairs pour
			# prendre la lumière (sombres, ils restaient noirs)
		"prestige": {"handle": Color(0.93, 0.93, 0.9), "hilt": Color(0.34, 0.35, 0.38), "eye": Color(0.46, 0.48, 0.51)},
	},
	"bucket": {
		"stock": {"body": Color(0.29, 0.295, 0.31), "steel": Color(0.52, 0.54, 0.57), "inner": Color(0.2, 0.205, 0.215),
			"grip": Color(0.42, 0.43, 0.46)},
		"neon": {"body": Color(0.8, 0.82, 0.88), "steel": Color(0.42, 0.6, 1), "inner": Color(0.6, 0.62, 0.68),
			"grip": Color(0.5, 0.92, 1), "glow": ["steel", "grip"]},
		"pixel": {"body": Color(0.96, 0.84, 0.26), "steel": Color(0.22, 0.55, 0.95), "inner": Color(0.78, 0.64, 0.2),
			"grip": Color(0.86, 0.22, 0.2), "pixel": true},
		"forge": {"body": Color(0.46, 0.42, 0.39), "steel": Color(1, 0.45, 0.1), "inner": Color(0.33, 0.29, 0.26),
			"grip": Color(0.45, 0.28, 0.17), "glow": ["steel"]},
		"prestige": {"body": Color(0.93, 0.93, 0.9), "steel": Color(0.6, 0.62, 0.65), "inner": Color(0.78, 0.78, 0.76),
			"grip": Color(0.16, 0.17, 0.19)},
	},
	"vacuum": {
		"stock": {"slate": Color(0.28, 0.285, 0.3), "brass": Color(0.55, 0.57, 0.6), "metal": Color(0.48, 0.49, 0.52),
			"band": Color(0.42, 0.43, 0.46), "grip": Color(0.19, 0.195, 0.21), "plate": Color(0.34, 0.35, 0.37)},  # du seau ;
			# bande plus claire : les LED éteintes de la jauge s'y voient
		"neon": {"slate": Color(0.24, 0.25, 0.3), "brass": Color(0.42, 0.6, 1), "metal": Color(0.75, 0.77, 0.82),
			"band": Color(0.5, 0.92, 1), "grip": Color(0.14, 0.14, 0.18), "plate": Color(0.24, 0.25, 0.3),
			"glow": ["brass", "band"]},
		"pixel": {"slate": Color(0.22, 0.3, 0.82), "brass": Color(0.96, 0.8, 0.2), "metal": Color(0.86, 0.88, 0.92),
			"band": Color(0.9, 0.25, 0.25), "grip": Color(0.15, 0.15, 0.2), "plate": Color(0.3, 0.3, 0.38), "pixel": true},
		"forge": {"slate": Color(0.38, 0.35, 0.33), "brass": Color(1, 0.5, 0.12), "metal": Color(0.58, 0.55, 0.52),
			"band": Color(0.95, 0.35, 0.06), "grip": Color(0.27, 0.24, 0.22), "plate": Color(0.36, 0.32, 0.29),
			"glow": ["brass", "band"]},
		"prestige": {"slate": Color(0.93, 0.93, 0.9), "brass": Color(0.5, 0.52, 0.55), "metal": Color(0.6, 0.62, 0.65),
			"band": Color(0.16, 0.17, 0.19), "grip": Color(0.12, 0.13, 0.15), "plate": Color(0.22, 0.23, 0.25)},
	},
	"roombot": {
		"stock": {"shell": Color(0.31, 0.315, 0.33), "dark": Color(0.16, 0.16, 0.17), "lid": Color(0.5, 0.51, 0.54)},
		"neon": {"shell": Color(0.82, 0.84, 0.9), "dark": Color(0.5, 0.92, 1), "lid": Color(0.42, 0.6, 1), "glow": ["lid", "dark"]},
		"prestige": {"shell": Color(0.72, 0.72, 0.75), "dark": Color(0.12, 0.12, 0.13), "lid": Color(0.95, 0.45, 0.1)},
	},
}


static func screen(skin: String) -> Dictionary:
	return SCREENS.get(skin, SCREENS.concrete)


static func kiosk(skin: String) -> Array:
	return KIOSKS.get(skin, KIOSKS.concrete)


## Couleurs de l'outil slot au skin id (porté par défaut).
static func tool(slot: String, id := "") -> Dictionary:
	var t: Dictionary = TOOLS[slot]
	return t.get(Cosmetics.worn(slot) if id.is_empty() else id, t.stock)


## Couleur d'une pièce, d'origine si le skin ne la change pas.
static func part(p: Dictionary, slot: String, key: String) -> Color:
	return p.get(key, TOOLS[slot].stock.get(key, Color.WHITE))


## Relief dessiné sur une pièce de couleur c (icônes) : plus foncé de k ; sur une pièce sombre, il ne se verrait pas :
## plus clair.
static func relief(c: Color, k: float) -> Color:
	return c.darkened(k) if c.get_luminance() > 0.4 else c.lightened(0.16)


## Matériau d'une pièce d'outil : aplat toon, lumineux si le skin le veut, en gros pixels pour le skin Pixel.
static func material(w: MineFloor, p: Dictionary, slot: String, key: String) -> StandardMaterial3D:
	return flat(w, p, part(p, slot, key), key in p.get("glow", []))


## Aplat de couleur c au style du skin p : toon, ou en gros pixels tramés (Pixel).
static func flat(w: MineFloor, p: Dictionary, c: Color, glow := false) -> StandardMaterial3D:
	if not p.get("pixel", false):
		return w.material(c, glow)
	var key := c.to_html()
	if not _pixels.has(key):
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		for y in 4:
			for x in 4:
				img.set_pixel(x, y, c.lightened(0.05) if PIXEL[y][x] == 2 else (c.darkened(0.08) if PIXEL[y][x] == 0 else c))
		var m: StandardMaterial3D = w.material(Color.WHITE).duplicate()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * PIXEL_SCALE
		_pixels[key] = m
	return _pixels[key]


## Note la pièce de chaque maillage d'un outil construit, d'après son matériau d'origine (keys : matériau -> pièce),
## puis l'habille au skin id (porté par défaut).
static func tag(w: MineFloor, node: Node, slot: String, keys: Dictionary, id := "") -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if keys.has(mi.material_override):
			mi.set_meta("skin", keys[mi.material_override])
			mi.set_meta("skin_base", mi.material_override)
	dress(w, node, slot, id)


## Pièces notées (tag) aux couleurs du skin id (porté par défaut) ; celles que le skin ne change pas reprennent leur
## matériau d'origine.
static func dress(w: MineFloor, node: Node, slot: String, id := "") -> void:
	var p := tool(slot, id)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("skin"):
			var key: String = mi.get_meta("skin")
			mi.material_override = material(w, p, slot, key) if p.has(key) else mi.get_meta("skin_base")
