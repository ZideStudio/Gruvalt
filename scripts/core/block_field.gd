class_name BlockField
extends RefCounted
## Données pures de la grille : N×N cellules, chacune vide ([]) ou contenant une pile de blocs, du sol vers le haut
## (un ou deux). Un bloc = {"mat" (son matériau), "loot", "hits" reçus}, null une fois cassé.

var size: int
var cells: Array = []


func _init(n: int) -> void:
	size = n
	for i in n * n:
		cells.append([])


## Compte un coup ; renvoie true si le bloc cède (needed = coups nécessaires avec la pioche actuelle).
func hit(cell: int, sub: int, needed: int) -> bool:
	var b: Dictionary = cells[cell][sub]
	b.hits += 1
	if b.hits >= needed:
		cells[cell][sub] = null
		return true
	return false


func is_cell_empty(cell: int) -> bool:
	for b in cells[cell]:
		if b != null:
			return false
	return true


func empty_cells() -> Array[int]:
	var out: Array[int] = []
	for i in cells.size():
		if is_cell_empty(i):
			out.append(i)
	return out


## Le bloc du dessus prend la place de celui du dessous, détruit ; true s'il y en avait un à faire tomber.
func settle(cell: int) -> bool:
	var c: Array = cells[cell]
	if c.size() < 2 or c[0] != null or c[1] == null:
		return false
	c[0] = c[1]
	c[1] = null
	return true
