class_name TerminalMissionRow
extends RefCounted
## Ligne d'une mission (TerminalMissions) : étoile de suivi, icône (pastille si elle est nouvelle ou finie), intitulé,
## jauge et compte, récompense, puis « RÉCLAMER » une fois finie (grisé, avec sa raison, si la pluie ne peut pas tomber
## ici). Toute la ligne porte sa description, et un clic dessus réclame aussi. Mission globale déjà réclamée :
## estompée, jauge pleine, « RÉCLAMÉE » à la place du bouton ; contrat réclamé : pareil, jusqu'au prochain tirage.

const FILL := Color(0.45, 0.95, 0.5)
const EMPTY := Color(1, 1, 1, 0.15)
const CLAIMED_ALPHA := 0.4


static func add(t: Terminal, box: Control, m: Dictionary) -> void:
	var finished := Missions.done(m)
	var why := Missions.blocked(t.world, m) if finished else ""
	var claimable := finished and why.is_empty()
	var line := Button.new()  # toute la ligne : un clic réclame, comme le bouton
	line.custom_minimum_size.y = 22
	line.flat = not claimable
	line.disabled = not claimable
	if claimable:
		line.add_theme_stylebox_override("normal", TerminalKit.box(Color(0.08, 0.32, 0.2), Color(0.45, 0.95, 0.5, 0.6)))
		line.add_theme_stylebox_override("hover", TerminalKit.box(Color(0.12, 0.45, 0.28), Color(0.45, 0.95, 0.5)))
		line.pressed.connect(func(): _claim(t, line, m))
	box.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 2
	row.offset_right = -2
	_star(t, row, m)
	var icon := UiKit.icon(row, TerminalMissions.ICONS.get(m.kind, "missions"), 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if t.news.see("mission:%d" % int(m.id), 2 if finished else 1):
		t.news.dot(line, icon, "mission:%d" % int(m.id), 3.0)
	var name := UiKit.rich(row, TerminalMissions.title(t, m), Terminal.ICON)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_contents = true
	var gauge := VBoxContainer.new()
	gauge.alignment = BoxContainer.ALIGNMENT_CENTER
	gauge.add_theme_constant_override("separation", 0)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gauge)
	var count := Label.new()
	count.text = TerminalMissions.count(m)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gauge.add_child(count)
	gauge.add_child(bar(float(m.n) / maxf(1.0, float(m.goal)), BAR_SIZE))
	var reward := UiKit.rich(row, TerminalMissions.reward_text(m), Terminal.ICON)
	reward.custom_minimum_size.x = 84
	reward.alignment = BoxContainer.ALIGNMENT_END
	if not finished:  # la place du bouton, vide : les colonnes restent alignées
		var gap := Control.new()
		gap.custom_minimum_size.x = 64
		row.add_child(gap)
	else:
		var claim := Button.new()
		claim.custom_minimum_size.x = 64
		row.add_child(claim)
		claim.text = t.tr("CLAIM")
		claim.disabled = not claimable
		if not why.is_empty():
			t.describe(claim, t.tr(why))
		claim.pressed.connect(func(): _claim(t, line, m))
	t.describe(line, _desc(t, m))  # après l'étoile et le bouton : la première description visée l'emporte


## Mission globale réclamée (id), refaite d'après la config pour sa ligne.
static func feat_view(id: String) -> Dictionary:
	var goal := Missions.feat_goal(id)
	return {"feat": true, "fid": id, "kind": Missions.feat_kind(id), "goal": goal, "n": goal, "detail": "",
		"rain": Missions.feat_reward(id).has("ore")}


## Mission réclamée (contrat de Journal.claimed, ou feat_view) : sa ligne, estompée, sans étoile ni clic.
static func add_claimed(t: Terminal, box: Control, m: Dictionary) -> void:
	var line := Control.new()
	line.modulate.a = CLAIMED_ALPHA
	box.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 2
	row.offset_right = -2
	var star := Control.new()  # la place de l'étoile : colonnes alignées
	star.custom_minimum_size.x = 18
	row.add_child(star)
	UiKit.icon(row, TerminalMissions.ICONS.get(m.kind, "missions"), 16).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := UiKit.rich(row, TerminalMissions.title(t, m), Terminal.ICON)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_contents = true
	var gauge := VBoxContainer.new()
	gauge.alignment = BoxContainer.ALIGNMENT_CENTER
	gauge.add_theme_constant_override("separation", 0)
	row.add_child(gauge)
	var count := Label.new()
	count.text = TerminalMissions.count(m)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gauge.add_child(count)
	gauge.add_child(bar(1.0, BAR_SIZE))
	var reward := UiKit.rich(row, TerminalMissions.reward_text(m), Terminal.ICON)
	reward.custom_minimum_size.x = 84
	reward.alignment = BoxContainer.ALIGNMENT_END
	var done := Label.new()
	done.text = t.tr("MISSION_CLAIMED")
	done.custom_minimum_size.x = 64
	done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	done.modulate = FILL
	row.add_child(done)
	t.describe(line, _desc(t, m))


## Réclame m ; la page se refait, ses lignes glissent à leur nouvelle place (TerminalMissions.remember).
static func _claim(t: Terminal, line: Control, m: Dictionary) -> void:
	var key := "m:%d" % int(m.id)
	TerminalMissions.remember(t, line, key, "done:" + str(m.get("fid", m.kind)) if m.feat else "done:" + key)
	Missions.claim(t.world, m)
	t.world.sfx.ui("upgrade", -6.0)
	t._queue(2)


const BAR_SIZE := Vector2(54, 4)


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


static func _desc(t: Terminal, m: Dictionary) -> String:
	if TerminalMissions.named(m):  # la difficulté (tier) reste interne
		return t.tr("FEAT_" + str(m.kind).to_upper() + "_DESC")
	return t.tr("MISSION_REWARD_RAIN" if m.rain else "MISSION_REWARD_MONEY")
