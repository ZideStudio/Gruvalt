class_name BossGolds
extends Node3D
## Pépites dorées du bloc du boss (BossNubs, phase 2), dans son repère : gold par face, ternes, à moitié enfoncées, aux
## endroits malcommodes (tout en bas ou tout en haut, près des arêtes), frappables à tout moment ; cassées, elles
## rendent du temps au décompte (BossNubs.golden), et ne reviennent pas.

const GOLD := Color(0.62, 0.45, 0.1)  # éclats d'une pépite dorée
const LOW := Vector2(0.12, 0.3)  # hauteurs : tout en bas (s'accroupir)…
const HIGH := 0.55  # … ou à cette distance du haut du bloc (sauter), au moins à TOP du sol
const TOP := 2.7

var n: BossNubs


## Enfoncées aux deux tiers, près des arêtes ; zone de frappe de leur taille seulement. Leurs places vont dans
## n.used, que les autres pépites évitent.
func place(nubs: BossNubs) -> void:
	n = nubs
	n.add_child(self)
	var sh := Shader.new()
	sh.code = ArtShaders.GOLD_NUB
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var size := BossNubs.SIZE
	var top := n.half * 2.0
	var width := (n.half - BossNubs.EDGE * 0.5) * 2.0
	for f in BossNubs.NORMALS.size():
		for k in n.gold:
			var side := 1.0 if (k + f) % 2 == 0 else -1.0  # près d'une arête, puis de l'autre
			var along := side * randf_range(0.75, 0.95) * width / 2.0
			var h := randf_range(LOW.x, LOW.y) if randf() < 0.5 else maxf(top - HIGH, TOP)
			var p: Vector3 = n._on_face(f, along, minf(h, top - 0.15), -size * 0.6)
			if n.used.any(func(u): return u.distance_to(p) < BossNubs.ROOM):
				p = n._on_face(f, -along, minf(h, top - 0.15), -size * 0.6)
			n.used.append(p)
			var mi := MeshInstance3D.new()
			mi.mesh = n.w.cube(size * 0.9)
			mi.material_override = mat
			mi.transform = n._turned(p)
			add_child(mi)
			var col := CollisionShape3D.new()
			col.shape = n.w.shape(size)
			var hit := StaticBody3D.new()
			hit.collision_layer = Player.TARGETS
			hit.collision_mask = 0
			hit.position = p
			hit.add_child(col)
			add_child(hit)
			hit.set_meta("on_hit", _strike.bind(mi, hit))
			hit.set_meta("manual", true)  # pas de frappe continue (PickAuto)


## Pépite dorée cassée : du temps pour le décompte (BossTrial).
func _strike(_point: Vector3, mi: MeshInstance3D, hit: StaticBody3D) -> void:
	if not is_instance_valid(mi):
		return
	var pos := mi.global_position
	GameState.journal.find("ore:golden")
	mi.queue_free()
	hit.queue_free()
	n.w.dust(pos, GOLD)
	n.w.dust(pos, GOLD.lightened(0.4))
	n.w.sfx.at("clink", pos, 6.0, 0.1)
	n.w.sfx.at("break", pos, 0.0, 0.1)
	n.w.player.shake(0.1)
	n.golden.emit()
