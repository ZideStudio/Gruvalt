class_name BlockLayer
extends RefCounted
## Brise-couche de la pioche (amélioration « pick_layer », phases 2 et 3) : plus rare et plus cher que le brise-colonne, un coup
## porté a une chance (0,2, 0,4, puis 0,6 %) de briser toute la couche du bloc frappé : chaque bloc de même hauteur sur
## la grille cède, en onde qui part de lui, au plus PER_FRAME par frame physique (une couche 13 × 13 en ~0,5 s : chaque
## bloc cassé coûte, ses pépites et ceux du dessus qui retombent d'une case).

const PER_FRAME := 6


## Vrai si la couche s du bloc de la cellule i vient de céder (le coup s'arrête là).
static func roll(b: Blocks, i: int, s: int) -> bool:
	var v := GameState.value("pick_layer")
	if v <= 0.0 or not b.w.rival.is_empty() or randf() >= v:
		return false
	var n := b.field.size
	var x := i % n
	var z := i / n
	var ring := []  # [distance au bloc frappé, bloc]
	for j in n * n:
		var col: Array = b.views[j]
		if s < col.size() and is_instance_valid(col[s]):
			ring.append([maxi(absi(j % n - x), absi(j / n - z)), col[s]])
	ring.sort_custom(func(a, c): return a[0] < c[0])
	b.w.player.shake(0.7)
	_wave(b, ring.map(func(e): return e[1]))
	return true


static func _wave(b: Blocks, bodies: Array) -> void:
	for k in bodies.size():
		if k > 0 and k % PER_FRAME == 0:
			await b.w.get_tree().physics_frame
			if not is_instance_valid(b):
				return
		BlockColumn.crack(b, bodies[k])
