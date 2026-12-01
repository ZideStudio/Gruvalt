class_name MuralArt
extends RefCounted
## Motifs peints des salles saisonnières (Murals) : une chaîne par rangée de pixels, de haut en bas ; « . » : rien ; une
## majuscule : pixel qui luit (émissif). Couleurs : la palette de la saison du motif (PALETTES).

const PALETTES := {
	"christmas": {"y": Color(1, 0.78, 0.22), "g": Color(0.12, 0.5, 0.2), "r": Color(0.85, 0.12, 0.12),
		"b": Color(0.2, 0.4, 0.9), "t": Color(0.4, 0.25, 0.12), "w": Color(0.95, 0.95, 0.97)},
	"newyear": {"y": Color(1, 0.8, 0.3), "o": Color(1, 0.55, 0.15), "w": Color(1, 1, 1), "m": Color(1, 0.25, 0.75),
		"p": Color(0.75, 0.35, 1), "c": Color(0.3, 0.85, 1), "b": Color(0.35, 0.5, 1), "g": Color(0.75, 0.85, 0.9)},
	"easter": {"p": Color(1, 0.6, 0.72), "w": Color(0.97, 0.97, 0.95), "y": Color(1, 0.9, 0.4), "m": Color(0.55, 0.92, 0.7),
		"l": Color(0.7, 0.6, 1), "k": Color(0.1, 0.1, 0.1), "o": Color(1, 0.6, 0.2)},
	"halloween": {"o": Color(1, 0.5, 0.08), "g": Color(0.25, 0.5, 0.15), "k": Color(0.05, 0.04, 0.06),
		"w": Color(0.92, 0.92, 0.95), "K": Color(1, 0.8, 0.2), "R": Color(1, 0.15, 0.1)},
}
## Motifs de chaque saison, tirés au hasard sur les murs (Murals.paint).
const SETS := {
	"christmas": ["tree", "snowflake", "gift", "cane", "star"],
	"newyear": ["burst_a", "burst_b", "burst_c", "flute"],
	"easter": ["egg_zigzag", "egg_dots", "egg_stripes", "egg_two", "bunny", "chick"],
	"halloween": ["pumpkin", "bat", "ghost", "bat"],
}
## Motif -> [saison, rangées].
const MOTIFS := {
	"tree": ["christmas", [
		".......y.......", "......yyy......", ".......y.......", ".......g.......", "......ggg......", ".....ggrgg.....",
		"....ggggggg....", "......ggg......", ".....ggggg.....", "....ggbgggg....", "...ggggggggg...", ".....ggggg.....",
		"....gggggrg....", "...ggggggggg...", "..ggrggggggbg..", ".ggggggyggggggg", "......ttt......", "......ttt......"]],
	"snowflake": ["christmas", [
		"......w......", "...w..w..w...", "....w.w.w....", ".....www.....", ".w...w.w...w.", "..w.w...w.w..",
		"wwww..w..wwww", "..w.w...w.w..", ".w...w.w...w.", ".....www.....", "....w.w.w....", "...w..w..w...",
		"......w......"]],
	"gift": ["christmas", [
		"....y...y....", ".....y.y.....", "......y......", "rrrrrryrrrrrr", "rrrrrryrrrrrr", "yyyyyyyyyyyyy",
		"rrrrrryrrrrrr", "rrrrrryrrrrrr", "rrrrrryrrrrrr", "rrrrrryrrrrrr", "rrrrrryrrrrrr", "rrrrrryrrrrrr"]],
	"cane": ["christmas", [
		"...rrww...", "..ww..rr..", ".rr....ww.", ".w......r.", "........w.", "........r.", ".......ww.", ".......r..",
		"......rw..", "......w...", ".....rr...", ".....w....", "....wr....", "....r.....", "...ww.....", "...r......"]],
	"star": ["christmas", [
		".....y.....", ".....y.....", "....yyy....", "yyyyyyyyyyy", ".yyyyyyyyy.", "..yyyyyyy..", "...yyyyy...",
		"..yyy.yyy..", ".yy.....yy."]],
	"burst_a": ["newyear", [
		".......Y.......", "..y....y....y..", "...y...y...y...", "....y..o..y....", ".....y...y.....", "......o.o......",
		"Yyyoo..W..ooyyY", "......o.o......", ".....y...y.....", "....y..o..y....", "...y...y...y...", "..y....y....y..",
		".......Y......."]],
	"burst_b": ["newyear", [
		"......M......", "...m..m..m...", "....m.p.m....", ".M...ppp...M.", "..mm.p.p.mm..", "....p.W.p....",
		"Mmpp.W.W.ppmM", "....p.W.p....", "..mm.p.p.mm..", ".M...ppp...M.", "....m.p.m....", "...m..m..m...",
		"......M......"]],
	"burst_c": ["newyear", [
		".C...c...C.", "..c..c..c..", "...c.b.c...", "....bWb....", "cccbW.Wbccc", "....bWb....", "...c.b.c...",
		"..c..c..c..", ".C...c...C."]],
	"flute": ["newyear", [
		".y.....y.", "...Y.y...", ".y...Y...", ".ggggggg.", ".gyyyyyg.", ".gyyYyyg.", "..gyyyg..", "...gyg...",
		"....g....", "....g....", "....g....", "...ggg...", "..ggggg.."]],
	"egg_zigzag": ["easter", [
		"....pppp....", "...pppppp...", "..pppppppp..", "..pppppppp..", ".pppppppppp.", ".w.w.w.w.w.w", "w.w.w.w.w.w.",
		".pppppppppp.", "pppppppppppp", "pyyyyyyyyyyp", "pppppppppppp", ".pppppppppp.", "..pppppppp..", "...pppppp..."]],
	"egg_dots": ["easter", [
		"....mmmm....", "...mmmmmm...", "..mmmymmmm..", "..mmmmmmym..", ".mymmmmmmmm.", ".mmmmmymmmm.", "mmmymmmmmmym",
		"mmmmmmmmmmmm", "mmmmmmymmmmm", "mymmmmmmmymm", "mmmmmmmmmmmm", ".mmmymmmmmm.", "..mmmmmmym..", "...mmmmmm..."]],
	"egg_stripes": ["easter", [
		"....yyyy....", "...yyyyyy...", "..yyyyyyyy..", "..llllllll..", ".yyyyyyyyyy.", ".yyyyyyyyyy.", "pppppppppppp",
		"yyyyyyyyyyyy", "yyyyyyyyyyyy", "llllllllllll", "yyyyyyyyyyyy", ".yyyyyyyyyy.", "..pppppppp..", "...yyyyyy..."]],
	"egg_two": ["easter", [
		"....llll....", "...llllll...", "..llllllll..", "..llllllll..", ".llllllllll.", ".llllllllll.", "llllllllllll",
		"lwlwlwlwlwlw", "mmmmmmmmmmmm", "mmmmmmmmmmmm", "mmmmmmmmmmmm", ".mmmmmmmmmm.", "..mmmmmmmm..", "...mmmmmm..."]],
	"bunny": ["easter", [
		"..ww....ww..", "..wp....pw..", "..wp....pw..", "..wp....pw..", "..ww....ww..", "...ww..ww...", "..wwwwwwww..",
		".wwwwwwwwww.", ".wwkwwwwkww.", ".wwwwppwwww.", "..wwwwwwww..", "...wwwwww...", "..wwwwwwww..", ".wwwwwwwwwww",
		".wwwwwwwwwww", "..wwwwwwww.."]],
	"chick": ["easter", [
		"...yyyy...", "..yyyyyy..", "..yykyyyo.", "..yyyyyyoo", "...yyyy...", ".yyyyyyyy.", "yyyyyyyyyy", "yyyyyyyyyy",
		".yyyyyyyy.", "..yyyyyy..", "...o..o...", "..oo..oo.."]],
	"pumpkin": ["halloween", [
		"......gg......", ".......g......", "..oooooooooo..", ".oooooooooooo.", "oooooKooKKoooo", "oooKKKoooKKKoo",
		"oooooooooooooo", "ooooooKKoooooo", "oooKoooooooKo.", "ooooKKKKKKKooo", ".oooooKKKooooo", "..oooooooooo.."]],
	"bat": ["halloween", [
		"k..............k", "kk....k..k....kk", "kkk...kkkk...kkk", "kkkk..kkkk..kkkk", "kkkkkkkRkRkkkkkk",
		".kkkkkkkkkkkkkk.", "..kk.kkkkkk.kk..", ".......kk......."]],
	"ghost": ["halloween", [
		"...wwwww...", "..wwwwwww..", ".wwwwwwwww.", ".wwkwwwkww.", ".wwkwwwkww.", ".wwwwwwwww.", "wwwwwkwwwww",
		"wwwwkkkwwww", "wwwwwwwwwww", "wwwwwwwwwww", "wwwwwwwwwww", "ww.www.wwww", "w...w...ww."]],
	"web": ["halloween", [
		"wwwwwwwwwwwwwwww", "ww.....w.......w", "w.w....w......w.", "w..w...w.....w..", "w...wwwwwwwww...",
		"w....w.w...w....", "w.....ww..w.....", "wwwwwwwwww......", "w......w........", "w.....w.........",
		"w....w..........", "w...w...........", "w..w............", "w.w.............", "ww..............",
		"w..............."]],
}



## Couleur du pixel c d'un motif ; vrai : il luit.
static func color(motif: String, c: String) -> Color:
	var pal: Dictionary = PALETTES[MOTIFS[motif][0]]
	return pal.get(c, pal.get(c.to_lower(), Color.WHITE))


static func glows(c: String) -> bool:
	return c != c.to_lower()
