class_name BossNubs
extends Node3D
## Pépites du bloc du boss (BossBlock), dans son repère (origine au centre de sa base). Des noires partout, décor d'un
## seul MultiMesh ; sur chaque face de côté, `nubs` emplacements (balance.json : bosses) répartis sur toute la largeur,
## à hauteur de pioche (ni trop bas, ni trop haut). Une face en jeu : ses pépites rougissent et clignotent entre rouge
## et rouge clair lumineux ; un coup de pioche en casse une, dans une zone de frappe HIT fois plus grande qu'elle
## (calque Player.TARGETS, que rien ne heurte). Les deux côtés en jeu : le premier touché est choisi, l'autre repasse
## au noir. Un nouveau tour (BossTrial, rounds) fait revenir toutes les pépites rouges cassées.
## Phase 2 (single) : une seule pépite rouge allumée par face en jeu ; cassée, une autre de la face s'allume (les deux
## côtés en jeu : une sur chacun, jusqu'au choix). Pépites dorées (gold par face) : BossGolds.
## Chaque emplacement rouge est une pépite noire avant d'être allumée : on la voit rougir (WARM). La face à attaquer
## porte un visage de pépites noires (BossFace), les deux côtés quand le joueur choisit ; ses autres faces, des
## pépites au hasard.

signal cleared  ## plus aucune pépite rouge sur la face en jeu
signal golden  ## une pépite dorée cassée (BossGolds)

const SIZE := 0.24  # côté d'une pépite (m)
const HIT := 1.5  # zone de frappe, en côtés de pépite
const LOW := 0.6  # hauteurs des pépites rouges (m) : à portée de pioche sans se baisser ni sauter
const HIGH := 2.4
const EDGE := 0.35  # écart des pépites rouges aux arêtes du bloc (m)
const SPECKS := 48  # pépites noires par face de côté d'un bloc de SPECK_SIDE (le dessus en a moitié moins)
const SPECK_SIDE := 4.5  # plus grand, il en a d'autant plus : la densité reste la même
const ROOM := 0.4  # rayon laissé libre autour d'un emplacement rouge (m)
const BLINK := 0.7  # période du clignotement (s)
const WARM := 0.6  # passage du noir au rouge d'une pépite qui s'allume (s)
const CLEAR := 1.5  # écart des pépites au hasard aux traits d'un visage, en côtés de pépite
const RED := Color(0.8, 0.04, 0.03)
const GLOW := Color(1.0, 0.5, 0.45)  # rouge clair, lumineux
const BLACK := Color(0.035, 0.035, 0.04)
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
var key := 0  # graine du combat (BossBlock.key), 0 : aucune
var rounds := 1  # tours des quatre faces (balance.json : bosses), pour l'humeur du visage
var used := []  # emplacements rouges et dorés, que les autres pépites évitent
var plain := []  # par face (le dessus en dernier) : transformations de ses pépites au hasard
var sides: Array[MultiMeshInstance3D] = []  # pépites au hasard de chaque face
var faces: Array = [null, null, null, null]  # visage de chaque face de côté, s'il en porte un
var red_mat := StandardMaterial3D.new()  # partagé par les pépites rouges, qui clignotent ensemble
var _t := 0.0


func setup(world: MineFloor, size: float, count: int) -> void:
	w = world
	half = size / 2.0
	red_mat.emission_enabled = true
	CelShading.toon(red_mat)
	var width := (half - EDGE) * 2.0
	for f in NORMALS.size():
		for k in count:
			# Une colonne par pépite sur toute la largeur, en zigzag : basse, haute, basse…
			var along := -width / 2.0 + (k + randf_range(0.2, 0.8)) * width / count
			var h := lerpf(LOW, HIGH, (k % 2) * 0.5 + randf() * 0.5)
			var p: Vector3 = _on_face(f, along, h, -SIZE * 0.2)
			used.append(p)
			slots[f].append(_slot(p, f))
	if gold > 0:
		BossGolds.new().place(self)
	_specks()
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
	hit.set_meta("manual", true)  # pas de frappe continue (PickAuto) sur le boss


## Pépites noires, placées et tournées au hasard sur les côtés et le dessus, loin des emplacements rouges.
func _specks() -> void:
	var per := roundi(SPECKS * pow(half * 2.0 / SPECK_SIDE, 2.0))
	for f in NORMALS.size() + 1:
		var xf := []
		var n := per / 2 if f == NORMALS.size() else per
		var tries := 0
		while n > 0 and tries < per * 10:
			tries += 1
			var depth := -randf() * SIZE * 0.4
			var p: Vector3 = _on_face(f, randf_range(-half, half) * 0.95, randf_range(0.1, half * 2.0 - 0.1), depth) \
				if f < NORMALS.size() else Vector3(randf_range(-half, half) * 0.95, half * 2.0 + depth, randf_range(-half, half) * 0.95)
			if used.any(func(u): return u.distance_to(p) < ROOM):
				continue
			xf.append(_turned(p))
			n -= 1
		plain.append(xf)
		sides.append(_multi(xf))


func _turned(p: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), p)


