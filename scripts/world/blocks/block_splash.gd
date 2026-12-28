class_name BlockSplash
extends RefCounted
## Amplitude de la pioche (amélioration « splash », phase 2) : un coup qui frappe un bloc frappe aussi chacun des
## quatre blocs voisins de même hauteur, avec une chance qui monte jusqu'à 100 % au niveau maximal de la phase 2 ;
## en phase 3, les quatre diagonales s'y ajoutent de même. Valeur de l'amélioration : de 0 à 2 (côtés, puis
## diagonales). Les coups ainsi reçus ne se propagent pas.

const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CORNERS := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const DELAY := 0.05  # entre le coup et celui des voisins (s) : l'onde se voit


static func spread(b: Blocks, i: int, s: int) -> void:
	var v := GameState.value("splash")
	if v <= 0.0 or not b.w.rival.is_empty():
		return
	var hits := []
	for d in SIDES:
		if randf() < minf(v, 1.0):
			hits.append(d)
	for d in CORNERS:
		if randf() < clampf(v - 1.0, 0.0, 1.0):
			hits.append(d)
	var n := b.field.size
	var x := i % n
	var z := i / n
	for d in hits:
		var cx: int = x + d.x
		var cz: int = z + d.y
		if cx < 0 or cz < 0 or cx >= n or cz >= n:
			continue
		var j := cz * n + cx
		var col: Array = b.views[j]
		if s < col.size() and is_instance_valid(col[s]):
			var body: Node3D = col[s]
			b.w.get_tree().create_timer(DELAY).timeout.connect(func() -> void:
				if is_instance_valid(body) and body.get_meta("cell") == j:
					b.hit(body, body.global_position + Vector3.UP * MineFloor.CELL * 0.5, false))
