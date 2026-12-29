class_name BlockColumn
extends RefCounted
## Brise-colonne de la pioche (amélioration « pick_column », phases 2 et 3) : un coup porté (pas ceux de la frappe élargie) a une
## chance (1, 2, puis 3 %) de briser d'un coup toute la colonne du bloc frappé, de haut en bas, butin compris. Bonus
## « Brise-colonne » (Bonuses.column) : à tous les coups.


## Vrai si la colonne de la cellule i vient de céder (le coup s'arrête là).
static func roll(b: Blocks, i: int) -> bool:
	var v := GameState.value("pick_column")
	if not b.w.rival.is_empty() or randf() >= v and not b.w.bonuses.column():
		return false
	var col: Array = b.views[i]
	for s in range(col.size() - 1, -1, -1):  # du haut : rien ne retombe entre deux
		if is_instance_valid(col[s]):
			crack(b, col[s])
	b.w.player.shake(0.5)
	return true


## Le bloc body cède d'un coup, butin compris (là où il est à cet instant : un bloc qui se pose a changé de place).
static func crack(b: Blocks, body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var i: int = body.get_meta("cell")
	var s: int = body.get_meta("sub")
	var cell = b.field.cells[i][s]
	if cell == null or b.views[i][s] != body:
		return
	b.field.cells[i][s] = null
	b._break(i, s, body, cell.loot)
