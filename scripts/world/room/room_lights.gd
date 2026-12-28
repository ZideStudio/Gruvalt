class_name RoomLights
extends RefCounted
## Éclairage de notre salle, noté dans w.rig : bandeaux du plafond et leurs lampes (lampe d'ensemble comprise),
## croix du balisage au sol, projecteurs de la grille (GridSpots), ce qui luit dans le décor du skin (decor : RoomSkin). L'alerte du boss le colore (paint, sauf la
## grille : grid), une épreuve l'éteint (power) ou n'en laisse que le plafond, atténué (ceiling) ; une nouvelle partie
## la relance par à-coups (ignite ; un boss, à ses couleurs), un gros gain à la machine à sous lui donne toutes les couleurs
## (rainbow, puis reset). Les couleurs d'origine sont celles du moment de sa création : une épreuve pendant un boss
## rallume aux couleurs du boss ; un spectacle de la machine à sous en cours (w.rig.show : SlotShow) s'arrête d'abord.

const OFF := Color(0.1, 0.1, 0.11)  # bandeau ou marque au sol éteints
const FLICKER := 1.2  # allumage : quelques bandeaux grésillent (s)
const DARK := 0.5  # puis tout s'éteint (s)
const RIPPLE := 0.45  # puis tous s'allument en cascade (s)

var w: MineFloor
var _base := {}  # couleurs d'origine
var _split := []  # bandeaux pris un par un, le temps de rainbow
var _rest := []  # rangs des lampes qui ne sont sous aucun bandeau (éclairage d'ensemble)


func _init(world: MineFloor) -> void:
	w = world
	var rig := w.rig
	if rig.has("show"):
		rig.show.stop()
	if rig.has("strip"):
		_base.strip = rig.strip.emission
		_base.strip_energy = rig.strip.emission_energy_multiplier
		_base.strip_lights = rig.strip_lights.map(func(l): return l.light_color)
		_base.strip_energies = rig.strip_lights.map(func(l): return l.light_energy)
	if rig.has("cross"):
		_base.cross = rig.cross.albedo_color
	if rig.has("grid_spots"):
		_base.grid = rig.grid_spots.map(func(l): return l.light_color)
		_base.grid_energies = rig.grid_spots.map(func(l): return l.light_energy)
		_base.lens = rig.grid_lens.emission


## Teinte vive de rang x (0 à 1, puis on recommence).
static func hue(x: float) -> Color:
	return Color.from_hsv(fposmod(x, 1.0), 0.9, 1.0)


## Tout d'une seule couleur ; null : les couleurs d'origine.
func paint(c: Variant) -> void:
	var rig := w.rig
	if rig.has("strip"):
		var sc: Color = _base.strip if c == null else c
		rig.strip.albedo_color = sc
		rig.strip.emission = sc
		for k in rig.strip_lights.size():
			rig.strip_lights[k].light_color = _base.strip_lights[k] if c == null else c
	marks(c)


## Croix du balisage au sol d'une couleur ; null : celle d'origine.
func marks(c: Variant) -> void:
	if w.rig.has("cross"):
		var mc: Color = _base.cross if c == null else c
		w.rig.cross.albedo_color = mc
		w.rig.cross.emission = mc


## Éteint tout (les lampes cachées ne comptent plus dans l'éclairage), ou rallume aux couleurs d'origine.
func power(on: bool) -> void:
	var rig := w.rig
	rig.decor_on = on
	for d in rig.get("decor", []):
		if not is_instance_valid(d):
			continue
		if d is Light3D:
			d.visible = on
		else:
			d.emission_enabled = on
	if on:
		paint(null)
	if rig.has("strip"):
		rig.strip.emission_energy_multiplier = _base.strip_energy if on else 0.0
		if not on:
			rig.strip.albedo_color = OFF
		for k in rig.strip_lights.size():
			rig.strip_lights[k].visible = on
			rig.strip_lights[k].light_energy = _base.strip_energies[k]
	if rig.has("cross") and not on:
		rig.cross.albedo_color = OFF
		rig.cross.emission = Color.BLACK
	if rig.has("grid_spots"):
		grid(null)
		for l in rig.grid_spots:
			l.visible = on
		rig.grid_lens.emission_enabled = on
		rig.grid_lens.albedo_color = rig.grid_lens.emission if on else OFF


## Projecteurs de la grille d'une couleur, à la fraction k de leur intensité ; null : comme à l'origine.
func grid(c: Variant, k := 1.0) -> void:
	var rig := w.rig
	if not rig.has("grid_spots"):
		return
	for i in rig.grid_spots.size():
		var l: SpotLight3D = rig.grid_spots[i]
		l.light_color = _base.grid[i] if c == null else c
		l.light_energy = _base.grid_energies[i] * (1.0 if c == null else k)
	var lc: Color = _base.lens if c == null else c * k
	rig.grid_lens.emission = lc
	rig.grid_lens.albedo_color = lc


## Bandeaux du plafond et leurs lampes seuls, à leur couleur, à la fraction k de leur intensité ; from : les couleurs
## et l'intensité d'origine de ces lumières-là (celles du boss, avant qu'il ne teinte la salle).
func dim(k: float, from: RoomLights = null) -> void:
	if w.rig.has("strip"):
		ceiling((from if from else self)._base.strip, k, from)


