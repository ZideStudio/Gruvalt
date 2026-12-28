class_name DevBurst
extends RefCounted
## Commande burst de la console (tournage du trailer) : toutes les pépites de la salle disparaissent (sauf celles en
## main), la grille s'effondre, des pépites tapissent le sol dans le
## carré des croix, puis, délai écoulé, la dalle retombe de l'extracteur comme d'habitude (ombre qui l'annonce) : les
## blocs écrasent les pépites et les projettent dans toute la salle (BlockFall.crush).
## De vraies pépites, ramassables : c'est du mode dev.

const DELAY := 2.0  # de l'effondrement au largage (s), les blocs se posent Extractor.OPEN + FALL plus tard
const LIFT := 0.003  # apparues à peine au-dessus du sol ou de la couche d'en dessous : aucune ne naît dedans
const GAP := 0.3  # écart entre deux pépites posées, plus que leur diagonale : sans chevauchement, le moteur ne les fait pas exploser
const CHUNK := 800  # pépites posées par image : des milliers d'un coup figeraient le jeu


## args : burst [n] [minerai] [délai] ; un nombre après le minerai, ou le second nombre, ou à virgule, ou suivi de
## « s » est le délai (« burst stone 3 » : pierre, largage dans 3 s). Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	var f := w.level_floor
	var cap := Economy.fragment_cap()
	var n := cap
	var ore := ""
	var delay := DELAY
	var count := true  # le prochain nombre peut encore être n
	for a in args.slice(1):
		if Economy.data.materials.has(a):
			ore = a
			count = false
		elif a.is_valid_int() and count:
			n = a.to_int()
			count = false
		elif a.trim_suffix("s").is_valid_float():
			delay = maxf(a.trim_suffix("s").to_float(), 0.0)
			count = false
		else:
			return "burst [n] [%s] [délai]" % "|".join(Economy.data.materials.keys())
	n = clampi(n, 1, cap)
	if Economy.is_boss(f) or not is_instance_valid(w.blocks) or not is_instance_valid(w.extractor):
		return "Pas de grille ici"
	if Arrival.pending(f) or GameState.tutorial < Tutorial.STEPS.size():
		return "Pas avant l'allumage de la salle ni pendant le tutoriel"
	if is_instance_valid(w.trials.current):
		return "Épreuve en cours"
	var b := w.blocks
	w.player.vac.stream.release()
	for fr in w.pool:
		if fr.active and not fr in w.player.held:
			fr.deactivate()
	b.crumble()
	b.refill_pending = true  # aucun autre largage (extracteur amélioré, case par case) avant le nôtre
	_lay(w, n, ore)
	b.shadow.create_tween().tween_property(b.shadow.material_override, "albedo_color:a", 0.7, delay)
	w._after(delay, func():
		b.refill_pending = false
		b.drop(b.field.empty_cells()))
	return "%d pépites, largage dans %.1f s" % [n, delay]


## Tapis de pépites sur le sol de la grille, rangées un peu décalées, couche sur couche s'il en faut plus, CHUNK par
## image ; droites (seulement tournées autour de la verticale), immobiles, celles du sol déjà endormies.
static func _lay(w: MineFloor, n: int, ore: String) -> void:
	var b := w.blocks
	var f := w.level_floor
	var side := b.field.size * MineFloor.CELL - GAP
	var row := maxi(int(side / GAP), 1)
	for k in n:
		if k > 0 and k % CHUNK == 0:
			await w.get_tree().process_frame
			if not is_instance_valid(b):
				return
		var layer := k / (row * row)
		var at := Vector3((k % row + 0.5) * GAP, Fragment.SIZE / 2 + LIFT + layer * (Fragment.SIZE + LIFT), (k / row % row + 0.5) * GAP)
		at += Vector3(-side / 2 + w.rng.randf_range(-0.04, 0.04), 0, -side / 2 + w.rng.randf_range(-0.04, 0.04))
		var m := ore if not ore.is_empty() else Economy.roll_material(b.spec, w.rng)
		var nub := w.spawn_fragment(m, Economy.fragment_value(m, f), w.level.to_global(at), Vector3.ZERO)
		if nub:  # plafond atteint : fondue dans une voisine (FragmentPool.spawn)
			nub.global_basis = Basis(Vector3.UP, w.rng.randf() * TAU)
			nub.angular_velocity = Vector3.ZERO  # une pépite qui tourne déborde sur ses voisines et la pile explose
			nub.sleeping = layer == 0
