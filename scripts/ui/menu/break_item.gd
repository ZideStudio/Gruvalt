class_name BreakItem
## Entrée de menu « cassable » : chaque clic l'entame un peu plus (des morceaux en blocs de pixels manquent et volent
## en éclats depuis leur place, le coup de pioche sonne plus lourd, la secousse grandit), le dernier la casse pour de
## bon (tout le reste vole, poussière) et déclenche l'action. Coups : méta `break_hits` du contrôle (HITS sinon).
## Entamée, elle se régénère au bout de 2 s. Un texte simple (Label, sans action : le logo de l'accueil) se reforme
## RESPAWN_AFTER après sa casse. Morceaux et shader : BreakPieces.

const REGEN_AFTER := 2.0
const RESPAWN_AFTER := 3.0
const HITS := 2
const WORN := 0.7  # part de morceaux manquants juste avant le dernier coup
const MAX_PIECES := 320  # éclats d'un coup au plus (tirés au hasard parmi les blocs retirés)
const DUST := 0.18  # poussière de la casse par pixel de largeur du texte
const SHARDS := 0.55  # éclats de la casse sans instantané, par pixel de largeur


## Remplace l'action directe d'un bouton par le cycle des coups ; fn invalide : rien à déclencher, le texte se reforme.
static func attach(b: Control, fn: Callable, menu: PauseMenu) -> void:
	var pix := BreakPieces.pix_of(b)
	b.material = BreakPieces.material(pix)
	var mats: Array[ShaderMaterial] = [b.material]
	for c in b.get_children():
		if c is Label:  # ombre portée : mêmes morceaux, à sa place
			c.material = BreakPieces.material(pix, c.position)
			mats.append(c.material)
	b.mouse_entered.connect(BreakPieces.snapshot.bind(b))
	var hits: int = maxi(2, b.get_meta("break_hits", HITS))
	var state := {"hits": 0, "done": false, "gen": 0, "dmg": 0.0}
	var hit := func():
		if state.done:
			return
		BreakPieces.snapshot(b)
		state.hits += 1
		state.gen += 1
		var k: int = state.hits
		var from: float = state.dmg
		if k < hits:
			state.dmg = WORN * k / (hits - 1)
			menu.world.sfx.ui("hit_%d" % clampi(k, 1, Sfx.HITS), -5.0 + 2.0 * k / hits)
			_dmg(b, mats, state.dmg, 0.05)
			_jolt(b, float(k) / (hits - 1))
			_fly(b, menu, from, state.dmg, float(k) / hits)
			var gen: int = state.gen
			b.create_tween().tween_interval(REGEN_AFTER).finished.connect(func():
				if state.hits > 0 and not state.done and state.gen == gen:
					_reset(b, mats, state))
		else:
			state.done = true
			state.dmg = 1.0
			menu.world.sfx.ui("break", -6.0)
			_dmg(b, mats, 1.0, 0.0)
			_fly(b, menu, from, 1.0, 1.0)
			_dust(b, menu)
			if fn.is_valid():
				b.create_tween().tween_interval(0.3).finished.connect(fn)
			else:
				b.create_tween().tween_interval(RESPAWN_AFTER).finished.connect(func():
					state.done = false
					_reset(b, mats, state))
	if b is BaseButton:
		b.pressed.connect(hit)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				hit.call())


static func _reset(b: Control, mats: Array[ShaderMaterial], state: Dictionary) -> void:
	state.hits = 0
	state.dmg = 0.0
	_dmg(b, mats, 0.0, 0.4)
	_pop(b)


static func _dmg(b: Control, mats: Array[ShaderMaterial], v: float, t: float) -> void:
	var cur = mats[0].get_shader_parameter("damage")
	var from: float = cur if cur != null else 0.0
	var set_all := func(d: float):
		for m in mats:
			m.set_shader_parameter("damage", d)
	if t <= 0.0:
		set_all.call(v)
	else:
		b.create_tween().tween_method(set_all, from, v, t)


## Les blocs retirés par ce coup partent de leur place, chassés loin du point frappé (force : de 0 à 1).
static func _fly(b: Control, menu: PauseMenu, from: float, to: float, force: float) -> void:
	var at := b.get_global_mouse_position()
	var r := b.get_global_rect()
	if not r.has_point(at):
		at = r.get_center()
	var list := BreakPieces.removed(b, from, to)
	if list.is_empty():  # pas encore d'instantané : éclats d'autrefois
		if to >= 1.0:
			menu.cursor.shatter(r, b.get_theme_color("font_color"), clampi(roundi(r.size.x * SHARDS), 40, 110))
		else:
			menu.cursor.burst(at, b.get_theme_color("font_color"), 4 + roundi(force * 8), 60.0 + 40.0 * force)
		return
	if list.size() > MAX_PIECES:
		list.shuffle()
		list.resize(MAX_PIECES)
	var xf := b.get_global_transform()
	for p in list:
		p[0] = xf * p[0]
	menu.cursor.bits.pieces(list, at, BreakPieces.pix_of(b) * xf.get_scale().x, force)


static func _dust(b: Control, menu: PauseMenu) -> void:
	var r := b.get_global_rect()
	menu.cursor.bits.dust(r, b.get_theme_color("font_color"), clampi(roundi(r.size.x * DUST), 10, 50))


## Secousse du texte au coup, plus forte à mesure (force : de 0 à 1).
static func _jolt(b: Control, force: float) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var a := 0.03 + 0.05 * force
	var t := b.create_tween()
	t.tween_property(b, "rotation", a, 0.04)
	t.tween_property(b, "rotation", -a * 0.7, 0.05)
	t.tween_property(b, "rotation", a * 0.3, 0.05)
	t.tween_property(b, "rotation", 0.0, 0.06)


## Rebond d'échelle à la régénération.
static func _pop(b: Control) -> void:
	b.pivot_offset = Vector2(0, b.size.y / 2)
	var t := b.create_tween()
	t.tween_property(b, "scale", Vector2.ONE * 1.1, 0.12)
	t.tween_property(b, "scale", Vector2.ONE, 0.15)
