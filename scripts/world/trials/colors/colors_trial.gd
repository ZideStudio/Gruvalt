class_name ColorsTrial
extends RoomTrial
## « Placez-vous sur la couleur » : le sol s'allume par carrés de 2 × 2 dalles (1 m), aux couleurs d'un motif tiré au
## hasard (lignes, colonnes, croix, damier, spirale, losanges, carrés emboîtés) ; le fond du grand écran prend l'une
## d'elles, son nom en dessous. Les manches s'enchaînent sans noir ni replacement : motif et couleur sont tirés d'après
## la place du joueur, le carré le plus proche de la couleur entre `away` et `far` mètres de lui (_pick). Y rester `hold`
## secondes, ou s'y trouver à la fin du décompte (time) : manche gagnée, la suivante suit ; `rounds` manches passées :
## épreuve réussie ; `misses` manches ratées sont pardonnées, la suivante perd. `colors` couleurs, selon le niveau.
## Dalles et fond de l'écran rendus pareil (sans brume, même gain que le grand écran) : la couleur au sol est celle de
## l'écran.
## En épreuve commune synchrone (share.synced) : chacun son motif et sa couleur, d'après sa place (hasard local, pas la
## graine) ; seul le rythme est commun : la manche dure son décompte pour tous (tenue hold s : validée, l'écran le dit ;
## ou sur la couleur à la fin), la suivante part au même instant, et l'on se voit tout du long.

## Couleurs franches de luminosités différentes, que les daltoniens distinguent (palette d'Okabe et Ito, blanc et vert
## foncé ajoutés : pas plus proches des autres que le bleu du rose, en vision normale comme daltonienne) ; les premières
## seulement aux niveaux bas.
const COLORS := [Color("f0e442"), Color("0072b2"), Color("d55e00"), Color("cc79a7"), Color("ffffff"), Color("004c36")]
const NAMES := ["COLOR_YELLOW", "COLOR_BLUE", "COLOR_ORANGE", "COLOR_PINK", "COLOR_WHITE", "COLOR_GREEN"]
const TILE := 0.5  # dalle du carrelage du sol (motif de la surface « floor »)
const GAP := 0.05  # joint sombre entre deux dalles allumées
const LIFT := 0.012  # au-dessus du sol et de son balisage
const FEET := 0.4  # au-delà de cette hauteur, le joueur n'est plus sur le sol (saut, bloc)
const TRIES := 40  # motifs essayés pour qu'une couleur soit à bonne distance du joueur
const OOPS := 0.7  # « RATÉ ! » d'une manche pardonnée, au début de la suivante (s)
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
var finished := 0  # manches passées
var missed := 0  # dont ratées, et pardonnées (misses)
var left := 0.0
var held := 0.0  # temps passé sur la bonne couleur, d'affilée (s)
var room := 0.0  # demi-côté de la salle
var _shape := 0  # motif tiré au hasard (rank)
var _band := 2.0  # largeur des bandes du motif (m)
var _order := []  # couleurs de l'épreuve, dans l'ordre du motif
var _center := Vector2.ZERO
var _second := -1
var _mm: MultiMesh  # dalles allumées, repeintes à chaque manche
var _mmi: MultiMeshInstance3D
var _oops := 0.0  # reste de « RATÉ ! » (s)
var _passed := false  # synchrone : manche validée, on attend la fin du décompte
var _react := 0.0  # temps mis à valider chaque manche, additionnés (classement)


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "colors"
	dim = 0.0  # les dalles allumées luisent seules dans le noir


func begin() -> void:
	room = MineFloor.ROOM_HALF
	rounds = maxi(int(value("rounds")), 1)
	_order = range(clampi(int(value("colors")), 2, COLORS.size()))
	_build()
	_deal()


## Nouvelle manche, aussitôt : motif et couleur d'après la place du joueur ; la musique reprend au début si elle
## finirait pendant la manche.
func _deal() -> void:
	var p := to_local(w.player.global_position)
	_pick(Vector2(p.x, p.z))
	left = value("time")
	held = 0.0
	_passed = false
	_second = -1
	_paint()
	if finished > 0:
		w.music.replay(left)


## Motif et couleur tirés pour que le carré le plus proche de cette couleur soit entre away et far mètres du joueur me.
## Faute de mieux après TRIES motifs, le plus près de cet intervalle, jamais la couleur sous ses pieds.
func _pick(me: Vector2) -> void:
	var away := value("away")
	var far := value("far")
	var best := -INF
	var keep := []  # motif du meilleur choix : [_shape, _band, _order, _center, couleur]
	for attempt in TRIES:
		_pattern()
		var near := _near(me, far)
		var good := _order.filter(func(c: int) -> bool: return near[c] >= away and near[c] <= far)
		if not good.is_empty():
			target = good[w.rng.randi() % good.size()]
			return
		for c: int in _order:
			var gap: float = near[c] if near[c] <= far else -1.0  # trop loin, ou absente de la salle : en dernier
			if gap != 0.0 and gap > best:
				best = gap
				keep = [_shape, _band, _order.duplicate(), _center, c]
	if not keep.is_empty():
		_shape = keep[0]
		_band = keep[1]
		_order = keep[2]
		_center = keep[3]
		target = keep[4]


