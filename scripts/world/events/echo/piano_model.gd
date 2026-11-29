class_name PianoModel
extends Node3D
## Piano à queue géant d'Écho : caisse laquée à l'éclisse courbe, cadre doré sous le couvercle levé sur sa béquille,
## trois pieds, pédalier, « GRUVALT » sur le pupitre, et deux octaves de touches surdimensionnées (do4 à do6), clavier
## incliné vers le joueur. Chaque touche est un corps statique (visée de Player.pointer) qui porte la méta « piano_key »
## (numéro MIDI) ; jouée, elle s'enfonce et se cerne de couleur (coque inversée). Tombe de l'extracteur en grandissant,
## y remonte en rapetissant. Origine au sol, au centre ; le clavier regarde -z (l'ascenseur).

const SIZE := 0.6  # tout le piano à cette échelle : le clavier tient dans la vue sans tourner la tête
const WHITE := 0.38  # pas d'une touche blanche (m, avant SIZE)
const GAP := 0.03  # jour entre deux blanches
const WHITE_LEN := 1.15
const WHITE_H := 0.24
const BLACK_W := 0.23
const BLACK_LEN := 0.72
const BLACK_H := 0.26
const BLACK_UP := 0.15  # dessus des noires au-dessus des blanches
const KEY_Y := 1.6  # dessus des blanches, à l'avant (avant SIZE : ~0,95 m, à hauteur de mains comme un vrai piano)
const TILT := 0.14  # clavier incliné vers le joueur (rad)
const FRONT := -3.6  # avant du clavier (z)
const BODY := 8.1  # largeur de la caisse : les touches, plus petites, laissent de larges joues de part et d'autre
const RIM := Vector2(1.25, 1.95)  # bas et haut de la caisse (y) : de longs pieds dessous
const LENGTH := 5.4  # caisse, de l'arrière du clavier à la queue
const LID := 0.22  # ouverture du couvercle (rad) : le grand écran, derrière, reste visible au-dessus
const DIP := 0.12  # course d'une touche enfoncée : bien visible
const OUTLINE := 0.035  # épaisseur du contour d'une touche
const GLOW_RIM := 0.05  # contour d'une touche jouée par le piano (démo) : plus épais,
const GLOW := 1.3  # et un peu lumineux, sans éblouir
const WHITE_KEYS := [0, 2, 4, 5, 7, 9, 11]
const BLACK_KEYS := [1, 3, 6, 8, 10]

static var _shader: Shader
static var _rims := {}  # couleur -> matériau du contour

var w: MineFloor
var keys := {}  # numéro MIDI -> corps statique de la touche
var _rest := {}  # numéro MIDI -> position de repos
var _lit := {}  # numéro MIDI -> contour imposé (touche jouée)
var _moves := {}  # numéro MIDI -> tween en cours
var _hover := -1
var _fall: Tween  # chute en cours


## Contour de couleur c (coque inversée, plus épaisse que celle du survol ordinaire : les touches sont grandes) ; glow :
## plus épais et un peu lumineux, la touche ressort sans changer de couleur.
static func rim(c: Color, glow := false) -> ShaderMaterial:
	var key := c.to_html() + ("*" if glow else "")
	if not _rims.has(key):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\nuniform vec3 tint;\nuniform float grow;\n" \
				+ "void vertex() { VERTEX += NORMAL * grow; }\nvoid fragment() { ALBEDO = tint; }\n"
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b) * (GLOW if glow else 1.0))
		m.set_shader_parameter("grow", GLOW_RIM if glow else OUTLINE)
		_rims[key] = m
	return _rims[key]


