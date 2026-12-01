class_name SkinPalettes
extends RefCounted
## Couleurs de chaque skin (Cosmetics) : outils (pièces nommées comme dans leur modèle, `glow` : celles qui luisent),
## écran du terminal et borne pour la salle, briques du collecteur (CollectorSkins). Un skin absent d'une table garde
## les couleurs d'origine.

## Écran du terminal : fond, boutons, liseré, texte, cadres des blocs, lueur de la lampe.
const SCREENS := {
	"concrete": {"bg": Color(0.02, 0.08, 0.36), "button": Color(0.08, 0.2, 0.62), "line": Color(0.6, 0.8, 1),
		"text": Color(0.85, 0.92, 1), "panel": Color(0.01, 0.04, 0.22), "glow": Color(0.3, 0.5, 1.0)},
	"newyear": {"bg": Color(0.09, 0.02, 0.16), "button": Color(0.36, 0.09, 0.42), "line": Color(1, 0.8, 0.38),
		"text": Color(1, 0.92, 0.7), "panel": Color(0.05, 0.01, 0.1), "glow": Color(0.85, 0.4, 1.0)},
	"halloween": {"bg": Color(0.01, 0.045, 0.02), "button": Color(0.05, 0.24, 0.08), "line": Color(0.45, 1, 0.4),
		"text": Color(0.75, 1, 0.65), "panel": Color(0.0, 0.03, 0.01), "glow": Color(0.3, 1.0, 0.3)},
	"neon": {"bg": Color(0.12, 0.08, 0.26), "button": Color(0.38, 0.22, 0.56), "line": Color(0.55, 0.92, 1),
		"text": Color(0.93, 0.98, 1), "panel": Color(0.08, 0.05, 0.18), "glow": Color(0.85, 0.6, 1.0)},
}
## Éclairage de la salle (bandeaux et projecteurs), en fraction de celui d'origine : le béton propre du Néon renvoie
## plus de lumière.
const LIGHTS := {"neon": 0.75}
## Borne : peinture des coques, liseré.
const KIOSKS := {
	"concrete": [Color(0.11, 0.3, 0.31), Color(0.85, 0.65, 0.12)],
	"newyear": [Color(0.24, 0.07, 0.27), Color(0.95, 0.76, 0.26)],
	"halloween": [Color(0.15, 0.08, 0.19), Color(1.0, 0.5, 0.08)],
	"neon": [Color(0.17, 0.18, 0.22), Color(1, 0.55, 0.85)],  # graphite : rien de blanc qui éblouisse
}
## Outils, pièce par pièce.
const TOOLS := {
	"pickaxe": {
		"stock": {"handle": Color(0.35, 0.24, 0.13), "hilt": Color(0.23, 0.16, 0.08)},
		"neon": {"handle": Color(0.2, 0.2, 0.25), "hilt": Color(0.12, 0.12, 0.16), "eye": Color(1, 0.55, 0.85),
			"ring": Color(0.5, 0.92, 1), "glow": ["eye", "ring"]},
	},
	"bucket": {
		"stock": {"body": Color(0.93, 0.93, 0.9), "steel": Color(0.6, 0.62, 0.65), "inner": Color(0.78, 0.78, 0.76),
			"grip": Color(0.16, 0.17, 0.19)},
		"neon": {"body": Color(0.8, 0.82, 0.88), "steel": Color(1, 0.55, 0.85), "inner": Color(0.6, 0.62, 0.68),
			"grip": Color(0.5, 0.92, 1), "glow": ["steel", "grip"]},
	},
	"vacuum": {
		"stock": {"slate": Color(0.2, 0.23, 0.26), "brass": Color(0.8, 0.62, 0.3), "metal": Color(0.68, 0.7, 0.73),
			"band": Color(0.95, 0.55, 0.12), "grip": Color(0.12, 0.13, 0.15)},
		"neon": {"slate": Color(0.24, 0.25, 0.3), "brass": Color(1, 0.55, 0.85), "metal": Color(0.75, 0.77, 0.82),
			"band": Color(0.5, 0.92, 1), "grip": Color(0.14, 0.14, 0.18), "glow": ["brass", "band"]},
	},
	"roombot": {
		"stock": {"shell": Color(0.72, 0.72, 0.75), "dark": Color(0.12, 0.12, 0.13), "lid": Color(0.95, 0.45, 0.1)},
		"neon": {"shell": Color(0.82, 0.84, 0.9), "dark": Color(0.5, 0.92, 1), "lid": Color(1, 0.55, 0.85), "glow": ["lid", "dark"]},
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


## Matériau d'une pièce d'outil : aplat toon, lumineux si le skin le veut.
static func material(w: MineFloor, p: Dictionary, slot: String, key: String) -> StandardMaterial3D:
	return w.material(part(p, slot, key), key in p.get("glow", []))


## Note la pièce de chaque maillage d'un outil construit, d'après son matériau d'origine (keys : matériau -> pièce),
## puis l'habille au skin porté.
static func tag(w: MineFloor, node: Node, slot: String, keys: Dictionary) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if keys.has(mi.material_override):
			mi.set_meta("skin", keys[mi.material_override])
			mi.set_meta("skin_base", mi.material_override)
	dress(w, node, slot)


## Pièces notées (tag) aux couleurs du skin porté ; celles que le skin ne change pas reprennent leur matériau d'origine.
static func dress(w: MineFloor, node: Node, slot: String) -> void:
	var p := tool(slot)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("skin"):
			var key: String = mi.get_meta("skin")
			mi.material_override = material(w, p, slot, key) if p.has(key) else mi.get_meta("skin_base")
