extends SceneTree
## Fuzz du protocole réseau (Wire) et du texte venu d'ailleurs (SafeText, Seating) : messages valides (aller-retour
## exact), puis tronqués, allongés, mutés ou tirés au hasard, passés à tous les lecteurs. Rien ne doit planter ni
## écrire d'erreur. N'affiche que les échecs : aucune sortie = OK. À relancer après tout changement de Wire.
## --quit-after : si le script ne compile pas, Godot s'arrête quand même (sinon il attend sans fin).
## $G --headless --path . --script tools/net_fuzz.gd --quit-after 5 2>&1 | grep -iE "error|failed|échec"

const ROUNDS := 100000
const TEXT_ROUNDS := 20000

var _fails := 0


func _initialize() -> void:
	quit()  # demandé d'emblée : une erreur plus bas interrompt la fonction, pas la sortie
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var samples := _samples()
	for s in samples:
		if not Wire.valid(s):
			_fail("message valide refusé", s)
	_roundtrips()
	_fixed()
	var pose := Pose.new()
	for _i in ROUNDS:
		var data := _mutate(samples[rng.randi() % samples.size()], rng)
		var ok := Wire.valid(data)
		Wire.read_token(data)
		Wire.read_pose(data, pose)
		Wire.read_status(data)
		Wire.read_grid(data)
		Wire.read_cell(data)
		WireView.read_frags(data)
		WireView.read_view(data)
		WireView.read_lift(data)
		Wire.read_trial(data)
		if ok and (Wire.kind(data) == 0 or data.size() > Wire.MAX_SIZE):
			_fail("message hors protocole accepté", data)
	for _i in TEXT_ROUNDS:
		var s := _random_text(rng)
		var c := SafeText.clean(s, 24)
		if c.length() > 24 * (1 + SafeText.MARKS) + 1:  # marques combinantes en plus des lettres, « … »
			_fail("texte trop long après nettoyage", s.to_utf8_buffer())
		for i in c.length():
			var u := c.unicode_at(i)
			if u < 0x20 or (u >= 0x7F and u <= 0x9F) or SafeText._invisible(u):
				_fail("caractère de contrôle ou invisible gardé", s.to_utf8_buffer())
				break
		for id in Seating.decode(s):
			if id <= 0:
				_fail("identifiant invalide accepté", s.to_utf8_buffer())
		Seating.id_of(s)
		var favs := HoloPalette.decode_favorites(s)
		if favs.size() > HoloPalette.FAVORITES or favs.any(func(c: int) -> bool: return c < 0 or c >= HoloPalette.COUNT or favs.count(c) > 1):
			_fail("favorites de couleur invalides acceptées", s.to_utf8_buffer())
		var colors := HoloPalette.decode(s)
		for id in colors:
			if id <= 0 or colors[id] < 0 or colors[id] >= HoloPalette.COUNT or colors.values().count(colors[id]) > 1:
				_fail("attribution de couleurs invalide acceptée", s.to_utf8_buffer())
				break
	quit(1 if _fails > 0 else 0)


func _samples() -> Array[PackedByteArray]:
	var p := Pose.new()
	p.seq = 513
	p.pos = Vector3(1.5, 0.2, -3.25)
	p.yaw = 2.0
	p.pitch = -0.4
	p.crouch = 0.5
	p.on_floor = false
	p.sliding = true
	p.inspecting = true
	p.acting = true
	p.tool = 2
	p.gesture = 0.75
	var stacks := []
	for i in 25:
		stacks.append([[i % 8, 40], [3, 0]] if i % 3 == 0 else [])
	return [Wire.token(Wire.PING, 123456), Wire.token(Wire.PONG, 0xFFFFFFFF), Wire.pose(p),
		Wire.status(1234.5, {"iron": 3}, {"stone": 70, "gold": 2}), Wire.grid(-7, 2, 5, stacks),
		Wire.cell(12, [[1, 200], [2, 3], [7, 255]]),
		WireView.frags(65535, [[0, Vector3(1, 2, 3), 1], [499, Vector3(-300, 0, 300), Wire.GONE]]),
		Wire.bare(Wire.WATCH), Wire.bare(Wire.UNWATCH), WireView.view(Wire.View.ELEVATOR, -1, 0, 128),
		WireView.view(Wire.View.TRIAL, -7, 0, 255), WireView.lift(0.5, 1.0, -123.4, -7, "-12"), WireView.lift(0.0, 0.0, 0.0, 0, ""),
		Wire.trial(PackedByteArray([3, 0, 8, 1, 7, 2, 6, 4, 5])),
		WireView.look({"pickaxe": "neon", "room": "christmas", "pickaxe_deploy": "spin"}, 2),
		WireMarket.rates(true, {"stone": -1.0, "copper": 0.25, "mithril": 2.0}), WireMarket.rates(false, {}),
		WireMarket.sales(["stone", "iron"], {"copper": [40, 260.0], "gold": [3, 96.0]}), WireMarket.sales([], {}),
		WireRank.rank(45, true, Vector2(12.5, -3.0), 1250.0), WireRank.rank(1, false, Vector2.ZERO, -3.5e9),
		WireClimb.climb(WireClimb.Step.FLOOR, -10, 1), WireClimb.climb(WireClimb.Step.FALL, -33, 3)]


