class_name RainTrial
extends RoomTrial
## « Pluie de blocs » : dans le noir, le grand extracteur disparaît et de petits extracteurs couvrent tout le plafond
## (RainCeiling), d'un mur à l'autre : aucun coin n'est à l'abri, meubles compris (le bloc s'y pose). La salle se
## rallume à peine ; à chaque vague (de gap_start à gap_end secondes d'écart), une part des cases (trials.rain : drop)
## annonce sa zone au sol en rouge, toujours celle où se tient le joueur (au niveau 3, lead : aussi celle où il va) :
## impossible de rester sur place. Puis les blocs tombent (chute de fall secondes : on voit la zone avant le bloc), de
## plus en plus vite au fil de l'épreuve (annonce de warn_start à warn_end secondes), tout plus serré au niveau 3. Le
## premier qui touche le joueur le projette loin sur le côté et en l'air : échec. Tenir time secondes : gagné. Le
## plafond redevient lui-même dans le noir de la fin.

const KNOCK := Vector2(9.0, 10.0)  # projection du joueur touché : sur le côté, vers le haut (m/s)
const DARK := 0.8  # noir de l'apparition (s)
const FIRST := 1.2  # de la lumière à la première vague (s)
const SAFE := 1.0  # en groupe, perdu mais encore là : pas d'autre coup avant (s)

var ceiling: RainCeiling
var left := 0.0
var _wave_in := 0.0  # prochaine vague (s)
var _second := -1
var _safe := 0.0


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "rain"
	dim = 0.25  # on devine les extracteurs ; les zones rouges ressortent


func begin() -> void:
	left = value("time") + DARK + FIRST
	_wave_in = DARK + FIRST
	blackout(_spawn, DARK)


func _spawn() -> void:
	w.extractor.visible = false
	ceiling = RainCeiling.new()
	add_child(ceiling)
	ceiling.setup(w, MineFloor.ROOM_HALF)


func play(delta: float) -> void:
	left -= delta
	_wave_in -= delta
	screen(clock(left), SCREEN_RED, WHITE, false, tr("TRIAL_RAIN"))
	if ceiling == null:
		return
	if ceili(left) != _second:
		_second = ceili(left)
		BoardAlert.pulse(w.board)
	if _wave_in <= 0.0:
		_wave_in = lerpf(value("gap_start"), value("gap_end"), _run())
		_wave()
	_safe -= delta
	var hit := _hit() if _safe <= 0.0 else -1
	if hit >= 0:
		_knock(hit)
		_safe = SAFE
		if fail():
			return
	if left <= 0.0:
		end(true)


## Une part des cases au repos annonce sa chute, dont celle du joueur ; jamais toutes.
func _wave() -> void:
	var cells := ceiling.cells
	var order := range(cells.size())
	share.mix(order)  # toutes les cases, pas celles au repos (qui divergent) : le même tirage chez tous
	var idle := order.filter(func(k): return cells[k].state == RainCeiling.State.IDLE)
	var count := clampi(roundi(cells.size() * value("drop")), 1, cells.size() - 1)
	var time := lerpf(value("warn_start"), value("warn_end"), _run())
	var at := to_local(w.player.global_position)
	var mine := [ceiling.cell_at(at)]
	if value("lead") > 0.0:  # aussi la case où il va, là où il sera à la fin de l'annonce
		var v := w.player.velocity
		mine.append(ceiling.cell_at(at + global_basis.inverse() * Vector3(v.x, 0.0, v.z) * time))
	for m in mine:
		if m in idle and idle.find(m) >= count:
			idle.erase(m)
			if share.synced:  # en plus, chez lui seulement : les autres gardent les leurs
				idle.insert(count, m)
				count += 1
			else:
				idle.push_front(m)
	for k in idle.slice(0, count):
		ceiling.warn(k, time, Vector3.INF, value("fall"))
	w.sfx.ui("beep", -10.0)


## Avancée de l'épreuve, de 0 à 1.
func _run() -> float:
	return clampf(1.0 - left / value("time"), 0.0, 1.0)


## Case dont le bloc arrive sur le joueur (au-dessus de lui, son dessous à hauteur de tête), ou -1. Sa case et les
## voisines : un bloc déborde un peu de la sienne.
func _hit() -> int:
	var p := to_local(w.player.global_position)
	var near := ceiling.cell_at(p)
	if near < 0:
		return -1
	var reach := ceiling.size / 2.0 + BlockFall.BODY
	var n := ceiling.count
	for di in [-1, 0, 1]:
		for dj in [-1, 0, 1]:
			var i: int = floori(near / float(n)) + di
			var j: int = near % n + dj
			if i < 0 or j < 0 or i >= n or j >= n:
				continue
			var k := i * n + j
			var low := ceiling.bottom(k)
			var c: Vector3 = ceiling.cells[k].pos
			if low != INF and absf(c.x - p.x) < reach and absf(c.z - p.z) < reach and BlockFall.reaches(w, low) \
					and low + ceiling.size > p.y:
				return k
	return -1


## Projeté hors de la case, sur le côté et haut, écran secoué.
func _knock(k: int) -> void:
	var c: Vector3 = ceiling.cells[k].pos
	var away := to_local(w.player.global_position) - c
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var v := away.normalized() * KNOCK.x + Vector3.UP * KNOCK.y
	w.player.motion.knock(w.player, global_basis * v)
	w.player.shake(BlockFall.STRIKE.x, BlockFall.STRIKE.y)
	w.sfx.at("land", w.player.global_position, 0.0)


## Plus rien ne s'annonce ; le plafond redevient lui-même dans le noir de la fin.
func stop() -> void:
	if ceiling:
		ceiling.calm()
	undo_at_end(_clear)


func _clear() -> void:
	if ceiling:
		ceiling.queue_free()
		ceiling = null
	if is_instance_valid(w.extractor):
		w.extractor.visible = true