func build(world: MineFloor) -> void:
	w = world
	var lacquer := w.material(Color(0.05, 0.05, 0.06))
	var gold := w.material(Color(0.86, 0.66, 0.24))
	var span := 15 * WHITE
	var width := BODY
	_keyboard(span, width, lacquer)
	var z0 := FRONT + WHITE_LEN * cos(TILT) + 0.02  # avant de la caisse, juste derrière les touches
	var outline := PackedVector2Array([Vector2(-width / 2.0, z0), Vector2(width / 2.0, z0)])
	for i in range(1, 11):
		var u := i / 10.0
		outline.append(Vector2(width / 2.0 - width * 0.58 * smoothstep(0.18, 1.0, u), z0 + LENGTH * 0.92 * u))
	for p in [Vector2(-0.2, 0.985), Vector2(-0.34, 1.0), Vector2(-0.45, 0.975), Vector2(-0.5, 0.92)]:
		outline.append(Vector2(width * p.x, z0 + LENGTH * p.y))
	outline = _flip(outline)  # face au clavier, le joueur regarde vers +z : sa gauche est en +x, côté basses et flanc droit
	_mesh(self, _prism(outline, RIM.x, RIM.y), Vector3.ZERO, lacquer)
	var inner := PackedVector2Array()  # cadre doré, en retrait du bord, vu sous le couvercle
	for p in outline:
		inner.append(Vector2(p.x * 0.9, z0 + (p.y - z0) * 0.92 + 0.15))
	_mesh(self, _prism(inner, RIM.y, RIM.y + 0.02), Vector3.ZERO, gold)
	var body := StaticBody3D.new()  # la caisse arrête le joueur (la queue, plus étroite, compte pour un pavé)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, RIM.y - RIM.x, LENGTH)
	col.shape = shape
	col.position = Vector3(0.0, (RIM.x + RIM.y) / 2.0, z0 + LENGTH / 2.0)
	body.add_child(col)
	add_child(body)
	var hinge := Node3D.new()  # couvercle charnière côté basses (flanc droit), levé côté aigus, comme un vrai
	hinge.position = Vector3(width / 2.0, RIM.y + 0.02, 0.0)
	hinge.rotation.z = -LID
	add_child(hinge)
	var shifted := PackedVector2Array()
	for p in outline:
		shifted.append(Vector2(p.x - width / 2.0, p.y))
	_mesh(hinge, _prism(shifted, 0.0, 0.06), Vector3.ZERO, lacquer)
	var reach := width * 0.85  # béquille : du bord de la caisse au dessous du couvercle
	var rise := reach * sin(LID)
	w.box(self, Vector3(0.07, rise, 0.07), Vector3(width / 2.0 - reach * cos(LID), RIM.y + rise / 2.0, z0 + 1.6), gold)
	var desk := w.box(self, Vector3(width * 0.42, 0.55, 0.07), Vector3(0.0, RIM.y + 0.3, z0 + 0.35), lacquer)
	desk.rotation.x = 0.25  # penché vers l'arrière
	var brand := Label3D.new()
	brand.text = "GRUVALT"
	brand.font = UiKit.TITLE_FONT
	brand.font_size = 96
	brand.pixel_size = 0.004
	brand.modulate = Color(0.9, 0.72, 0.3)
	brand.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	brand.position = Vector3(0.0, 0.0, -0.045)
	brand.rotation.y = PI  # lisible depuis le clavier
	desk.add_child(brand)
	for leg in [Vector2(-width / 2.0 + 0.45, z0 + 0.35), Vector2(width / 2.0 - 0.45, z0 + 0.35), Vector2(width * 0.3, z0 + LENGTH * 0.88)]:
		w.box(self, Vector3(0.38, RIM.x, 0.38), Vector3(leg.x, RIM.x / 2.0, leg.y), lacquer)
	w.box(self, Vector3(0.55, RIM.x - 0.12, 0.12), Vector3(0.0, (RIM.x - 0.12) / 2.0, z0 + 0.1), lacquer)  # lyre
	for i in 3:
		w.box(self, Vector3(0.12, 0.04, 0.3), Vector3((i - 1) * 0.18, 0.1, z0 - 0.1), gold)  # pédales


## Le clavier, incliné : son origine au bord avant du dessus des blanches, les touches filent vers +z.
func _keyboard(span: float, width: float, lacquer: Material) -> void:
	var deck := Node3D.new()
	deck.position = Vector3(0.0, KEY_Y, FRONT)
	deck.rotation.x = -TILT
	add_child(deck)
	var ivory := w.material(Color(0.93, 0.91, 0.86))
	var ebony := w.material(Color(0.07, 0.07, 0.08))
	for m in range(PianoScore.LOW, PianoScore.HIGH + 1):
		var pc := m % 12
		var octave := (m - PianoScore.LOW) / 12
		var key: StaticBody3D
		if pc in BLACK_KEYS:  # graves à gauche du joueur (en +x : il regarde vers +z)
			var x := -(octave * 7 + WHITE_KEYS.find(pc - 1) - 7 + 0.5) * WHITE
			key = w.box(deck, Vector3(BLACK_W, BLACK_H, BLACK_LEN), Vector3(x, BLACK_UP - BLACK_H / 2.0, WHITE_LEN - BLACK_LEN / 2.0), ebony)
		else:
			var x := -(octave * 7 + WHITE_KEYS.find(pc) - 7) * WHITE
			key = w.box(deck, Vector3(WHITE - GAP, WHITE_H, WHITE_LEN), Vector3(x, -WHITE_H / 2.0, WHITE_LEN / 2.0), ivory)
		key.set_meta("piano_key", m)
		keys[m] = key
		_rest[m] = key.position
	w.box(deck, Vector3(width, 0.36, WHITE_LEN + 0.15), Vector3(0.0, -WHITE_H - 0.18, WHITE_LEN / 2.0 + 0.05), lacquer)
	var cheek := (width - span) / 2.0
	for s in [-1.0, 1.0]:
		w.box(deck, Vector3(cheek, 0.5, WHITE_LEN + 0.15), Vector3(s * (span + cheek) / 2.0, -0.05, WHITE_LEN / 2.0 + 0.05), lacquer)


