class_name ColorsTrial
extends RoomTrial
## « Placez-vous sur la couleur » : le sol s'allume par carrés de 2 × 2 dalles (1 m), aux couleurs d'un motif tiré au
## hasard (lignes, colonnes, croix, damier, spirale, losanges, carrés emboîtés) ; le fond du grand écran prend l'une
## d'elles, son nom en dessous : si possible, aucune case de cette couleur à moins de `away` mètres du joueur. Y rester
## `hold` secondes, ou s'y trouver à la fin du décompte (time) : manche gagnée, la suivante s'enchaîne aussitôt (motif et
## couleur nouveaux) ; `rounds` manches gagnées : épreuve réussie, une seule perdue : échec. Dalles et fond de l'écran
## rendus pareil (sans brume, même gain que le grand écran) : la couleur au sol est celle de l'écran.
## En épreuve commune synchrone (share.synced) : mêmes motifs et couleurs pour tous, tirés sans regarder le joueur ; la
## manche dure son décompte pour tous (tenue hold s : validée, l'écran le dit ; ou sur la couleur à la fin), et la
## suivante part à la fin du décompte : tout le monde court vers la même couleur au même instant.

## Couleurs franches de luminosités différentes, que les daltoniens distinguent (palette d'Okabe et Ito).
const COLORS := [Color("f0e442"), Color("0072b2"), Color("d55e00"), Color("cc79a7")]
const NAMES := ["COLOR_YELLOW", "COLOR_BLUE", "COLOR_ORANGE", "COLOR_PINK"]
const TILE := 0.5  # dalle du carrelage du sol (motif de la surface « floor »)
const GAP := 0.05  # joint sombre entre deux dalles allumées
const LIFT := 0.012  # au-dessus du sol et de son balisage
const FEET := 0.4  # au-delà de cette hauteur, le joueur n'est plus sur le sol (saut, bloc)
const TRIES := 40  # motifs essayés pour éloigner la couleur du joueur
## Dalles qui luisent comme le grand écran (ScreenUI : non éclairé, sans brume, Board.GAIN) ; couleurs passées en linéaire.
const SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float gain = 1.0;
void fragment() {
	ALBEDO = COLOR.rgb * gain;
}
"""

static var _shader: Shader

var target := -1
var rounds := 1
var finished := 0  # manches gagnées
var left := 0.0
var held := 0.0  # temps passé sur la bonne couleur, d'affilée (s)
var room := 0.0  # demi-côté de la salle
var _shape := 0  # motif tiré au hasard (rank)
var _band := 2.0  # largeur des bandes du motif (m)
var _order := [0, 1, 2, 3]
var _center := Vector2.ZERO
var _second := -1
var _mm: MultiMesh  # dalles allumées, repeintes à chaque manche
var _passed := false  # synchrone : manche validée, on attend la fin du décompte
var _react := 0.0  # temps mis à valider chaque manche, additionnés (classement)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "colors"
	dim = 0.0  # les dalles allumées luisent seules dans le noir


func begin() -> void:
	room = MineFloor.ROOM_HALF
	rounds = maxi(int(value("rounds")), 1)
	_build()
	_deal()


## Nouvelle manche : motif, couleur, décompte ; la musique reprend au début si elle finirait pendant la manche.
func _deal() -> void:
	_pick()
	left = value("time")
	held = 0.0
	_passed = false
	_second = -1
	_paint()
	if finished > 0:
		w.music.replay(left)


## Motif et couleur tirés pour qu'aucune case de cette couleur ne soit à moins de `away` mètres du joueur, si possible.
func _pick() -> void:
	if share.synced:  # le même tirage chez tous : sans regarder le joueur
		_pattern()
		target = share.any(range(COLORS.size()).filter(func(c): return c != target))
		return
	var me := to_local(w.player.global_position)
	var near := []
	for attempt in TRIES:
		_pattern()
		near = _near(Vector2(me.x, me.z), value("away"))
		if near.size() < COLORS.size():
			break
	var free := range(COLORS.size()).filter(func(c): return not c in near)
	var fresh := free.filter(func(c): return c != target)  # pas deux fois la même couleur de suite, si possible
	target = share.any(fresh) if not fresh.is_empty() else share.any(free) if not free.is_empty() \
		else share.rng.randi() % COLORS.size()


## Couleurs des cases de la salle que touche le disque de rayon r autour du point p (sol : x et z).
func _near(p: Vector2, r: float) -> Array:
	var seen := []
	for i in range(floori(p.x - r), ceili(p.x + r)):
		for j in range(floori(p.y - r), ceili(p.y + r)):
			var cell := Vector2(i + 0.5, j + 0.5)
			var edge := Vector2(clampf(p.x, i, i + 1), clampf(p.y, j, j + 1))  # point de la case le plus proche de p
			if absf(cell.x) < room and absf(cell.y) < room and edge.distance_to(p) <= r:
				var c := color_at(cell)
				if not c in seen:
					seen.append(c)
	return seen


## Motif tiré au hasard : bandes de 2 à 4 m, centre un peu décalé, couleurs dans un ordre quelconque.
func _pattern() -> void:
	_shape = share.rng.randi() % 7
	_band = float(share.rng.randi_range(2, 4))
	share.mix(_order)
	_center = Vector2(share.rng.randi_range(-4, 4), share.rng.randi_range(-4, 4))


## Rang dans la suite des couleurs du point p (m, depuis le centre du motif).
func rank(p: Vector2) -> int:
	var b := _band
	match _shape:
		0:
			return floori(p.y / b)  # lignes
		1:
			return floori(p.x / b)  # colonnes
		2:
			return floori(minf(absf(p.x), absf(p.y)) / b)  # croix emboîtées
		3:
			return posmod(floori(p.x / (b + 1)), 2) + 2 * posmod(floori(p.y / (b + 1)), 2)  # grand damier
		4:
			return floori(atan2(p.y, p.x) / TAU * 4.0 + p.length() / b)  # spirale
		5:
			return floori((absf(p.x) + absf(p.y)) / b)  # losanges
	return floori(maxf(absf(p.x), absf(p.y)) / b)  # carrés emboîtés


## Couleur du carré de 1 m (2 × 2 dalles) sous le point p du sol (coordonnées de l'étage, x et z).
func color_at(p: Vector2) -> int:
	var cell := p.floor() + Vector2(0.5, 0.5)
	return _order[posmod(rank(cell - _center), COLORS.size())]


## Synchrone : validée une fois tenue hold s, la manche ne finit qu'avec son décompte, pour tous.
func _lockstep(on: bool) -> void:
	if not _passed and held >= value("hold"):
		_passed = true
		_react += value("time") - left
		w.sfx.ui("step", -14.0)
	if left > 0.0:
		return
	if not (_passed or on):
		end(false)
		return
	if not _passed:
		_react += value("time")
	finished += 1
	if finished >= rounds:
		end(true)
	else:
		_deal()


## Classement (TrialScore) : réussie, le temps moyen pour valider une manche ; ratée, les manches réussies, puis ce temps.
func result() -> Vector2:
	var avg := _react / maxf(finished, 1.0)
	return Vector2(avg, 0.0) if won else Vector2(finished, avg)


## Une dalle allumée par dalle du carrelage, dans un seul MultiMesh, sans éclairage : elles luisent dans le noir.
func _build() -> void:
	var n := floori(room / TILE)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (TILE - GAP)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = plane
	_mm.instance_count = 4 * n * n
	var k := 0
	for a in range(-n, n):
		for c in range(-n, n):
			_mm.set_instance_transform(k, Transform3D(Basis(), Vector3((a + 0.5) * TILE, LIFT, (c + 0.5) * TILE)))
			k += 1
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("gain", Board.GAIN)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Couleurs des dalles d'après le motif en cours (même ordre que _build).
func _paint() -> void:
	var n := floori(room / TILE)
	var k := 0
	for a in range(-n, n):
		for c in range(-n, n):
			_mm.set_instance_color(k, COLORS[color_at(Vector2(a + 0.5, c + 0.5) * TILE)].srgb_to_linear())
			k += 1


## Le joueur a les pieds sur la bonne couleur.
func _on_target() -> bool:
	var p := to_local(w.player.global_position)
	return p.y < FEET and absf(p.x) < room and absf(p.z) < room and color_at(Vector2(p.x, p.z)) == target


func play(delta: float) -> void:
	left -= delta
	var on := _on_target()
	held = held + delta if on else 0.0
	var bg: Color = COLORS[target]
	var fg := Color.BLACK if bg.get_luminance() > 0.5 else WHITE
	var sub := tr("TRIAL_COLORS_DONE") if _passed else tr("TRIAL_HOLD") if on else tr("TRIAL_COLORS") % tr(NAMES[target])
	screen(str(ceili(maxf(left, 0.0))), bg, fg, false, "%s  ·  %d/%d" % [sub, finished + 1, rounds])
	if ceili(left) != _second:
		_second = ceili(left)
		BoardAlert.pulse(w.board)
	if share.synced:
		_lockstep(on)
	elif held >= value("hold") or (left <= 0.0 and on):
		_react += value("time") - maxf(left, 0.0)
		finished += 1
		if finished >= rounds:
			end(true)
		else:
			w.sfx.ui("step", -14.0)
			_deal()
	elif left <= 0.0:
		end(false)
