class_name TrialShare
extends RefCounted
## Hasard et repère d'une épreuve (RoomTrial.share). En épreuve commune (TrialSync), tout ce qui décide du déroulé tire
## dans rng, parti de la graine commune : le même chez tous ceux qui ont la même épreuve au même niveau. Commencée avec
## l'ordre (synced) et faite pour être vue à plusieurs (TrialSync.SHARED), elle a un repère (key, TrialSync.tag) que
## portent nos poses : ses participants s'y reconnaissent (hologrammes). Seule, ou commencée en retard : son propre
## hasard, ou la graine commune sans repère.

var rng := RandomNumberGenerator.new()
var synced := false
var key := 0  ## repère, sans l'état « fini » (TrialSync.DONE) ; 0 : aucun
var common := -1  ## graine commune, -1 : aucune


func _init(kind := "", level := 1, shared := -1, sync := false) -> void:
	common = shared
	if common >= 0:
		rng.seed = common
	else:
		rng.randomize()
	synced = sync and common >= 0 and kind in TrialSync.SHARED
	key = TrialSync.tag(kind, level, common) if synced else 0


## Mélange de a sur place (Fisher-Yates), au hasard de l'épreuve.
func mix(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


## Un élément de a au hasard de l'épreuve (null si a est vide).
func any(a: Array) -> Variant:
	return null if a.is_empty() else a[rng.randi_range(0, a.size() - 1)]
