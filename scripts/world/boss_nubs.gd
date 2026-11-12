class_name BossNubs
extends Node3D
## Pépites du bloc du boss (BossBlock), dans son repère (origine au centre de sa base). Des noires partout, décor d'un
## seul MultiMesh ; sur chaque face de côté, `nubs` emplacements (balance.json : bosses) répartis sur toute la largeur,
## à hauteur de pioche (ni trop bas, ni trop haut). Une face en jeu : ses pépites rougissent et clignotent entre rouge
## et rouge clair lumineux ; un coup de pioche en casse une, dans une zone de frappe HIT fois plus grande qu'elle
## (calque Player.TARGETS, que rien ne heurte). Les deux côtés en jeu : le premier touché est choisi, l'autre repasse
## au noir. Un nouveau tour (BossEvent, rounds) fait revenir toutes les pépites rouges cassées.
## Phase 2 (single) : une seule pépite rouge allumée par face en jeu ; cassée, une autre de la face s'allume (les deux
## côtés en jeu : une sur chacun, jusqu'au choix). Pépites dorées (gold par face) : ternes, à moitié enfoncées, aux
## endroits malcommodes (tout en bas ou tout en haut, près des arêtes), frappables à tout moment ; cassées, elles
## rendent du temps au décompte (golden), et ne reviennent pas.

signal cleared  ## plus aucune pépite rouge sur la face en jeu
signal golden  ## une pépite dorée cassée

const SIZE := 0.24  # côté d'une pépite (m)
const HIT := 1.5  # zone de frappe, en côtés de pépite
const LOW := 0.6  # hauteurs des pépites rouges (m) : à portée de pioche sans se baisser ni sauter
const HIGH := 2.4
const EDGE := 0.35  # écart des pépites rouges aux arêtes du bloc (m)
const SPECKS := 48  # pépites noires par face de côté d'un bloc de SPECK_SIDE (le dessus en a moitié moins)
const SPECK_SIDE := 4.5  # plus grand, il en a d'autant plus : la densité reste la même
const ROOM := 0.4  # rayon laissé libre autour d'un emplacement rouge (m)
const BLINK := 0.7  # période du clignotement (s)
const RED := Color(0.8, 0.04, 0.03)
const GLOW := Color(1.0, 0.5, 0.45)  # rouge clair, lumineux
const BLACK := Color(0.035, 0.035, 0.04)
const GOLD := Color(0.62, 0.45, 0.1)  # éclats d'une pépite dorée
const GOLD_LOW := Vector2(0.12, 0.3)  # hauteurs des pépites dorées : tout en bas (s'accroupir)…
const GOLD_HIGH := 0.55  # … ou à cette distance du haut du bloc (sauter), au moins à GOLD_TOP du sol
const GOLD_TOP := 2.7
## Faces de côté : devant (face à l'ascenseur), les deux côtés, derrière (face au grand écran).
const NORMALS := [Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]
const FRONT := 0
const BACK := 3

var w: MineFloor
var half := 0.0  # demi-côté du bloc
var slots := [[], [], [], []]  # par face : {pos, face, alive, mesh, hit}
var live: Array[int] = []  # faces en jeu
var chosen := 1  # côté choisi (1 ou 2) : le premier touché quand les deux sont en jeu
var single := false  # une seule pépite rouge allumée à la fois par face (phase 2)
var gold := 0  # pépites dorées par face
var gold_mat: ShaderMaterial
var red_mat := StandardMaterial3D.new()  # partagé par les pépites rouges, qui clignotent ensemble
var specks := MultiMeshInstance3D.new()
var _t := 0.0


func setup(world: MineFloor, size: float, count: int) -> void:
	w = world
	half = size / 2.0
	red_mat.emission_enabled = true
	CelShading.toon(red_mat)
	var used := []  # emplacements rouges, que les noires évitent
	var width := (half - EDGE) * 2.0
	for f in NORMALS.size():
		for k in count:
			# Une colonne par pépite sur toute la largeur, en zigzag : basse, haute, basse…
			var along := -width / 2.0 + (k + randf_range(0.2, 0.8)) * width / count
			var h := lerpf(LOW, HIGH, (k % 2) * 0.5 + randf() * 0.5)
			var p: Vector3 = _on_face(f, along, h, -SIZE * 0.2)
			used.append(p)
			slots[f].append(_slot(p, f))
	_golds(used)
	_specks(used)
	set_process(false)