## Pépites noires d'un seul MultiMesh.
func _multi(xf: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = w.cube(SIZE)
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = w.material(BLACK)
	add_child(mi)
	return mi


## Visage d'humeur kind sur la face f : ses traits évitent les emplacements rouges et dorés (une pépite rouge éteinte
## y tient lieu de trait), ses pépites au hasard s'écartent des traits. Relief : couche 1 posée sur la couche 0.
func _face(f: int, kind: int, grow: float) -> void:
	_unface(f)
	var xf := []
	var marks := []
	for d in BossFace.new(half).draw(kind, grow):
		var depth := -SIZE * randf_range(0.1, 0.3) + d.z * SIZE * randf_range(0.5, 0.6)
		var p := _on_face(f, d.x, d.y, depth)
		var flat := _on_face(f, d.x, d.y, -SIZE * 0.2)  # à fleur, comme les emplacements : un relief part avec sa base
		if used.any(func(u): return u.distance_to(flat) < SIZE * 0.9):
			continue
		marks.append(p)
		xf.append(_turned(p))
	for t in plain[f]:
		if not marks.any(func(m): return m.distance_to(t.origin) < SIZE * CLEAR):
			xf.append(t)
	faces[f] = _multi(xf)
	sides[f].visible = false


## Visage d'humeur kind sur la face f, hors du combat (BossView : le boss qui guette sur le grand écran).
func face_on(f: int, kind: int, grow: float) -> void:
	_face(f, kind, grow)


## La face f retrouve ses pépites au hasard.
func _unface(f: int) -> void:
	if faces[f] != null:
		faces[f].queue_free()
		faces[f] = null
	sides[f].visible = true


## Avant le largage de l'étape k (BossTrial) : pépites rouges revenues à chaque tour, visage sur la face à attaquer
## (les deux côtés au choix).
func show_face(k: int) -> void:
	_refill(k)
	var total := 4 * rounds
	var kind := BossFace.mood(k, total)
	var grow := float(k) / maxf(total - 1, 1.0)
	var on: Array = _faces_at(k)
	for f in NORMALS.size():
		if f in on:
			_face(f, kind, grow)
		else:
			_unface(f)


## Faces en jeu à l'étape k : devant, les deux côtés au choix, derrière, puis l'autre côté.
func _faces_at(k: int) -> Array:
	return [[FRONT], [1, 2], [BACK], [3 - chosen]][k % 4]


## Nouveau tour (toutes les quatre étapes) : les pépites rouges cassées reviennent, noires.
func _refill(k: int) -> void:
	if k > 0 and k % 4 == 0:
		for face in slots:
			for s in face:
				if not s.alive:
					_spawn(s)


## Faces mises en jeu à l'étape k (BossTrial), une fois le bloc posé ; et ainsi de suite à chaque tour.
func stage(k: int) -> void:
	_refill(k)
	live.assign(_faces_at(k))
	if k == 0 and key != 0:  # la première pépite rouge aussi est celle qu'on a vue (BossBlock.statue)
		seed(key + 1)
	for f in live:
		if single:
			_light_next(f)
		else:
			for s in slots[f]:
				_light(s, true)
	if k == 0 and key != 0:
		randomize()
	set_process(true)


## Une seule pépite rouge : en allume une autre de la face f, au hasard parmi celles qui restent (rendue, ou {}).
func _light_next(f: int) -> Dictionary:
	var rest: Array = slots[f].filter(func(s): return s.alive)
	if rest.is_empty():
		return {}
	var s: Dictionary = rest.pick_random()
	_light(s, true)
	return s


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


## Pépite encore là : rouge et frappable (la noire rougit en WARM s), ou noire et inerte.
func _light(s: Dictionary, on: bool) -> void:
	if not s.alive:
		return
	s.hit.collision_layer = Player.TARGETS if on else 0
	if not on:
		s.mesh.material_override = w.material(BLACK)
		return
	var m: StandardMaterial3D = red_mat.duplicate()
	s.mesh.material_override = m
	var t: Tween = s.mesh.create_tween()
	t.tween_method(_warm.bind(m), 0.0, 1.0, WARM).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_warmed.bind(s.mesh, m))


## Rougie : elle rejoint le clignotement commun, si elle n'a pas été éteinte entre-temps.
func _warmed(mi: MeshInstance3D, m: StandardMaterial3D) -> void:
	if mi.material_override == m:
		mi.material_override = red_mat


## Pépite qui rougit : du noir jusqu'à la couleur du clignotement en cours.
func _warm(k: float, m: StandardMaterial3D) -> void:
	m.albedo_color = BLACK.lerp(red_mat.albedo_color, k)
	m.emission = m.albedo_color
	m.emission_energy_multiplier = red_mat.emission_energy_multiplier * k


## Coup de pioche sur une pépite rouge : elle éclate. La première touchée sur un côté, quand les deux sont en jeu :
## ce côté est choisi, l'autre repasse au noir.
func _strike(_point: Vector3, s: Dictionary) -> void:
	if not s.alive or not s.face in live:
		return
	var pos: Vector3 = s.mesh.global_position
	GameState.journal.find("ore:red")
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
				_unface(f)
				for o in slots[f]:
					_light(o, false)
		live.assign([chosen])
	if single:  # traînée vers la suivante, pour savoir où tourner la caméra
		var nxt := _light_next(s.face)
		if not nxt.is_empty():
			BossTrail.run(self, w, s.pos, nxt.pos, NORMALS[s.face])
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
