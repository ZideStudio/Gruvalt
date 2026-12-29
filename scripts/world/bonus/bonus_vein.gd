class_name BonusVein
extends RefCounted
## Bonus « Filon » (Bonuses) : les blocs encore debout les plus proches du joueur deviennent, en onde, du minerai le plus
## rare de l'étage. Leur nombre est borné par la valeur ajoutée (balance.json, share : part de la valeur d'une dalle) :
## quelques blocs quand ce minerai vaut bien plus que les autres, toute la dalle quand il est déjà courant.

const LEAST := 3  # blocs convertis au moins, et qu'il faut encore debout
const GAIN := 1.15  # le minerai le plus rare doit valoir au moins ça de plus que la moyenne de l'étage
const WAVE := 0.06  # retard de l'onde, par mètre (s)

var bodies := []  # blocs du filon


## Minerai le plus précieux de l'étage f et rapport de sa valeur à la moyenne : [minerai, rapport].
static func best(f: int) -> Array:
	var ores: Dictionary = Economy.floor_spec(f).ores
	var sum := 0.0
	var total := 0.0
	var top := "stone"
	for m in ores:
		sum += float(ores[m]) * Economy.fragment_value(m, f)
		total += float(ores[m])
		if Economy.fragment_value(m, f) > Economy.fragment_value(top, f):
			top = m
	return [top, Economy.fragment_value(top, f) * total / maxf(sum, 0.001)]


static func worth(w: MineFloor) -> bool:
	return not Economy.is_boss(w.level_floor) and best(w.blocks.spec)[1] >= GAIN and _standing(w.blocks).size() >= LEAST


## Convertit les blocs, k fois plus que d'habitude ; renvoie leur nombre.
func begin(w: MineFloor, k := 1.0) -> int:
	var b := w.blocks
	var top := best(b.spec)
	var full := 0
	for i in b.field.cells.size():
		full += b.layers(i)
	var most := ceili(k * float(Bonuses.cfg("vein").share) * full / maxf(top[1] - 1.0, 0.01))
	var eye := w.player.global_position
	var all := _standing(b)
	all.sort_custom(func(x: Array, y: Array) -> bool:
		return x[2].global_position.distance_squared_to(eye) < y[2].global_position.distance_squared_to(eye))
	bodies.clear()
	for e in all.slice(0, maxi(most, LEAST)):
		_convert(w, e[0], e[1], e[2], top[0], e[2].global_position.distance_to(eye) * WAVE)
		bodies.append(e[2])
	return bodies.size()


func left() -> int:
	bodies = bodies.filter(func(x) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion())
	return bodies.size()


## Blocs encore debout : [cellule, couche, corps].
static func _standing(b: Blocks) -> Array:
	var out := []
	for i in b.views.size():
		if b.views[i] is Array:
			for s in b.views[i].size():
				if is_instance_valid(b.views[i][s]) and b.field.cells[i][s] != null and not b.views[i][s].has_meta("bonus"):
					out.append([i, s, b.views[i][s]])
	return out


## Le minerai change tout de suite, son visuel au passage de l'onde.
static func _convert(w: MineFloor, i: int, s: int, body: Node3D, m: String, wait: float) -> void:
	var b := w.blocks
	b.field.cells[i][s].mat = m
	for n in b.field.cells[i][s].loot:  # la même liste que celle du corps
		n[0] = m
	var vis: Node3D = body.get_child(0)
	var t := body.create_tween()
	t.tween_interval(wait)
	t.tween_callback(func() -> void:
		Blocks.paint(vis, m)
		body.set_meta("shade", vis.get_meta("shade"))
		for mmi: MultiMeshInstance3D in vis.find_children("*", "MultiMeshInstance3D", false, false):
			mmi.material_override = w.material(Economy.color(m), true)  # elles luisent dans la salle tamisée
		b.blend(int(body.get_meta("cell"))))
	t.tween_property(vis, "scale", Vector3.ONE * 1.06, 0.06)
	t.tween_property(vis, "scale", Vector3.ONE, 0.14)
