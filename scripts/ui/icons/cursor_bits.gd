class_name CursorBits
extends RefCounted
## Particules du curseur (MenuCursor) : petits carrés à vitesse, gravité et frottement, qui tournent puis rapetissent
## et s'effacent en fin de vie ; tous dessinés par le curseur, au-dessus du menu (pas un nœud chacun). Éclats d'un
## coup (burst), texte cassé (pieces : ses blocs de pixels qui partent de leur place ; shatter, sans instantané du
## texte : éclats projetés vers le haut et sur les côtés, quelques pixels noirs du contour ; dust : poussière pâle qui
## flotte et traîne), étoile d'impact (star).

const GRAVITY := 460.0  ## px/s²
const MAX := 900  ## au-delà, les plus vieilles cèdent la place
const STAR_LIFE := 0.14

class Bit:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var size := 2.0
	var color := Color.WHITE
	var rot := 0.0
	var spin := 0.0
	var life := 1.0
	var age := 0.0
	var gravity := 1.0  # part de GRAVITY (négative : flotte)
	var drag := 0.0  # freinage (1/s)


var _bits: Array[Bit] = []
var _stars: Array[Vector3] = []  # x, y, âge


func clear() -> void:
	_bits.clear()
	_stars.clear()


func burst(at: Vector2, color: Color, count: int, speed: float) -> void:
	for i in count:
		var v := Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05)) * speed * randf_range(0.5, 1.4)
		_add(at, v, randf_range(1.5, 3.2), color.darkened(randf() * 0.35), randf_range(0.35, 0.6))


## Texte cassé : count éclats sur toute la surface r, plus une poussière d'un tiers.
func shatter(r: Rect2, color: Color, count: int) -> void:
	var mid := r.get_center()
	for i in count:
		var at := r.position + Vector2(randf() * r.size.x, randf() * r.size.y)
		var v := Vector2((at.x - mid.x) * 1.4 + randf_range(-70, 70), randf_range(-190, -50))
		var c := Color.BLACK if randf() < 0.14 else (color.lightened(0.25) if randf() < 0.2 else color.darkened(randf() * 0.4))
		var b := _add(at, v, randf_range(1.5, 3.8), c, randf_range(0.7, 1.25))
		b.drag = 0.6
	dust(r, color, count / 3)


## Morceaux d'un texte qui casse ([position, couleur], BreakPieces) : chacun part de sa place, chassé loin du point
## frappé et vers le haut, plus vite à mesure (force : de 0 à 1) ; carrés de size, qui tournent peu.
func pieces(list: Array, hit: Vector2, size: float, force: float) -> void:
	for p in list:
		var at: Vector2 = p[0]
		var away := (at - hit).normalized() * randf_range(30.0, 110.0) * (0.5 + force)
		var v := away + Vector2(randf_range(-25.0, 25.0), randf_range(-170.0, -40.0) * (0.4 + 0.6 * force))
		var b := _add(at, v, size * randf_range(0.85, 1.1), p[1], randf_range(0.5, 0.95) + 0.3 * force)
		b.spin *= 0.4
		b.drag = 0.8


## Poussière pâle sur la surface r, qui flotte et traîne.
func dust(r: Rect2, color: Color, count: int) -> void:
	for i in count:
		var at := r.position + Vector2(randf() * r.size.x, randf() * r.size.y)
		var dust := color.lightened(0.45)
		dust.a = 0.5
		var b := _add(at, Vector2(randf_range(-30, 30), randf_range(-50, -15)), randf_range(2.0, 4.5), dust, randf_range(1.0, 1.6))
		b.gravity = -0.03
		b.drag = 2.2
		b.spin *= 0.3


## Petite étoile en pixels à l'impact : quatre rayons qui jaillissent et s'éteignent.
func star(at: Vector2) -> void:
	_stars.append(Vector3(at.x, at.y, 0.0))


func _add(at: Vector2, v: Vector2, size: float, c: Color, life: float) -> Bit:
	var b := Bit.new()
	b.pos = at
	b.vel = v
	b.size = size
	b.color = c
	b.life = life
	b.rot = randf() * TAU
	b.spin = randf_range(-14.0, 14.0)
	if _bits.size() >= MAX:
		_bits.remove_at(0)
	_bits.append(b)
	return b


func update(dt: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b.age += dt
		if b.age >= b.life:
			_bits.remove_at(i)
			continue
		b.vel.y += GRAVITY * b.gravity * dt
		b.vel *= maxf(0.0, 1.0 - b.drag * dt)
		b.pos += b.vel * dt
		b.rot += b.spin * dt
	for i in range(_stars.size() - 1, -1, -1):
		_stars[i].z += dt
		if _stars[i].z > STAR_LIFE:
			_stars.remove_at(i)


func draw(ci: CanvasItem) -> void:
	for b in _bits:
		var t := b.age / b.life
		var c := b.color
		c.a *= 1.0 - smoothstep(0.55, 1.0, t)
		var s := b.size * lerpf(1.0, 0.35, smoothstep(0.6, 1.0, t))
		ci.draw_set_transform(b.pos, b.rot)
		ci.draw_rect(Rect2(-s / 2, -s / 2, s, s), c)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	for st in _stars:
		var k := st.z / STAR_LIFE
		var c := Color(1, 0.95, 0.75, 1.0 - k)
		var o := Vector2(st.x, st.y).round()
		var near := 3.0 + 5.0 * k
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			ci.draw_rect(Rect2(o + d * near - Vector2.ONE, Vector2(2, 2) + d.abs() * 3.0 * (1.0 - k)), c)
