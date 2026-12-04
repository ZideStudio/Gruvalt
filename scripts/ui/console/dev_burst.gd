class_name DevBurst
extends RefCounted
## Commande burst de la console (tournage du trailer) : la grille s'effondre, des pépites tapissent le sol dans le
## carré des croix, puis, délai écoulé, la dalle retombe de l'extracteur comme d'habitude (ombre qui l'annonce) : les
## blocs écrasent les pépites et les projettent dans toute la salle (BlockFall.crush).
## De vraies pépites, ramassables : c'est du mode dev.

const DELAY := 2.0  # de l'effondrement au largage (s), les blocs se posent Extractor.OPEN + FALL plus tard
const MIN := 100  # pépites au moins par défaut, même monde déjà plein (les plus anciennes partent)
const LIFT := 0.05  # apparues un peu au-dessus du sol : aucune ne naît dedans
const GAP := 0.3  # écart entre deux pépites posées, plus que leur diagonale : sans chevauchement, le moteur ne les fait pas exploser


## args : burst [n] [minerai] [délai] (dans n'importe quel ordre). Rend le message à afficher.
static func run(w: MineFloor, args: PackedStringArray) -> String:
	var f := w.level_floor
	var cap := Economy.fragment_cap()
	var n := maxi(cap - w.pool.filter(func(p: Fragment) -> bool: return p.active).size(), MIN)
	var ore := ""
	var delay := DELAY
	for a in args.slice(1):
		if a.is_valid_int():
			n = a.to_int()
		elif a.is_valid_float():
			delay = maxf(a.to_float(), 0.0)
		elif Economy.data.materials.has(a):
			ore = a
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
	b.crumble()
	b.refill_pending = true  # aucun autre largage (extracteur amélioré, case par case) avant le nôtre
	# Tapis de pépites sur le sol de la grille, rangées un peu décalées, couche sur couche s'il en faut plus.
	var side := b.field.size * MineFloor.CELL - GAP
	var row := maxi(int(side / GAP), 1)
	for k in n:
		var layer := k / (row * row)
		var at := Vector3((k % row + 0.5) * GAP, Fragment.SIZE / 2 + LIFT + layer * GAP, (k / row % row + 0.5) * GAP)
		at += Vector3(-side / 2 + w.rng.randf_range(-0.04, 0.04), 0, -side / 2 + w.rng.randf_range(-0.04, 0.04))
		var m := ore if not ore.is_empty() else Economy.roll_material(b.spec, w.rng)
		var nub := w.spawn_fragment(m, Economy.fragment_value(m, f), w.level.to_global(at), Vector3.ZERO)
		nub.angular_velocity = Vector3.ZERO  # une pépite qui tourne déborde sur ses voisines et la pile explose
	b.shadow.create_tween().tween_property(b.shadow.material_override, "albedo_color:a", 0.7, delay)
	w._after(delay, func():
		b.refill_pending = false
		b.drop(b.field.empty_cells()))
	return "%d pépites, largage dans %.1f s" % [n, delay]