func _roundtrips() -> void:
	var p := Pose.new()
	p.seq = 7
	p.pos = Vector3(1.23, -0.5, 20.0)
	p.yaw = 1.0
	p.pitch = 0.3
	p.tool = 3
	p.on_floor = false
	p.in_cabin = true
	p.acting = true
	p.riding = true
	p.emote = 4
	p.strikes = 7
	p.trial = 0x85
	p.glasses = true
	p.rules = true
	p.poke = 27
	p.settled = true
	var q := Pose.new()
	if (not Wire.read_pose(Wire.pose(p), q) or q.seq != 7 or not q.pos.is_equal_approx(p.pos)
			or absf(q.yaw - 1.0) > 0.001 or absf(q.pitch - 0.3) > 0.02 or q.tool != 3 or not q.in_cabin or q.on_floor
			or not q.acting or q.inspecting or not q.riding or q.emote != 4 or q.strikes != 3 or q.trial != 0x85 or not q.glasses
			or not q.rules or q.poke != 27 or not q.settled):
		_fail("aller-retour POSE", Wire.pose(p))
	var st := Wire.read_status(Wire.status(1234.5, {"iron": 3}, {"stone": 70}, 0.5))
	if st.is_empty() or st.money != 1234.5 or st.bag != {"iron": 3} or st.storage != {"stone": 70} \
			or absf(st.fill - 0.5) > 0.01:
		_fail("aller-retour STATUS", PackedByteArray())
	var full := []  # la plus grosse grille : 13 × 13, piles de 5
	for i in Wire.MAX_GRID * Wire.MAX_GRID:
		full.append([[1, 2], [2, 3], [3, 4], [4, 5], [5, 6]])
	var big := Wire.grid(-30, 3, Wire.MAX_GRID, full)
	var gb := Wire.read_grid(big)
	if big.size() > Wire.MAX_SIZE or gb.is_empty() or gb.n != Wire.MAX_GRID or gb.cells[168] != full[168]:
		_fail("aller-retour GRID 13 × 13 × 5", big)
	var g := Wire.read_grid(Wire.grid(-3, 1, 2, [[[1, 9]], [], [[2, 0], [3, 255]], []]))
	if g.is_empty() or g.floor != -3 or g.n != 2 or g.cells != [[[1, 9]], [], [[2, 0], [3, 255]], []]:
		_fail("aller-retour GRID", PackedByteArray())
	var fr := WireView.read_frags(WireView.frags(9, [[42, Vector3(0.5, 1, -2), 3]]))
	if fr.is_empty() or fr.seq != 9 or fr.items[0][0] != 42 or not fr.items[0][1].is_equal_approx(Vector3(0.5, 1, -2)):
		_fail("aller-retour FRAGS", PackedByteArray())
	var v := WireView.read_view(WireView.view(Wire.View.BOSS, -10, -9, 255))
	if v.is_empty() or v.state != Wire.View.BOSS or v.floor != -10 or v.target != -9 or v.scramble != 255:
		_fail("aller-retour VIEW", PackedByteArray())
	var li := WireView.read_lift(WireView.lift(0.25, 1.0, -123.45, -7, "-1a2"))
	if li.is_empty() or li.entry != "-12" or li.shown != -7 or absf(li.cabin_y + 123.5) > 0.06 or absf(li.doors - 0.25) > 0.01:
		_fail("aller-retour LIFT", PackedByteArray())
	if Wire.read_trial(Wire.trial(PackedByteArray([2, 0, 1]))) != PackedByteArray([2, 0, 1]):
		_fail("aller-retour TRIAL", PackedByteArray())
	var forced := Wire.trial(PackedByteArray([2, 0, 1]), 3)
	if Wire.read_trial(forced) != PackedByteArray([2, 0, 1]) or Wire.trial_level(forced) != 3:
		_fail("aller-retour TRIAL imposé", forced)
	for bad in [[Wire.TRIAL, 2, 0, 0], [Wire.TRIAL, 2, 0, 2], [Wire.TRIAL, 0], [Wire.TRIAL, 3, 0, 1], [Wire.TRIAL, 2, 0, 1, 4], [Wire.TRIAL, 2, 0, 1, 1, 1]]:
		if Wire.valid(PackedByteArray(bad)):
			_fail("ordre d'épreuves invalide accepté", PackedByteArray(bad))
	var mk := WireMarket.read_rates(WireMarket.rates(true, {"stone": -1.0, "copper": 0.25}))
	if mk.is_empty() or not mk.turn or mk.x.size() != 2 or absf(mk.x.copper - 0.25) > 0.0001 or mk.x.stone != -1.0:
		_fail("aller-retour MARKET", PackedByteArray())
	var sa := WireMarket.read_sales(WireMarket.sales(["iron"], {"copper": [40, 260.0]}))
	if sa.is_empty() or sa.reach != ["iron"] or sa.sold.copper != [40, 260.0]:
		_fail("aller-retour SALES", PackedByteArray())
	var dup := WireMarket.rates(false, {"stone": 0.0})
	dup.append_array(dup.slice(3))
	dup[2] = 2
	var high := WireMarket.rates(false, {"stone": 0.0})
	high.encode_s16(4, 30000)
	var far := WireMarket.sales([], {})
	far.encode_u32(1, 0xFFFFFFFF)
	for bad in [dup, high, far]:
		if Wire.valid(bad):
			_fail("cours du marché invalide accepté", bad)
	var rk := WireRank.read_rank(WireRank.rank(0x85, true, Vector2(12.5, 3.0), 98765.25))
	if rk.is_empty() or rk.key != 5 or not rk.won or absf(rk.score.x - 12.5) > 0.001 or absf(rk.score.y - 3.0) > 0.001 \
			or absf(rk.stake - 98765.25) > 0.001:
		_fail("aller-retour RANK", PackedByteArray())
	var nan := WireRank.rank(5, false, Vector2.ZERO, 0.0)
	nan.encode_float(3, NAN)
	var zero := WireRank.rank(5, false, Vector2.ZERO, 0.0)
	zero[1] = 0
	var two := WireRank.rank(5, false, Vector2.ZERO, 0.0)
	two[2] = 2
	var rich := WireRank.rank(5, false, Vector2.ZERO, 0.0)
	rich.encode_double(11, 1e300)
	var inf := WireRank.rank(5, false, Vector2.ZERO, 0.0)
	inf.encode_double(11, INF)
	for bad in [nan, zero, two, rich, inf, WireRank.rank(5, true, Vector2.ZERO, 0.0).slice(0, 18)]:
		if Wire.valid(bad):
			_fail("résultat d'épreuve invalide accepté", bad)
	var cl := WireClimb.read_climb(WireClimb.climb(WireClimb.Step.SURFACE, 0, 2))
	if cl.is_empty() or cl.step != WireClimb.Step.SURFACE or cl.floor != 0 or cl.phase != 2:
		_fail("aller-retour CLIMB", PackedByteArray())
	var step := WireClimb.climb(WireClimb.Step.FLOOR, -5, 1)
	step[1] = 3
	var above := WireClimb.climb(WireClimb.Step.FLOOR, -5, 1)
	above.encode_s8(2, 5)
	var deep := WireClimb.climb(WireClimb.Step.FLOOR, -5, 1)
	deep.encode_s8(2, -120)
	var p0 := WireClimb.climb(WireClimb.Step.FLOOR, -5, 1)
	p0[3] = 0
	for bad in [step, above, deep, p0, WireClimb.climb(WireClimb.Step.FLOOR, -5, 1).slice(0, 3)]:
		if Wire.valid(bad):
			_fail("avancée invalide acceptée", bad)
	var lists := WireView.look_lists()
	var worn := {}
	for k in lists:
		worn[k] = lists[k][-1]
	var lk := WireView.read_look(WireView.look(worn, 1))
	if lk.is_empty() or lk.tier != 1 or lk.skins != worn:
		_fail("aller-retour LOOK", PackedByteArray())
	var bad_look := WireView.look(worn, 0)
	bad_look[3] = 200
	if Wire.valid(bad_look):
		_fail("skin hors liste accepté", bad_look)
	var clock := NetClock.new()
	var t0 := clock.stamp(65500)
	if absf(clock.stamp(36) - t0 - 0.072) > 0.0001 or clock.stamp(65400) >= t0:
		_fail("horloge déroulée", PackedByteArray())
	if not Wire.newer(0, 65535) or Wire.newer(65535, 0) or Wire.newer(5, 5):
		_fail("séquences", PackedByteArray())