## Point de la face f : along le long de sa largeur, h au-dessus du sol, depth hors de la face (négatif : enfoncé).
func _on_face(f: int, along: float, h: float, depth: float) -> Vector3:
	var n: Vector3 = NORMALS[f]
	return n * (half + depth) + Vector3(-n.z, 0, n.x) * along + Vector3.UP * h


## Emplacement rouge, noir et inerte tant que sa face n'est pas en jeu.
func _slot(p: Vector3, f: int) -> Dictionary:
	var s := {"pos": p, "face": f, "alive": false}
	_spawn(s)
	return s


## Pépite de l'emplacement s, (re)créée noire ; sa zone de frappe porte on_hit (Player).
func _spawn(s: Dictionary) -> void:
	var p: Vector3 = s.pos
	var mi := MeshInstance3D.new()
	mi.mesh = w.cube(SIZE)
	mi.material_override = w.material(BLACK)
	mi.transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), p)
	add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = w.shape(SIZE * HIT)
	var hit := StaticBody3D.new()
	hit.collision_layer = 0
	hit.collision_mask = 0
	hit.position = p
	hit.add_child(col)
	add_child(hit)
	s.mesh = mi
	s.hit = hit
	s.alive = true
	hit.set_meta("on_hit", _strike.bind(s))


## Pépites noires, placées et tournées au hasard sur les côtés et le dessus, loin des emplacements rouges.
func _specks(used: Array) -> void:
	var xf := []
	var per := roundi(SPECKS * pow(half * 2.0 / SPECK_SIDE, 2.0))
	for f in NORMALS.size() + 1:
		var n := per / 2 if f == NORMALS.size() else per
		var tries := 0
		while n > 0 and tries < per * 10:
			tries += 1
			var depth := -randf() * SIZE * 0.4
			var p: Vector3 = _on_face(f, randf_range(-half, half) * 0.95, randf_range(0.1, half * 2.0 - 0.1), depth) \
				if f < NORMALS.size() else Vector3(randf_range(-half, half) * 0.95, half * 2.0 + depth, randf_range(-half, half) * 0.95)
			if used.any(func(u): return u.distance_to(p) < ROOM):
				continue
			xf.append(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), p))
			n -= 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = w.cube(SIZE)
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
	specks.multimesh = mm
	specks.material_override = w.material(BLACK)
	add_child(specks)


## Pépites dorées : gold par face, près des arêtes, tout en bas ou tout en haut, enfoncées aux deux tiers ; zone de
## frappe de leur taille seulement.
func _golds(used: Array) -> void:
	if gold <= 0:
		return
	var sh := Shader.new()
	sh.code = ArtShaders.GOLD_NUB
	gold_mat = ShaderMaterial.new()
	gold_mat.shader = sh
	var width := (half - EDGE * 0.5) * 2.0
	for f in NORMALS.size():
		for k in gold:
			var side := 1.0 if (k + f) % 2 == 0 else -1.0  # près d'une arête, puis de l'autre
			var along := side * randf_range(0.75, 0.95) * width / 2.0
			var h := randf_range(GOLD_LOW.x, GOLD_LOW.y) if randf() < 0.5 else maxf(half * 2.0 - GOLD_HIGH, GOLD_TOP)
			var p: Vector3 = _on_face(f, along, minf(h, half * 2.0 - 0.15), -SIZE * 0.6)
			if used.any(func(u): return u.distance_to(p) < ROOM):
				p = _on_face(f, -along, minf(h, half * 2.0 - 0.15), -SIZE * 0.6)
			used.append(p)
			var mi := MeshInstance3D.new()
			mi.mesh = w.cube(SIZE * 0.9)
			mi.material_override = gold_mat
			mi.transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), p)
			add_child(mi)
			var col := CollisionShape3D.new()
			col.shape = w.shape(SIZE)
			var hit := StaticBody3D.new()
			hit.collision_layer = Player.TARGETS
			hit.collision_mask = 0
			hit.position = p
			hit.add_child(col)
			add_child(hit)
			hit.set_meta("on_hit", _strike_gold.bind(mi, hit))


