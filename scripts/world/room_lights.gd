class_name RoomLights
extends RefCounted
## Éclairage de notre salle, noté dans w.rig : bandeaux du plafond et leurs lampes (lampe d'ensemble comprise),
## balisage au sol et ses projecteurs, projecteurs de la grille (GridSpots). L'alerte du boss le colore (paint, sauf la
## grille : grid), un événement l'éteint (power) ou n'en laisse que le plafond, atténué (ceiling). Les couleurs d'origine
## sont celles du moment de sa création : un événement pendant un boss rallume aux couleurs du boss.

const OFF := Color(0.1, 0.1, 0.11)  # bandeau ou marque au sol éteints

var w: MineFloor
var _base := {}  # couleurs d'origine


func _init(world: MineFloor) -> void:
	w = world
	var rig := w.rig
	if rig.has("strip"):
		_base.strip = rig.strip.emission
		_base.strip_energy = rig.strip.emission_energy_multiplier
		_base.strip_lights = rig.strip_lights.map(func(l): return l.light_color)
		_base.strip_energies = rig.strip_lights.map(func(l): return l.light_energy)
	for key in ["cross", "disc", "halo"]:
		if rig.has(key):
			_base[key] = rig[key].albedo_color
	if rig.has("spots") and not rig.spots.is_empty():
		_base.spots = rig.spots[0].light_color
	if rig.has("grid_spots"):
		_base.grid = rig.grid_spots.map(func(l): return l.light_color)
		_base.grid_energies = rig.grid_spots.map(func(l): return l.light_energy)
		_base.lens = rig.grid_lens.emission


## Tout d'une seule couleur ; null : les couleurs d'origine.
func paint(c: Variant) -> void:
	var rig := w.rig
	if rig.has("strip"):
		var sc: Color = _base.strip if c == null else c
		rig.strip.albedo_color = sc
		rig.strip.emission = sc
		for k in rig.strip_lights.size():
			rig.strip_lights[k].light_color = _base.strip_lights[k] if c == null else c
	for key in ["cross", "disc"]:
		if rig.has(key):
			var mc: Color = _base[key] if c == null else c
			rig[key].albedo_color = mc
			rig[key].emission = mc
	if rig.has("halo"):
		rig.halo.albedo_color = _base.halo if c == null else c
	for s in rig.get("spots", []):
		s.light_color = _base.spots if c == null else c


## Éteint tout (les lampes cachées ne comptent plus dans l'éclairage), ou rallume aux couleurs d'origine.
func power(on: bool) -> void:
	var rig := w.rig
	if on:
		paint(null)
	if rig.has("strip"):
		rig.strip.emission_energy_multiplier = _base.strip_energy if on else 0.0
		if not on:
			rig.strip.albedo_color = OFF
		for k in rig.strip_lights.size():
			rig.strip_lights[k].visible = on
			rig.strip_lights[k].light_energy = _base.strip_energies[k]
	for key in ["cross", "disc"]:
		if rig.has(key) and not on:
			rig[key].albedo_color = OFF
			rig[key].emission = Color.BLACK
	if rig.has("halo") and not on:
		rig.halo.albedo_color = Color(_base.halo, 0.0)
	for s in rig.get("spots", []):
		s.visible = on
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


## Bandeaux du plafond et leurs lampes seuls, à leur couleur, à la fraction k de leur intensité.
func dim(k: float) -> void:
	if w.rig.has("strip"):
		ceiling(_base.strip, k)


## Bandeaux du plafond et leurs lampes seuls, d'une couleur, à la fraction k de leur intensité.
func ceiling(c: Color, k: float) -> void:
	var rig := w.rig
	if not rig.has("strip"):
		return
	rig.strip.albedo_color = c
	rig.strip.emission = c
	rig.strip.emission_energy_multiplier = _base.strip_energy * k
	for i in rig.strip_lights.size():
		var l: OmniLight3D = rig.strip_lights[i]
		l.visible = true
		l.light_color = c
		l.light_energy = _base.strip_energies[i] * k
