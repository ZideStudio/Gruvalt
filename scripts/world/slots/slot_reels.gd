class_name SlotReels
extends RefCounted
## Rouleaux de la machine à sous (caisse : SlotCabinet) : trois prismes à STOPS faces, côte à côte sur un tambour noir, qui
## dépassent de la façade derrière une vitre courbe de même axe ; elle ne fait qu'ajouter ses reflets (ceux des bandeaux du
## plafond, étirés par la courbe). Table des gains imprimée sur la façade. Symboles (SlotSymbol) et chiffres en pixel art,
## posés pixel par pixel dans leur texture : gros pixels carrés, aux bords francs (CRISP).

const STOPS := 12  # faces par rouleau
const STEP := TAU / STOPS
const RADIUS := 0.26
const WIDTH := 0.216
const PITCH := 0.22  # d'un rouleau au suivant : ils se frôlent
const CORE := 0.24  # rayon du tambour noir : entre deux rouleaux, on ne voit que lui, jamais leur revers
const GLASS := 0.3  # rayon de la vitre, autour du même axe
const CELL := Vector2i(32, 20)  # pixels d'une case des bandes, carrés sur le rouleau
const PAPER := Color(0.96, 0.93, 0.85)
const EDGE := Color(0.79, 0.74, 0.63)  # bords des bandes
const SHEET := Vector2i(198, 124)  # pixels de la table des gains, sur SlotCabinet.SHEET
const INK := Color(0.03, 0.03, 0.035)  # son fond
# Chiffres de la table : cinq lignes de trois bits, doublés à l'impression.
const DIGITS := {"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1],
	"5": [7, 4, 7, 1, 7], "6": [7, 4, 7, 5, 7], "7": [7, 1, 2, 2, 2], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7], "×": [0, 5, 2, 5, 0]}

const CRISP := """
shader_type spatial;

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float shade = 1.0;  // machine éteinte : assombrie
uniform float glow = 0.0;  // éclairage par derrière

void fragment() {
	// Aplats francs : seul le bord d'un pixel de l'image se fond, sur un pixel de l'écran ; ni escalier ni scintillement.
	vec2 size = vec2(textureSize(art, 0));
	vec2 t = UV * size;
	vec2 seam = floor(t + 0.5);
	vec2 uv = (seam + clamp((t - seam) / max(fwidth(t), vec2(1e-5)), -0.5, 0.5)) / size;
	vec3 c = textureGrad(art, uv, dFdx(UV), dFdy(UV)).rgb;
	ALBEDO = c * shade;
	EMISSION = c * glow;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
"""

const GLASS_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, shadows_disabled;  // n'ajoute que des reflets : les symboles restent nets

uniform vec3 roof;  // milieu du plafond, dans le monde
uniform vec3 strips;  // ses bandeaux : du milieu au premier, de l'un au suivant, demi-longueur (m) ; nul : aucun

