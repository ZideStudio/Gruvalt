class_name TerminalMissionRow
extends RefCounted
## Ligne d'une mission (TerminalMissions) : étoile de suivi, icône (pastille si elle est nouvelle ou finie), nom d'une
## globale et intitulé, récompense, puis la jauge et son compte, que « RÉCLAMER » remplace une fois finie (grisé, avec sa
## raison, si pépites ou bonus ne peuvent pas partir ici). Toute la ligne porte sa description, et un clic dessus réclame
## aussi. Prime de l'étage : cerclée d'or. Réclamée : estompée, « RÉCLAMÉE » à la place du bouton. À venir : son étage à droite.

const FILL := Color(0.45, 0.95, 0.5)
const EMPTY := Color(1, 1, 1, 0.15)
const GOLD := Color(1.0, 0.85, 0.3)
const CLAIMED_ALPHA := 0.4
const ACTION := 64.0  # largeur de la jauge, ou du bouton : la récompense s'aligne contre, l'intitulé prend le reste
const BAR_SIZE := Vector2(ACTION, 4)


static func add(t: Terminal, box: Control, m: Dictionary) -> void:
	var finished := Missions.done(m)
	var why := Missions.blocked(t.world, m) if finished else ""
	var claimable := finished and why.is_empty()
	var prime: bool = m.kind == FloorMissions.PRIME
	var line := Button.new()  # toute la ligne : un clic réclame, comme le bouton
	line.custom_minimum_size.y = 22
	line.flat = not claimable and not prime
	line.disabled = not claimable
	if claimable:
		line.add_theme_stylebox_override("normal", TerminalKit.box(Color(0.08, 0.32, 0.2), GOLD if prime else Color(FILL, 0.6)))
		line.add_theme_stylebox_override("hover", TerminalKit.box(Color(0.12, 0.45, 0.28), GOLD if prime else FILL))
		line.pressed.connect(func(): _claim(t, line, m))
	elif prime:
		line.add_theme_stylebox_override("disabled", TerminalKit.box(Color(GOLD, 0.1), Color(GOLD, 0.55)))
	box.add_child(line)
	var row := _row(line)
	_star(t, row, m)
	var icon := _icon(row, m)
	if t.news.see("mission:%d" % int(m.id), 2 if finished else 1):
		t.news.dot(line, icon, "mission:%d" % int(m.id), 3.0)
	_name(t, row, m)
	UiKit.rich(row, TerminalMissions.reward_text(m), Terminal.ICON)
	if not finished:
		_gauge(row, TerminalMissions.count(m), TerminalMissions.progress(m), GOLD if prime else FILL)
	else:
		var claim := Button.new()
		claim.custom_minimum_size.x = ACTION
		row.add_child(claim)
		claim.text = t.tr("CLAIM")
		claim.disabled = not claimable
		if not why.is_empty():
			t.describe(claim, t.tr(why))
		claim.pressed.connect(func(): _claim(t, line, m))
	t.describe(line, _desc(t, m))  # après l'étoile et le bouton : la première description visée l'emporte


## Mission réclamée (d'étage : Journal.claimed ; globale : Feats.last), sans étoile ni clic.
static func add_claimed(t: Terminal, box: Control, m: Dictionary) -> void:
	var line := Control.new()
	line.modulate.a = CLAIMED_ALPHA
	box.add_child(line)
	var row := _row(line)
	_gap(row, 18.0)  # la place de l'étoile
	_icon(row, m)
	_name(t, row, m)
	if m.has("pay"):  # une globale ne garde pas le sien
		UiKit.rich(row, TerminalMissions.reward_text(m), Terminal.ICON)
	var done := Label.new()
	done.text = t.tr("MISSION_CLAIMED")
	done.custom_minimum_size.x = ACTION
	done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	done.modulate = FILL
	row.add_child(done)
	t.describe(line, _desc(t, m))


