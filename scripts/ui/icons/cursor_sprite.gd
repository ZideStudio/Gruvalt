class_name CursorSprite
extends RefCounted
## Pioche du curseur en vrai sprite pixel (MenuCursor) : les pièces du dessin (HANDLE, HILT, EYE, HEAD, anneaux du
## skin) rasterisées une fois, déjà penchées (TILT) et à l'échelle finale, pour des pixels nets au repos. Reflet sur le
## dessus du fer, ombre dessous, liseré clair sur le manche, contour noir d'un pixel autour de la silhouette.
## Origine du sprite : la pointe du bec (TIP), à placer sur la souris.

const MARGIN := 2  ## pixels autour de la silhouette (contour)
const SHINE := 0.38  ## dessus du fer
const SHADE := 0.32  ## dessous du fer
const WOOD_SHINE := 0.18


## Texture et position de la pointe dans la texture : [ImageTexture, Vector2].
static func build(head: Color, skin: Dictionary, scale: float) -> Array:
	var parts := _parts(head, skin)
	var to := Transform2D(MenuCursor.TILT, Vector2.ONE * scale, 0.0, Vector2.ZERO) * Transform2D(0.0, -MenuCursor.TIP)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for part in parts:
		for p: Vector2 in part[0]:
			lo = lo.min(to * p)
			hi = hi.max(to * p)
	var origin := (-lo).floor() + Vector2.ONE * MARGIN
	var w := int(ceil(hi.x - lo.x)) + MARGIN * 2 + 1
	var h := int(ceil(hi.y - lo.y)) + MARGIN * 2 + 1
	var back := to.affine_inverse()
	var ids := PackedInt32Array()
	ids.resize(w * h)
	ids.fill(-1)
	for y in h:
		for x in w:
			var p := back * (Vector2(x, y) + Vector2(0.5, 0.5) - origin)
			for i in range(parts.size() - 1, -1, -1):  # la dernière pièce passe devant
				if Geometry2D.is_point_in_polygon(p, parts[i][0]):
					ids[y * w + x] = i
					break
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var i := ids[y * w + x]
			if i >= 0:
				img.set_pixel(x, y, _shade(parts, ids, w, h, x, y, i))
			elif _edge(ids, w, h, x, y):
				img.set_pixel(x, y, Color.BLACK)
	return [ImageTexture.create_from_image(img), origin]


## Pièces dans l'ordre du dessin : [points, couleur, genre] ; genre : "head", "wood" ou "" (sans reflet).
static func _parts(head: Color, skin: Dictionary) -> Array:
	var wood: Color = skin.get("handle", MenuCursor.WOOD)
	var out := [[_rect(MenuCursor.HANDLE), wood, "wood"]]
	if skin.has("ring"):
		for y in [6.0, 11.0]:
			var r := Rect2(MenuCursor.HANDLE.position.x - 0.3, y, MenuCursor.HANDLE.size.x + 0.6, 1.4)
			out.append([_rect(r), skin.ring, ""])
	out.append([_rect(MenuCursor.HILT), skin.get("hilt", MenuCursor.WOOD.darkened(MenuCursor.HILT_SHADE)), "wood"])
	out.append([PackedVector2Array(MenuCursor.HEAD), head, "head"])
	out.append([_rect(MenuCursor.EYE), skin.get("eye", head.darkened(MenuCursor.EYE_SHADE)), ""])
	return out


static func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## Couleur d'un pixel de la pièce i : reflet au bord haut du fer, ombre au bord bas ; liseré clair à gauche du bois.
static func _shade(parts: Array, ids: PackedInt32Array, w: int, h: int, x: int, y: int, i: int) -> Color:
	var c: Color = parts[i][1]
	match parts[i][2]:
		"head":
			if _id(ids, w, h, x, y - 1) != i:
				return c.lightened(SHINE)
			if _id(ids, w, h, x, y + 1) != i:
				return c.darkened(SHADE)
		"wood":
			if _id(ids, w, h, x - 1, y) != i:
				return c.lightened(WOOD_SHINE)
	return c


static func _id(ids: PackedInt32Array, w: int, h: int, x: int, y: int) -> int:
	return ids[y * w + x] if x >= 0 and y >= 0 and x < w and y < h else -1


## Pixel vide qui touche la silhouette (quatre voisins) : contour.
static func _edge(ids: PackedInt32Array, w: int, h: int, x: int, y: int) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _id(ids, w, h, x + d.x, y + d.y) >= 0:
			return true
	return false