## Bandeaux du plafond et leurs lampes seuls, d'une couleur, à la fraction k de leur intensité (celle d'origine de from).
func ceiling(c: Color, k: float, from: RoomLights = null) -> void:
	var base: Dictionary = (from if from else self)._base
	var rig := w.rig
	if not rig.has("strip"):
		return
	rig.strip.albedo_color = c
	rig.strip.emission = c
	rig.strip.emission_energy_multiplier = base.strip_energy * k
	for i in rig.strip_lights.size():
		var l: OmniLight3D = rig.strip_lights[i]
		l.visible = true
		l.light_color = c
		l.light_energy = base.strip_energies[i] * k


## Toutes les couleurs à la fois : chaque bandeau, l'éclairage d'ensemble, la grille et le balisage ont leur teinte,
## décalée de turn (hue), à la fraction k de leur intensité ; jusqu'à reset.
func rainbow(turn: float, k: float) -> void:
	if not w.rig.has("strip"):
		return
	if _split.is_empty():
		_split = _strips()
		var under := []
		for g in _split:
			under.append_array(g.lamps)
		_rest = range(w.rig.strip_lights.size()).filter(func(i: int) -> bool: return not w.rig.strip_lights[i] in under)
	for i in _split.size():
		_strip(_split[i], hue(turn + float(i) / _split.size()), k)
	for i in _rest:
		w.rig.strip_lights[i].light_color = hue(turn + 0.5)
		w.rig.strip_lights[i].light_energy = _base.strip_energies[i] * k
	grid(hue(turn + 0.25), k)
	marks(hue(turn + 0.75))


## Fin de ceiling, dim ou rainbow : couleurs et intensités d'origine (le décor du skin, lui, n'a pas bougé).
func reset() -> void:
	_join(_split)
	_split = []
	dim(1.0)
	paint(null)
	grid(null)


## Bandeaux du plafond pris un par un : maillage, copie du matériau commun, lampes et leurs intensités d'origine.
func _strips() -> Array:
	var groups := []
	for c in w.level.get_children():
		if c is MeshInstance3D and c.material_override == w.rig.strip:
			var g := {"mesh": c, "mat": w.rig.strip.duplicate(), "lamps": [], "energies": []}
			c.material_override = g.mat
			groups.append(g)
	for i in w.rig.strip_lights.size():
		var l: OmniLight3D = w.rig.strip_lights[i]
		for g in groups:
			if absf(l.position.x - g.mesh.position.x) < 0.05:
				g.lamps.append(l)
				g.energies.append(_base.strip_energies[i])
	return groups


## Rend aux bandeaux leur matériau commun.
func _join(groups: Array) -> void:
	for g in groups:
		if is_instance_valid(g.mesh):
			g.mesh.material_override = w.rig.strip


## Un bandeau (_strips) d'une couleur, à la fraction k de son intensité (0 : éteint).
func _strip(g: Dictionary, c: Color, k: float) -> void:
	g.mat.emission_energy_multiplier = _base.strip_energy * k
	g.mat.albedo_color = OFF.lerp(c, minf(k, 1.0))
	g.mat.emission = c
	for i in g.lamps.size():
		g.lamps[i].light_color = c
		g.lamps[i].visible = k > 0.0
		g.lamps[i].light_energy = g.energies[i] * k


## Allumage d'une salle éteinte (power(false)), comme un vieux circuit qu'on relance : deux ou trois bandeaux au hasard
## grésillent, puis s'éteignent ; un temps noir ; tous s'allument en cascade, chacun après un dernier raté ; balisage,
## projecteurs et éclairage d'ensemble à la fin. Chaque bandeau a sa copie de matériau le temps de l'allumage. host :
## nœud qui porte l'animation (elle meurt avec lui) ; done : appelé une fois tout allumé ; tint : couleur des bandeaux
## et du balisage (null : celles d'origine).
func ignite(host: Node, done: Callable, tint: Variant = null) -> void:
	if not w.rig.has("strip"):
		_lit(tint)
		done.call()
		return
	var rng := w.rng
	var groups := _strips()
	for g in groups:
		g.keys = []  # ses états datés
	var order := range(groups.size())
	order.shuffle()
	for i in order.slice(0, rng.randi_range(2, 3)):  # les premiers grésillent, faiblement, par à-coups
		var t := rng.randf_range(0.05, 0.3)
		while t < FLICKER:
			groups[i].keys.append([t, rng.randf_range(0.3, 1.0)])
			t += rng.randf_range(0.03, 0.14)
			groups[i].keys.append([t, 0.0])
			t += rng.randf_range(0.05, 0.35)
	for g in groups:
		var at := FLICKER + DARK + rng.randf() * RIPPLE
		g.keys.append_array([[at, 1.0], [at + rng.randf_range(0.04, 0.08), 0.0], [at + rng.randf_range(0.11, 0.17), 1.0]])
	var total := FLICKER + DARK + RIPPLE + 0.25
	var tw := host.create_tween()
	tw.tween_method(_ignite.bind(groups, _base.strip if tint == null else tint), 0.0, total, total)
	tw.tween_callback(_ignited.bind(groups, done, tint))


## État des bandeaux à l'instant t de l'allumage : le dernier état daté passé (0 : éteint, 1 : à pleine puissance).
func _ignite(t: float, groups: Array, c: Color) -> void:
	for g in groups:
		var k := 0.0
		for key in g.keys:
			if key[0] <= t:
				k = key[1]
		_strip(g, c, k)


func _ignited(groups: Array, done: Callable, tint: Variant) -> void:
	_join(groups)
	_lit(tint)
	done.call()


func _lit(tint: Variant) -> void:
	power(true)
	if tint != null:
		paint(tint)