## Touche m enfoncée pendant sec (s), cernée de c tant qu'elle n'est pas remontée ; glow (démo) : contour plus épais et
## un peu lumineux, sans changer la couleur de la touche.
func strike(m: int, c: Color, sec := 0.25, glow := false) -> void:
	if not keys.has(m):
		return
	var key: StaticBody3D = keys[m]
	if _moves.has(m):
		(_moves[m] as Tween).kill()
	_lit[m] = rim(c, glow)
	_overlay(m)
	var t := key.create_tween()
	t.tween_property(key, "position", _rest[m] + Vector3.DOWN * DIP, 0.04)
	t.tween_interval(maxf(sec - 0.1, 0.02))
	t.tween_property(key, "position", _rest[m], 0.06)
	t.tween_callback(_release.bind(m))
	_moves[m] = t


func _release(m: int) -> void:
	_lit.erase(m)
	_moves.erase(m)
	_overlay(m)


## Touche visée par le joueur (-1 : aucune) : contour blanc, sauf si elle est déjà cernée par la partie.
func hover(m: int) -> void:
	if m == _hover:
		return
	var old := _hover
	_hover = m
	_overlay(old)
	_overlay(m)


func _overlay(m: int) -> void:
	if not keys.has(m):
		return
	var mi := keys[m].get_child(0) as MeshInstance3D
	mi.material_overlay = _lit.get(m, rim(Color.WHITE) if m == _hover else null)


## Position de la touche m dans le monde (d'où sonne sa note).
func at(m: int) -> Vector3:
	return keys[m].global_position if keys.has(m) else global_position


## Tombe de l'extracteur en grandissant, s'écrase un peu en touchant le sol ; landed est appelé une fois posé.
func drop(landed: Callable) -> void:
	position.y = Extractor.MOUTH_Y
	scale = Vector3.ONE * 0.2 * SIZE
	w.extractor.spit()
	var t := create_tween()
	_fall = t
	t.tween_interval(Extractor.OPEN)
	t.tween_property(self, "position:y", 0.0, Extractor.FALL).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "scale", Vector3.ONE * SIZE, Extractor.FALL * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(landed)
	t.tween_property(self, "scale", Vector3(1.05, 0.9, 1.05) * SIZE, 0.07)
	t.tween_property(self, "scale", Vector3.ONE * SIZE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Remonte dans l'extracteur en rapetissant.
func retreat() -> void:
	if _fall:
		_fall.kill()
	w.extractor.spit(1.2)
	var t := create_tween()
	t.tween_interval(Extractor.OPEN)
	t.tween_property(self, "position:y", Extractor.MOUTH_Y, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(self, "scale", Vector3.ONE * 0.15 * SIZE, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(hide)


## Contour retourné de gauche à droite, parcouru à l'envers pour garder l'orientation des faces.
static func _flip(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(poly.size() - 1, -1, -1):
		out.append(Vector2(-poly[i].x, poly[i].y))
	return out


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


## Prisme droit d'un contour (x, z) entre les hauteurs y0 et y1 : dessus, dessous, flancs à facettes.
static func _prism(outline: PackedVector2Array, y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	for k in range(0, tris.size(), 3):
		var a := outline[tris[k]]
		var b := outline[tris[k + 1]]
		var c := outline[tris[k + 2]]
		_tri(st, Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(c.x, y1, c.y), Vector3.UP)
		_tri(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(c.x, y0, c.y), Vector3.DOWN)
	var out := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0  # sens du contour : où est l'extérieur (sinon flancs tournés vers dedans, masqués : caisse creuse)
	var n := outline.size()
	for i in n:
		var p := outline[i]
		var q := outline[(i + 1) % n]
		var side := Vector3(q.y - p.y, 0.0, p.x - q.x).normalized() * out
		var p0 := Vector3(p.x, y0, p.y)
		var q0 := Vector3(q.x, y0, q.y)
		var p1 := Vector3(p.x, y1, p.y)
		var q1 := Vector3(q.x, y1, q.y)
		_tri(st, p0, p1, q1, side)
		_tri(st, p0, q1, q0, side)
	return st.commit()


## Triangle tourné vers n (face avant : sens horaire vu de face, comme le veut Godot).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var s := b
		b = c
		c = s
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)