## Cas connus : places, identifiants, texte rendu inerte.
func _fixed() -> void:
	var seats := Seating.ring([3, 1] as Array[int], [1, 2, 3] as Array[int])
	if seats != [3, 1, 2] or Seating.sides(seats, 1) != [3, 2] or Seating.sides(seats, 3) != [2, 1]:
		_fail("anneau", PackedByteArray())
	if Seating.sides([5, 6] as Array[int], 5) != [0, 6] or Seating.sides([5, 6] as Array[int], 6) != [5, 0]:
		_fail("places à deux", PackedByteArray())
	if Seating.decode("12,abc,-4,12,+5, 7,0012,99999999999999999999") != [12]:
		_fail("liste d'identifiants", PackedByteArray())
	if HoloPalette.decode_favorites("3,17,8,4") != [3, 17, 8] or HoloPalette.decode_favorites("-1,5,5,+2") != [5] or HoloPalette.decode_favorites("30,1, 7,2") != [1, 2] or not HoloPalette.decode_favorites("1,2,3,4,5,6").is_empty():
		_fail("favorites de couleur", PackedByteArray())
	if HoloPalette.decode("12:3,13:3,14:31,abc:2,15:04,16:-1,12:5") != {12: 3, 15: 4}:
		_fail("attribution des couleurs", PackedByteArray())
	if SafeText.clean("a\u202Eb\n c\u200B\u0007d", 24) != "ab c d" or SafeText.clean("x".repeat(50), 24).length() != 25:
		_fail("nettoyage du texte", PackedByteArray())


