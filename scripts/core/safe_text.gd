class_name SafeText
extends RefCounted
## Texte venu d'ailleurs (pseudos Steam, chat), rendu inerte avant d'être affiché : caractères de contrôle,
## d'inversion bidi et de largeur nulle retirés, sauts de ligne changés en espaces, marques combinantes limitées
## (un texte ne déborde pas en hauteur), longueur bornée. À afficher dans un Label sans BBCode, jamais comme format.

const MARKS := 2  ## marques combinantes de suite sur une même lettre


## s nettoyé, au plus max_len caractères (« … » s'il est coupé).
static func clean(s: String, max_len: int) -> String:
	var out := ""
	var count := 0
	var marks := 0
	var space := true  # pas d'espace en tête
	for i in mini(s.length(), max_len * 4):  # au-delà, rien ne passerait de toute façon
		var c := s.unicode_at(i)
		if c < 0x20 or (c >= 0x7F and c <= 0x9F) or c == 0x2028 or c == 0x2029:
			c = 0x20
		elif _invisible(c):
			continue
		if _mark(c):
			marks += 1
			if marks <= MARKS and count > 0:
				out += String.chr(c)
			continue
		marks = 0
		if c == 0x20:
			if space:
				continue
			space = true
		else:
			space = false
		if count == max_len:
			return out.strip_edges() + "…"
		out += String.chr(c)
		count += 1
	return out.strip_edges()


## Caractères sans trace à l'écran, qui retournent ou masquent le texte : retirés.
static func _invisible(c: int) -> bool:
	return (c == 0xAD or c == 0x61C or c == 0x115F or c == 0x1160 or c == 0x180E or c == 0x3164 or c == 0xFEFF
		or (c >= 0x200B and c <= 0x200F) or (c >= 0x202A and c <= 0x202E) or (c >= 0x2060 and c <= 0x206F)
		or (c >= 0xFFF9 and c <= 0xFFFB) or (c >= 0xE0000 and c <= 0xE007F))


## Marques combinantes (accents posés sur la lettre d'avant) et sélecteurs de variante.
static func _mark(c: int) -> bool:
	return ((c >= 0x300 and c <= 0x36F) or (c >= 0x483 and c <= 0x489) or (c >= 0x591 and c <= 0x5C7)
		or (c >= 0x610 and c <= 0x61A) or (c >= 0x64B and c <= 0x65F) or (c >= 0x1AB0 and c <= 0x1AFF)
		or (c >= 0x1DC0 and c <= 0x1DFF) or (c >= 0x20D0 and c <= 0x20FF) or (c >= 0xFE00 and c <= 0xFE0F)
		or (c >= 0xFE20 and c <= 0xFE2F))