void fragment() {
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float lamp = 0.0;
	if (strips.x > 0.0 && r.y > 0.01) {
		// Là où le rayon réfléchi touche le plafond : sur un bandeau, la vitre le montre.
		vec2 hit = (p + r * (roof.y - p.y) / r.y - roof).xz;
		float d = abs(hit.x) - strips.x;
		d -= max(round(d / strips.y), 0.0) * strips.y;
		lamp = (1.0 - smoothstep(0.15, 0.45, abs(d))) * step(max(abs(hit.x), abs(hit.y)), strips.z);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.85, 0.93, 1.0);
	ROUGHNESS = 0.08;
	ALPHA = clamp(0.02 + 0.3 * rim + 0.28 * lamp, 0.0, 1.0);  // léger : il ne doit pas voiler les symboles
}
"""

static var _glass: Shader
static var _crisp: Shader


static func build(m: SlotMachine, w: MineFloor) -> void:
	_drums(m, w)
	_pane(m, w)
	_paytable(m)


## Une seule texture pour les trois rouleaux (une colonne chacun).
static func _drums(m: SlotMachine, w: MineFloor) -> void:
	var img := Image.create_empty(CELL.x * 3, CELL.y * STOPS, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	for j in 3:
		for x in [0, CELL.x - 1]:
			img.fill_rect(Rect2i(j * CELL.x + x, 0, 1, img.get_height()), EDGE)
		for k in STOPS:
			_stamp(img, m.strips[j][k], Vector2i(j, k) * CELL, CELL)
	m.reel_mat = _print(img)
	for j in 3:
		var reel := MeshInstance3D.new()
		reel.mesh = _drum(j)
		reel.material_override = m.reel_mat
		reel.position = SlotCabinet.AXIS + Vector3((j - 1) * PITCH, 0, 0)
		m.add_child(reel)
		m.reels.append(reel)
	var tube := CylinderMesh.new()
	tube.top_radius = CORE
	tube.bottom_radius = CORE
	tube.height = SlotCabinet.CHEEK_X * 2 - SlotCabinet.CHEEK_W
	tube.radial_segments = 24
	tube.rings = 1
	var core := MeshInstance3D.new()
	core.mesh = tube
	core.material_override = w.material(Color(0.02, 0.02, 0.025))
	core.position = SlotCabinet.AXIS
	core.rotation.z = PI / 2
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(core)


## Symbole kind au milieu de la case (at, size) de img.
static func _stamp(img: Image, kind: String, at: Vector2i, size: Vector2i) -> void:
	var art := SlotSymbol.image(kind)
	img.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), at + (size - art.get_size()) / 2)


## Matériau de l'image imprimée, éclairée par derrière (SlotShow règle son éclat).
static func _print(img: Image) -> ShaderMaterial:
	if _crisp == null:
		_crisp = Shader.new()
		_crisp.code = CRISP
	img.generate_mipmaps()  # de loin, l'image reste calme
	var mat := ShaderMaterial.new()
	mat.shader = _crisp
	mat.set_shader_parameter("art", ImageTexture.create_from_image(img))
	return mat


## Prisme d'axe x : la face k regarde +z quand rotation.x = k × STEP ; son haut est la case k de la colonne j.
static func _drum(j: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STOPS:
		var a := k * STEP
		st.set_normal(Vector3(0, sin(a), cos(a)))
		var corners := []
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var e: float = a + c[1] * STEP / 2
			var pos := Vector3(c[0] * WIDTH / 2, RADIUS * sin(e), RADIUS * cos(e))
			corners.append([pos, Vector2((j + (c[0] + 1) / 2.0) / 3.0, (k + (1 - c[1]) / 2.0) / STOPS)])
		for i in [0, 2, 1, 0, 3, 2]:  # face avant vers l'extérieur (sens horaire)
			st.set_uv(corners[i][1])
			st.add_vertex(corners[i][0])
	return st.commit()


## Vitre courbe, d'une joue à l'autre ; ses bords rentrent un peu dans la façade. Le corps de la machine n'a que sa
## collision, trois pavés le long de la courbe : rien n'entre dans le caisson, les pépites roulent dessus.
static func _pane(m: SlotMachine, w: MineFloor) -> void:
	if _glass == null:
		_glass = Shader.new()
		_glass.code = GLASS_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _glass
	var lamps: Array = w.rig.get("strip_lights", []) if w.rival.is_empty() else []
	if not lamps.is_empty():  # la première lampe est sous l'un des deux bandeaux du milieu (RoomBuilder.strips)
		mat.set_shader_parameter("roof", w.level.global_position + Vector3.UP * MineFloor.HEIGHT)
		mat.set_shader_parameter("strips", Vector3(absf(lamps[0].position.x), RoomBuilder.STRIP_STEP, MineFloor.ROOM_HALF - 1.5))
	var half := SlotCabinet.half_arc(GLASS)
	var pane := MeshInstance3D.new()
	pane.mesh = Shapes.arc_strip(-GLASS, half + 0.05, SlotCabinet.CHEEK_X * 2 - SlotCabinet.CHEEK_W, 20)
	pane.material_override = mat
	pane.position = SlotCabinet.AXIS + Vector3(0, 0, GLASS)
	pane.rotation.z = PI / 2  # l'arc tourne autour de x, comme les rouleaux
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(pane)
	for k in [-1, 0, 1]:
		var a: float = k * half * 2.0 / 3.0
		var shape := BoxShape3D.new()
		shape.size = Vector3(SlotCabinet.CHEEK_X * 2 + SlotCabinet.CHEEK_W, 0.2, 0.04)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = SlotCabinet.AXIS + Vector3(0, sin(a), cos(a)) * (GLASS - 0.015)
		col.rotation.x = -a
		m.add_child(col)


## Table des gains éclairée par derrière, sur la façade : deux colonnes de combinaisons et leur multiplicateur, en rouge pour
## les gros lots.
static func _paytable(m: SlotMachine) -> void:
	var img := Image.create_empty(SHEET.x, SHEET.y, false, Image.FORMAT_RGBA8)
	img.fill(INK)
	var pays := SlotOdds.pays()
	for i in pays.size():
		var at := Vector2i(3 + (i % 2) * (SHEET.x / 2), 2 + (i / 2) * CELL.y)
		for k in 3:
			_stamp(img, pays[i][0][k], at + Vector2i(k * 21, 0), Vector2i(20, CELL.y))
		var jackpot := SlotOdds.tier(pays[i][1]) == SlotOdds.Tier.JACKPOT
		_number(img, "×%d" % pays[i][1], at + Vector2i(67, 5), SlotCabinet.RED if jackpot else UiKit.TEXT)
	m.sheet_mat = _print(img)
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SlotCabinet.SHEET
	sheet.mesh = quad
	sheet.material_override = m.sheet_mat
	sheet.position = Vector3(0, SlotCabinet.SHEET_Y, SlotCabinet.D + 0.004)
	m.add_child(sheet)


static func _number(img: Image, text: String, at: Vector2i, c: Color) -> void:
	for i in text.length():
		for y in 5:
			for x in 3:
				if DIGITS[text[i]][y] >> (2 - x) & 1:
					img.fill_rect(Rect2i(at + Vector2i(i * 7 + x * 2, y * 2), Vector2i(2, 2)), c)