func _mutate(base: PackedByteArray, rng: RandomNumberGenerator) -> PackedByteArray:
	var b := base.duplicate()
	match rng.randi() % 6:
		0:  # tronqué
			b.resize(rng.randi() % (b.size() + 1))
		1:  # allongé
			for _k in rng.randi_range(1, 8):
				b.append(rng.randi() & 0xFF)
		2:  # octets changés
			for _k in rng.randi_range(1, 4):
				if not b.is_empty():
					b[rng.randi() % b.size()] = rng.randi() & 0xFF
		3:  # n'importe quoi
			b = PackedByteArray()
			for _k in rng.randi() % 1300:
				b.append(rng.randi() & 0xFF)
		4:  # type changé
			if not b.is_empty():
				b[0] = rng.randi() & 0xFF
	return b


func _random_text(rng: RandomNumberGenerator) -> String:
	const POOLS := [[0x1, 0x1F], [0x20, 0x7E], [0x7F, 0x9F], [0x300, 0x36F], [0x200B, 0x200F], [0x202A, 0x202E],
		[0x2066, 0x2069], [0xE000, 0xFFFD], [0x10000, 0x10FFFF], [0x30, 0x39], [0x2C, 0x2C]]
	var s := ""
	for _k in rng.randi() % 200:
		var pool: Array = POOLS[rng.randi() % POOLS.size()]
		s += String.chr(rng.randi_range(pool[0], pool[1]))
	return s


func _fail(what: String, data: PackedByteArray) -> void:
	_fails += 1
	if _fails <= 20:
		print("ÉCHEC net_fuzz : %s %s" % [what, data.hex_encode().left(80)])
