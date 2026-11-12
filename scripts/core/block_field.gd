class_name BlockField
extends RefCounted
## Données pures de la grille : N×N cellules, chacune vide ([]) ou contenant une pile de blocs, du sol vers le haut
## (un à trois). Un bloc = {"mat" (son matériau), "loot", "hits" reçus}, null une fois cassé.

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


## Le bloc s, détruit : ceux du dessus descendent d'un cran ; true s'il y en avait à faire tomber.
func settle(cell: int, s: int) -> bool:
	var c: Array = cells[cell]
	if s >= c.size() - 1 or c[s] != null or c[s + 1] == null:
		return false
	for k in range(s, c.size() - 1):
		c[k] = c[k + 1]
	c[c.size() - 1] = null
	return true