## Distance du point p (sol : x et z) au carré le plus proche de chaque couleur, cherché jusqu'à r mètres (INF : aucun).
func _near(p: Vector2, r: float) -> Array:
	var out := []
	out.resize(COLORS.size())
	out.fill(INF)
	for i in range(maxi(floori(p.x - r), floori(-room)), mini(ceili(p.x + r), ceili(room))):
		for j in range(maxi(floori(p.y - r), floori(-room)), mini(ceili(p.y + r), ceili(room))):
			var c := color_at(Vector2(i + 0.5, j + 0.5))
			var edge := Vector2(clampf(p.x, i, i + 1), clampf(p.y, j, j + 1))  # point de la case le plus proche de p
			out[c] = minf(out[c], edge.distance_to(p))
	return out


## Motif tiré au hasard : bandes de 2 à 4 m, centre un peu décalé, couleurs dans un ordre quelconque.
func _pattern() -> void:
	_shape = w.rng.randi() % 7
	_band = float(w.rng.randi_range(2, 4))
	_order.shuffle()
	_center = Vector2(w.rng.randi_range(-4, 4), w.rng.randi_range(-4, 4))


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
			return floori(p.x / (b + 3.0)) + 2 * floori(p.y / (b + 3.0))  # grand damier : larges cases, sinon tout est près
		4:
			return floori(atan2(p.y, p.x) / TAU * _order.size() + p.length() / b)  # spirale
		5:
			return floori((absf(p.x) + absf(p.y)) / (b * sqrt(2.0)))  # losanges, bandes de b mètres
	return floori(maxf(absf(p.x), absf(p.y)) / b)  # carrés emboîtés


## Couleur du carré de 1 m (2 × 2 dalles) sous le point p du sol (coordonnées de l'étage, x et z).
func color_at(p: Vector2) -> int:
	var cell := p.floor() + Vector2(0.5, 0.5)
	return _order[posmod(rank(cell - _center), _order.size())]


## Synchrone : validée une fois tenue hold s, la manche ne finit qu'avec son décompte, pour tous.
func _lockstep(on: bool) -> void:
	if not _passed and held >= value("hold"):
		_passed = true
		_react += value("time") - left
		w.sfx.ui("step", -14.0)
	if left > 0.0:
		return
	if not (_passed or on) and not _forgiven() and fail():
		return
	if not _passed:
		_react += value("time")
	_done()


## Manche passée (gagnée, ou ratée et pardonnée) : la suivante, ou la fin.
func _done() -> void:
	finished += 1
	if finished >= rounds:
		end(true)
	else:
		_deal()


## Manche ratée, encore pardonnée (misses) ? L'écran et un son le disent.
func _forgiven() -> bool:
	if failed or missed >= int(value("misses")):
		return false
	missed += 1
	_oops = OOPS
	w.sfx.ui("error", -4.0)
	return true


## Classement (TrialScore) : réussie, le temps moyen pour valider une manche ; ratée, les manches réussies, puis ce temps.
func result() -> Vector2:
	var avg := _react / maxf(finished, 1.0)
	return Vector2(avg, 0.0) if won else Vector2(finished - missed, avg)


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
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)


## Couleurs des dalles d'après le motif en cours (même ordre que _build) ; un calcul par carré, pas par dalle : la
## manche change en plein jeu.
func _paint() -> void:
	var n := floori(room / TILE)
	var m := ceili(room)
	var inks := COLORS.map(func(c: Color) -> Color: return c.srgb_to_linear())
	var cells := []
	for i in range(-m, m):
		for j in range(-m, m):
			cells.append(inks[color_at(Vector2(i + 0.5, j + 0.5))])
	var k := 0
	for a in range(-n, n):
		var row := (floori(a * TILE) + m) * 2 * m + m
		for c in range(-n, n):
			_mm.set_instance_color(k, cells[row + floori(c * TILE)])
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
	_oops -= delta
	if _oops > 0.0:
		screen(tr("TRIAL_COLORS_MISS"), SCREEN_RED, WHITE, false, tr("TRIAL_COLORS_LAST") if missed >= int(value("misses")) else "")
	else:
		screen(str(ceili(maxf(left, 0.0))), bg, fg, false, "%s  ·  %d/%d" % [sub, finished + 1, rounds])
	if ceili(left) != _second:
		_second = ceili(left)
		BoardAlert.pulse(w.board)
	if share.synced:
		_lockstep(on)
	elif held >= value("hold") or (left <= 0.0 and on):
		_react += value("time") - maxf(left, 0.0)
		w.sfx.ui("step", -14.0)
		_done()
	elif left <= 0.0:
		if _forgiven():
			_react += value("time")
			_done()
		else:
			end(false)
