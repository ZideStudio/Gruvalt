class_name SlotSymbol
extends RefCounted
## Symboles de la machine à sous en pixel art, dessinés pixel par pixel (MAPS, INKS) et cernés de noir : aplats francs, ni
## lissage ni dégradé. Un signe de la carte est un pixel des bandes des rouleaux et de la table des gains (SlotReels).
## "cherry", "bell", "heart", "diamond", "seven", et les plaques "bar", "bar2", "bar3" ; "" : rien.

const INKS := {
	"k": Color(0.08, 0.05, 0.06), "w": Color(1, 1, 1),
	"r": Color(0.9, 0.1, 0.12), "R": Color(0.6, 0.03, 0.1), "p": Color(1.0, 0.62, 0.58),
	"m": Color(0.96, 0.2, 0.46), "M": Color(0.68, 0.07, 0.33), "q": Color(1.0, 0.76, 0.84),
	"g": Color(0.32, 0.72, 0.2), "G": Color(0.13, 0.47, 0.13), "h": Color(0.64, 0.9, 0.36),
	"y": Color(0.99, 0.76, 0.14), "Y": Color(0.8, 0.46, 0.05), "l": Color(1.0, 0.95, 0.62),
	"c": Color(0.55, 0.88, 1.0), "b": Color(0.16, 0.56, 0.95), "B": Color(0.08, 0.31, 0.76),
}
const MAPS := {
	"cherry": [
		".............kkkk.",
		"...........kkhgggk",
		".........kGkghhggk",
		"........kGkGkgggk.",
		"........kGkGkkkk..",
		".......kGk.kGk....",
		"......kGk..kGk....",
		".....kGk...kGk....",
		"....kGk.....kGk...",
		"..kkkGk.....kGk...",
		".krrrrrk...kkGkk..",
		"krpprrrrk.krrrrrk.",
		"krpprrrrkkrpprrrrk",
		"krrrrrrrkkrpprrrrk",
		"krrrrrrRkkrrrrrrrk",
		"krrrrrRRkkrrrrrrRk",
		".kRRRRRk.krrrrrRRk",
		"..kkkkk...kRRRRRk.",
		"...........kkkkk..",
	],
	"bell": [
		".......kkk.......",
		"......kylYk......",
		"......kyyYk......",
		".....kkyyYkk.....",
		"....kyyyyyyYk....",
		"...kylyyyyyYYk...",
		"...kylyyyyyYYk...",
		"...kylyyyyyYYk...",
		"...kylyyyyyYYk...",
		"...kylyyyyyYYk...",
		"..kyylyyyyyyYYk..",
		"..kylyyyyyyyYYk..",
		".kyylyyyyyyyyYYk.",
		"kyylyyyyyyyyyyYYk",
		"kkkkkkkkkkkkkkkkk",
		"kYYYYYYYYYYYYYYYk",
		"kkkkkkylYYYkkkkkk",
		".....kyyYYYk.....",
		"......kkkkk......",
	],
	"heart": [
		"..kkkkk...kkkkk..",
		".kmmmmmk.kmmmmmk.",
		"kmmqqmmmkmmmmmmMk",
		"kmqqmmmmmmmmmmmMk",
		"kmqmmmmmmmmmmmmMk",
		"kmmmmmmmmmmmmmmMk",
		"kmmmmmmmmmmmmmmMk",
		"kmmmmmmmmmmmmmMMk",
		".kmmmmmmmmmmmMMk.",
		"..kmmmmmmmmmMMk..",
		"...kmmmmmmmMMk...",
		"....kmmmmmMMk....",
		".....kmmmMMk.....",
		"......kmMMk......",
		".......kMk.......",
		"........k........",
	],
	"diamond": [
		"....kkkkkkkkkkk....",
		"...kwwcccccccbbk...",
		"..kwwccwccccbccbk..",
		".kwwccwccccccbccbk.",
		"kwwccwccccccccbccbk",
		"kkkkkkkkkkkkkkkkkkk",
		"kccccbbbbbbbbbBBBBk",
		".kccccbbbbbbbBBBBk.",
		"..kccccbbbbbBBBBk..",
		"...kccccbbbBBBBk...",
		"....kcccbbbBBBk....",
		".....kcccbBBBk.....",
		"......kccbBBk......",
		".......kcbBk.......",
		"........kbk........",
		".........k.........",
	],
	"seven": [
		"kkkkkkkkkkkkkkkkk",
		"krrrrrrrrrrrrrrRk",
		"krpppppppppppprRk",
		"krrrrrrrrrrrrrrRk",
		"krrrrrrrrrrrrrrRk",
		"krrRkkkkkkrrrrrRk",
		"krRk.....krrrrRk.",
		"kkkk....krrrrrRk.",
		"........krrrrRk..",
		".......krrrrrRk..",
		".......krrrrRk...",
		"......krrrrrRk...",
		"......krrrrRk....",
		".....krrrrrRk....",
		".....krrrrrRk....",
		".....krrrrrRk....",
		".....krrrrrRk....",
		".....kRRRRRRk....",
		".....kkkkkkkk....",
	],
}
# Plaques « BAR » empilées : leur nombre, leur hauteur, les teintes du haut, du milieu et du bas, celle des lettres.
const PLATES := {"bar": [1, 13, "l", "y", "Y", "k"], "bar2": [2, 9, "c", "b", "B", "w"], "bar3": [3, 7, "r", "r", "r", "w"]}
const PLATE_W := 20
const WORDS := {  # « BAR », selon la hauteur de ses lettres
	5: ["###...##..###.", "#..#.#..#.#..#", "###..####.###.", "#..#.#..#.#..#", "###..#..#.#..#"],
	7: ["###...##..###.", "#..#.#..#.#..#", "#..#.#..#.#..#", "###..####.###.", "#..#.#..#.#.#.", "#..#.#..#.#..#", "###..#..#.#..#"],
}

static var _made := {}


## Image du symbole kind, à fond transparent.
static func image(kind: String) -> Image:
	if not _made.has(kind):
		_made[kind] = _paint(_plates(PLATES[kind]) if PLATES.has(kind) else MAPS.get(kind, ["."]))
	return _made[kind]


static func _paint(map: Array) -> Image:
	var img := Image.create_empty(map[0].length(), map.size(), false, Image.FORMAT_RGBA8)
	for y in map.size():
		for x in map[y].length():
			if INKS.has(map[y][x]):
				img.set_pixel(x, y, INKS[map[y][x]])
	return img


## Carte d'une pile de plaques : chacune partage son cerne avec la suivante ; coins extérieurs rognés.
static func _plates(p: Array) -> Array:
	var word: Array = WORDS[7 if p[1] > 9 else 5]
	var pad: int = (p[1] - word.size()) / 2
	var edge := "k".repeat(PLATE_W)
	var map := [edge]
	for i in p[0]:
		for y in range(1, p[1] - 1):
			var row: String = "k" + String(p[2] if y == 1 else p[4] if y == p[1] - 2 else p[3]).repeat(PLATE_W - 2) + "k"
			if y >= pad and y < pad + word.size():
				for x in PLATE_W - 6:
					if word[y - pad][x] == "#":
						row[x + 3] = p[5]
			map.append(row)
		map.append(edge)
	map[0] = "." + edge.substr(2) + "."
	map[-1] = map[0]
	return map