## Pépite dorée cassée : du temps pour le décompte (BossEvent).
func _strike_gold(_point: Vector3, mi: MeshInstance3D, hit: StaticBody3D) -> void:
	if not is_instance_valid(mi):
		return
	var pos := mi.global_position
	mi.queue_free()
	hit.queue_free()
	w.dust(pos, GOLD)
	w.dust(pos, GOLD.lightened(0.4))
	w.sfx.at("clink", pos, 6.0, 0.1)
	w.sfx.at("break", pos, 0.0, 0.1)
	w.player.shake(0.1)
	golden.emit()


## Faces mises en jeu à l'étape k (BossEvent) : devant, les deux côtés au choix, derrière, puis l'autre côté ; et
## ainsi de suite à chaque tour, toutes les pépites revenues.
func stage(k: int) -> void:
	if k > 0 and k % 4 == 0:
		for face in slots:
			for s in face:
				if not s.alive:
					_spawn(s)
	live.assign([[FRONT], [1, 2], [BACK], [3 - chosen]][k % 4])
	for f in live:
		if single:
			_light_next(f)
		else:
			for s in slots[f]:
				_light(s, true)
	set_process(true)


## Une seule pépite rouge : en allume une autre de la face f, au hasard parmi celles qui restent.
func _light_next(f: int) -> void:
	var rest: Array = slots[f].filter(func(s): return s.alive)
	if not rest.is_empty():
		_light(rest.pick_random(), true)


## Plus rien en jeu : toutes les pépites restantes repassent au noir (temps écoulé).
func stop() -> void:
	for f in live:
		for s in slots[f]:
			_light(s, false)
	live.clear()
	set_process(false)


## Pépites rouges encore là sur les faces en jeu.
func left() -> int:
	var n := 0
	for f in live:
		for s in slots[f]:
			n += int(s.alive)
	return n


## Pépite encore là : rouge et frappable, ou noire et inerte.
func _light(s: Dictionary, on: bool) -> void:
	if s.alive:
		s.mesh.material_override = red_mat if on else w.material(BLACK)
		s.hit.collision_layer = Player.TARGETS if on else 0


## Coup de pioche sur une pépite rouge : elle éclate. La première touchée sur un côté, quand les deux sont en jeu :
## ce côté est choisi, l'autre repasse au noir.
func _strike(_point: Vector3, s: Dictionary) -> void:
	if not s.alive or not s.face in live:
		return
	var pos: Vector3 = s.mesh.global_position
	s.alive = false
	s.mesh.queue_free()
	s.hit.queue_free()
	w.dust(pos, RED)
	w.dust(pos, GLOW)
	w.sfx.at("hit_%d" % Sfx.HITS, pos, 8.0, 0.05)
	w.sfx.at("break", pos, 2.0, 0.1)
	w.sfx.at("clink", pos, 4.0, 0.2)
	w.player.shake(0.15)
	if live.size() > 1:
		chosen = s.face
		for f in live:
			if f != chosen:
				for o in slots[f]:
					_light(o, false)
		live.assign([chosen])
	if single:
		_light_next(s.face)
	if left() == 0:
		live.clear()
		set_process(false)
		cleared.emit()


func _process(delta: float) -> void:
	_t += delta
	var k := smoothstep(-0.35, 0.35, sin(_t * TAU / BLINK))
	var c := RED.lerp(GLOW, k)
	red_mat.albedo_color = c
	red_mat.emission = c
	red_mat.emission_energy_multiplier = lerpf(0.6, 3.0, k)
