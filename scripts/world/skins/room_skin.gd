class_name RoomSkin
extends RefCounted
## Skin de la salle (Cosmetics, onglet « room ») : couleurs de l'écran du terminal, de la borne et du collecteur
## (SkinPalettes, CollectorSkins), béton propre du Néon (surfaces « neon_ »), décor de la saison ou du DLC sous un nœud
## « RoomSkin » du niveau.
## Seulement notre salle : ni les voisines, ni un étage de boss (il garde son ambiance), ni le 0 ; et la salle d'un
## joueur regardé (SpectateView), à ses skins (w.rival.look, Wire.LOOK). Tout ce qui luit (glow) est noté dans
## w.rig.decor : RoomLights l'éteint et le rallume avec la salle.

const NODE := "RoomSkin"
const EXTRA := "room_skin_extra"  # groupe de ce que le décor pose hors de son nœud (bonnets des caméras)


## Skin à montrer dans la salle en construction (w.level_floor, w.rival) : celui d'origine si elle n'en porte pas.
static func current(w: MineFloor) -> String:
	if w.rival.has("look"):
		return str(w.rival.look.get("room", Cosmetics.stock("room")))
	if not w.rival.is_empty() or Economy.is_boss(w.level_floor) or Economy.is_surface(w.level_floor):
		return Cosmetics.stock("room")
	return Cosmetics.worn("room")


## Préfixe des surfaces de la salle de l'étage f (RoomBuilder, FloorNumber) : « boss_ » (noire et propre), « neon_ »
## (claire et propre) ou rien.
static func prefix(w: MineFloor, f: int) -> String:
	if Economy.is_boss(f):
		return "boss_"
	if w.rival.has("look"):
		return "neon_" if current(w) == "neon" else ""
	return "neon_" if w.rival.is_empty() and Cosmetics.worn("room") == "neon" else ""


## Peinture et liseré de la borne.
static func kiosk(w: MineFloor) -> Array:
	return SkinPalettes.kiosk(current(w))


## Décor du skin de notre salle de demi-côté r, à l'étage f.
static func apply(w: MineFloor, f: int, r: float) -> void:
	if not w.rig.has("decor"):
		w.rig.decor = []
	var id := current(w)
	_lights(w, SkinPalettes.LIGHTS.get(id, 1.0))
	if id == Cosmetics.stock("room"):
		return
	var root := Node3D.new()
	root.name = NODE
	w.level.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.phase, f, id])
	match id:
		"christmas":
			ChristmasRoom.build(w, root, r, rng)
		"newyear":
			NewYearRoom.build(w, root, r, rng)
		"easter":
			EasterRoom.build(w, root, r, rng)
		"halloween":
			HalloweenRoom.build(w, root, r, rng)
		"neon":
			NeonRoom.build(w, root, r)


## Skin changé en direct (terminal, console) : surfaces, décor, collecteur, borne et terminal rhabillés sur place.
static func refresh(w: MineFloor) -> void:
	if not is_instance_valid(w.level) or Economy.is_surface(w.level_floor) or not w.rival.is_empty():
		return
	var f := w.level_floor
	var r := MineFloor.ROOM_HALF
	var old := w.level.get_node_or_null(NODE)
	if old:
		old.free()
	for n in w.get_tree().get_nodes_in_group(EXTRA):
		if w.level.is_ancestor_of(n):
			n.free()
	w.rig.decor = []  # le décor, le collecteur et leurs lampes se notent de nouveau en se reconstruisant
	_resurface(w, f)
	apply(w, f, r)
	if is_instance_valid(w.collector):
		w.collector.rebuild()
	if is_instance_valid(w.terminal):
		w.terminal.recolor()
		var colors := kiosk(w)
		for n in w.terminal.get_parent().find_children("*", "MeshInstance3D", true, false):
			if n.has_meta("skin_paint"):
				n.material_override = w.surface("iron", colors[0])
			elif n.has_meta("skin_trim"):
				n.material_override = trim(w)


## Matériau du liseré de la borne (sans lueur : il est juste sous les yeux).
static func trim(w: MineFloor) -> StandardMaterial3D:
	return w.material(kiosk(w)[1])


## Murs, sol, plafond et numéro d'étage de notre salle aux surfaces du skin, sans reconstruire.
static func _resurface(w: MineFloor, f: int) -> void:
	if Economy.is_boss(f):
		return
	var to := prefix(w, f)
	var swap := {}
	for kind in ["wall", "ceiling", "floor", "paint"]:
		var c := FloorNumber.tone(FloorNumber.GREY) if kind == "paint" else RoomBuilder.CONCRETE
		for from in ["", "neon_"]:
			swap[w.surface(from + kind, c)] = w.surface(to + kind, c)
	for c in w.level.get_children():
		for m in [c] + c.get_children():
			if m is MeshInstance3D and swap.has(m.material_override):
				m.material_override = swap[m.material_override]


## Éclairage de la salle (bandeaux, leurs lampes, projecteurs de la grille) à la fraction k de celui d'origine, noté la
## première fois dans w.rig.lux (RoomLights reprend ces valeurs comme les siennes).
static func _lights(w: MineFloor, k: float) -> void:
	var rig := w.rig
	if not rig.has("strip"):
		return
	if rig.has("show"):  # machine à sous (SlotShow) : la salle d'abord rendue à ses couleurs
		rig.show.stop()
	if not rig.has("lux"):
		rig.lux = {"strip": rig.strip.emission_energy_multiplier, "lights": rig.strip_lights.map(func(l): return l.light_energy),
			"spots": rig.get("grid_spots", []).map(func(l): return l.light_energy)}
	rig.strip.emission_energy_multiplier = rig.lux.strip * k
	for i in rig.strip_lights.size():
		rig.strip_lights[i].light_energy = rig.lux.lights[i] * k
	var spots: Array = rig.get("grid_spots", [])
	for i in spots.size():
		spots[i].light_energy = rig.lux.spots[i] * k


## Matériau qui luit, à nous (le cache de MineFloor.material est partagé) : RoomLights l'éteint avec la salle.
static func glow(w: MineFloor, c: Color, energy := 1.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = w.material(c, true).duplicate()
	m.emission_energy_multiplier *= energy
	m.emission_enabled = w.rig.get("decor_on", true)
	if not w.rig.has("decor"):
		w.rig.decor = []
	w.rig.decor.append(m)
	return m


## Lampe du décor : éteinte avec la salle.
static func lamp(w: MineFloor, l: Light3D) -> Light3D:
	l.light_cull_mask = MineFloor.ROOM_LIGHTS
	l.light_volumetric_fog_energy = 0.0
	l.visible = w.rig.get("decor_on", true)
	w.rig.decor.append(l)
	return l