## Mission globale à venir : brouillée, avec l'étage où elle s'ouvre ; une série déjà commencée garde son nom.
static func add_locked(t: Terminal, box: Control, id: String) -> void:
	var j := GameState.journal
	var k := Feats.claimed(j, id)
	var m := Feats.entry(id, k)
	var at := Feats.next_at(j, id)
	var row := _row(box)
	_gap(row, 18.0)
	UiKit.icon(row, "lock", 14, TerminalKit.LOCKED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var own := TerminalMissions.name(t, m)
	if k > 0:
		_label(row, own, TerminalKit.DIM)
		Scramble.make(row, TerminalMissions.task(t, m))
	else:
		Scramble.make(row, "%s %s" % [own, TerminalMissions.task(t, m)])
	UiKit.spacer(row)
	if at != Feats.TOOL:
		_label(row, (t.tr("FEAT_AT") % at).to_upper(), TerminalKit.DIM)
	_gap(row, 4.0)
	t.describe(row, t.tr("FEAT_TOOL") if at == Feats.TOOL else t.tr("FEAT_LOCKED") % at)


## Rangée d'une ligne, sur toute sa surface.
static func _row(line: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 2
	row.offset_right = -2
	return row


static func _gap(row: Control, width: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)


static func _label(row: Control, text: String, c: Color) -> void:
	var l := Label.new()
	l.text = text
	l.modulate = c
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)


static func _icon(row: Control, m: Dictionary) -> Control:
	var icon := UiKit.icon(row, TerminalMissions.ICONS.get(m.kind, "missions"), 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


## Nom de la mission globale, puis ce qu'elle demande : rognés s'ils débordent, plutôt que de pousser la récompense dehors.
static func _name(t: Terminal, row: Control, m: Dictionary) -> void:
	var frame := Control.new()
	frame.clip_contents = true
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var own := TerminalMissions.name(t, m)
	var task := TerminalMissions.task(t, m)
	if not own.is_empty():
		_label(line, own, TerminalKit.LINE if not task.is_empty() else Color.WHITE)
	if not task.is_empty():
		UiKit.rich(line, task, Terminal.ICON)


static func _gauge(row: Control, count: String, k: float, fill: Color) -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var l := Label.new()
	l.text = count
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	col.add_child(bar(k, BAR_SIZE, fill))


## Réclame m ; la page se refait, ses lignes glissent à leur nouvelle place (TerminalMissions.remember, landed).
static func _claim(t: Terminal, line: Control, m: Dictionary) -> void:
	TerminalMissions.remember(t, line)
	Missions.claim(t.world, m)
	TerminalMissions.landed(t, m)
	t.world.sfx.ui("upgrade", -6.0)
	t._queue(2)


## Jauge : un fond et sa part remplie.
static func bar(k: float, size: Vector2, fill := FILL) -> Control:
	var back := ColorRect.new()
	back.color = EMPTY
	back.custom_minimum_size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var front := ColorRect.new()
	front.color = fill
	front.size = Vector2(size.x * clampf(k, 0.0, 1.0), size.y)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(front)
	return back


## Étoile : pleine si épinglée ; plus d'étoile libre, les vides sont grisées.
static func _star(t: Terminal, row: Control, m: Dictionary) -> void:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(18, 18)
	var full := Missions.pinned().size() >= int(Missions.cfg().pins)
	b.disabled = not m.pin and full
	var i := Icon.new("star_full" if m.pin else "star", Color(0.85, 0.9, 1) if not b.disabled else TerminalKit.LOCKED)
	b.add_child(i)
	i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.pressed.connect(func() -> void:
		m.pin = not m.pin
		GameState.save_game()
		GameState.journal.changed.emit())
	row.add_child(b)
	t.describe(b, t.tr("UNPIN" if m.pin else ("PINS_FULL" if full else "PIN")))


## Barre du bas : le défi d'un exploit, d'où vient le compte d'une série, ce que vaut la prime, la distance d'où vendre ;
## puis le bonus offert.
static func _desc(t: Terminal, m: Dictionary) -> String:
	var gift := Feats.bonus(m)
	var out := ""
	if m.feat:
		out = t.tr("FEAT_SERIES") if Feats.series(m.fid) else TerminalMissions.dare(t, m)
	elif m.kind == FloorMissions.PRIME:
		out = t.tr("FLOOR_ALL_DESC")
	elif m.kind in ["trick", "throw"]:
		out = TerminalMissions.dare(t, m)
	elif m.kind in MissionPace.KINDS:
		out = t.tr("MISSION_BEST")
	else:
		out = t.tr("MISSION_REWARD_RAIN" if int(m.pay.count) > 0 else "MISSION_REWARD_MONEY")
	if gift.is_empty():
		return out
	var time := float(Bonuses.cfg(gift).get("time", 0.0)) * float(Missions.cfg().bonus_time)
	var what := t.tr(Bonuses.title(gift)).to_upper()
	return out + " · " + (t.tr("MISSION_BONUS") % [what, roundi(time)] if time > 0.0 else t.tr("MISSION_BONUS_VEIN") % what)
