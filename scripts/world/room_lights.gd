class_name RoomLights
extends RefCounted
## Éclairage de notre salle, noté dans w.rig : bandeaux du plafond et leurs lampes (lampe d'ensemble comprise),
## balisage au sol et ses projecteurs. L'alerte du boss le colore (paint), un événement l'éteint (power) ou n'en laisse
## que le plafond, atténué (ceiling).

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
