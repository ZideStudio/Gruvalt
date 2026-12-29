class_name TerminalMissions
extends RefCounted
## Page Missions du terminal (débloquée au -8 de la phase 1) : deux sous-onglets, Missions d'étage et Missions globales, en
## une liste qui défile (position gardée quand la page se refait) : étoile de suivi (pleine une fois épinglée, « pins » au
## plus, sur le grand écran : BoardMissions), icône, intitulé, récompense (et bonus offert), jauge ; « RÉCLAMER » une fois finie.
## Ordre : à réclamer, épinglées, puis les plus avancées ; la prime de l'étage ferme sa liste, mise en valeur. En haut à
## droite, l'étage et ses missions finies. Globales : puis celles à venir, avec leur étage (Feats.next_at : une série commencée
## garde son nom, le reste est brouillé). Tout en bas, estompées : les réclamées (de l'étage : Journal.claimed). Une
## réclamation fait glisser les lignes vers leur nouvelle place (flip). En bas : les étoiles déjà prises (★ X/3).

const ICONS := {"break": "pickaxe", "break_ore": "pickaxe", "sell_ore": "collector", "store_ore": "crate", "earn": "bill",
	"clear": "cube", "trial": "target", "spin": "slot", "roombot": "roombot", "scoop": "bucket", "buy": "upgrade",
	"trick": "throw", "ride": "roombot", "throw": "glove", "rush": "pickaxe", "burst": "collector", "floor_all": "star_full",
	"sell": "collector", "store": "crate", "boss": "boss", "short": "up", "floors": "missions", "full": "vacuum",
	"jackpot": "slot", "boss_fast": "speed", "boss_clean": "boss", "streak": "target", "echo_clean": "target",
	"lasers_clean": "target", "bonuses": "bonus_star", "trials_all": "target", "all_ores": "records",
	"group_trial": "room", "gold": "medal_1", "podium": "medal_3"}
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const FLIP_TIME := 0.45


static func build(t: Terminal) -> void:
	t.news.see("page:missions")
	var j := GameState.journal
	var feats := t.sub == "feats"
	t.tail = t.tr("FEATS" if feats else "FLOOR_MISSIONS").to_upper()
	_tabs(t, feats)
	var list := j.missions.filter(func(m): return m.feat == feats)
	list.sort_custom(_before)
	var rows := []  # [clé de la ligne (flip), mission ou id de mission globale]
	for m in list:
		rows.append([key(m), m])
	if feats:
		for id in Missions.cfg().feats:
			if Feats.next_at(j, id) != Feats.NOTHING:
				rows.append(["lock:" + id, id])
		for id in j.feats:  # ordre de réclamation : la dernière tout en bas
			if not Feats.is_open(j, id) and Feats.next_at(j, id) == Feats.NOTHING:
				rows.append(["done:" + id, Feats.last(j, id)])
	else:
		for m in j.claimed:
			rows.append(["done:" + key(m), m])
	var box := TerminalKit.scroller(t.content, 2)
	TerminalKit.keep(t, box, "missions:%s" % feats)
	if rows.is_empty():
		UiKit.label(box, t.tr("NO_MISSIONS"), 10, TerminalKit.DIM)
	for r in rows:
		var slot := Control.new()  # la ligne y glisse (flip) sans que la liste la remette en place
		slot.custom_minimum_size.y = 22
		slot.set_meta("flip", r[0])
		box.add_child(slot)
		if r[0].begins_with("done:"):
			TerminalMissionRow.add_claimed(t, slot, r[1])
		elif r[0].begins_with("lock:"):
			TerminalMissionRow.add_locked(t, slot, r[1])
		else:
			TerminalMissionRow.add(t, slot, r[1])
	_flip(t, box)
	var foot := HBoxContainer.new()
	t.content.add_child(foot)
	TerminalKit.line(t, "%s %d/%d" % [t.tr("PINNED"), Missions.pinned().size(), int(Missions.cfg().pins)], foot).modulate = TerminalKit.DIM.lightened(0.3)
	UiKit.icon(foot, "star_full", 12)


## Les deux sous-onglets ; à droite, l'étage dont on a les missions, et combien sont finies.
static func _tabs(t: Terminal, feats: bool) -> void:
	var pend := TerminalNews.pending(["mission:"])
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	t.content.add_child(top)
	for f in [false, true]:
		var b := Button.new()
		b.text = " %s " % t.tr("FEATS" if f else "FLOOR_MISSIONS").to_upper()
		b.modulate = Color.WHITE if f == feats else Color(1, 1, 1, 0.6)
		b.pressed.connect(func() -> void:
			t.sub = "feats" if f else "floor"
			t.news.leave()
			t._queue(2))
		top.add_child(b)
		if f != feats and GameState.journal.missions.any(func(m): return m.feat == f and "mission:%d" % int(m.id) in pend):
			NotifDot.on(b)
	UiKit.spacer(top)
	var k := FloorMissions.tally()
	if k.y > 0:
		var l := Label.new()
		l.text = (t.tr("FLOOR_TALLY") % [Missions.home_floor(), k.x, k.y]).to_upper()
		l.modulate = TerminalMissionRow.GOLD if k.x >= k.y else TerminalKit.LINE
		top.add_child(l)


static func key(m: Dictionary) -> String:
	return "m:%d" % int(m.id)


## À réclamer, épinglées, les plus avancées ; la prime de l'étage après les autres.
static func _before(a: Dictionary, b: Dictionary) -> bool:
	if Missions.done(a) != Missions.done(b):
		return Missions.done(a)
	if (a.kind == FloorMissions.PRIME) != (b.kind == FloorMissions.PRIME):
		return b.kind == FloorMissions.PRIME
	if bool(a.pin) != bool(b.pin):
		return a.pin
	var pa := progress(a)
	var pb := progress(b)
	return pa > pb if not is_equal_approx(pa, pb) else int(a.id) < int(b.id)


static func progress(m: Dictionary) -> float:
	return clampf(float(m.n) / maxf(1.0, float(m.goal)), 0.0, 1.0)


## Après une réclamation (Terminal.flip : position de chaque ligne avant) : une fois la page mise en page, chaque ligne
## glisse de son ancienne place à la nouvelle ; la mission réclamée (« fade ») s'estompe en même temps.
static func _flip(t: Terminal, box: Control) -> void:
	var before: Dictionary = t.flip
	t.flip = {}
	if before.is_empty():
		return
	var ref: WeakRef = weakref(box)
	box.get_tree().create_timer(0.0).timeout.connect(func() -> void:
		var col: Control = ref.get_ref()
		if not col:
			return
		for slot in col.get_children():
			var id: String = slot.get_meta("flip", "")
			if not before.has(id) or slot.get_child_count() == 0:
				continue
			var line: Control = slot.get_child(0)
			var dy: float = float(before[id]) - slot.position.y
			var fade: bool = id == before.get("fade", "")
			if is_zero_approx(dy) and not fade:
				continue
			var tw := line.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if not is_zero_approx(dy):
				line.position.y = dy
				tw.tween_property(line, "position:y", 0.0, FLIP_TIME)
			if fade:
				var dim := line.modulate.a
				line.modulate.a = 1.0
				tw.tween_property(line, "modulate:a", dim, FLIP_TIME))


## Avant une réclamation : où est chaque ligne de la liste où se trouve line.
static func remember(t: Terminal, line: Control) -> void:
	t.flip = {}
	for slot in line.get_parent().get_parent().get_children():
		if slot.has_meta("flip"):
			t.flip[slot.get_meta("flip")] = slot.position.y


## Mission m réclamée : sa ligne devient celle du palier suivant (ouvert ou à venir), ou s'estompe parmi les réclamées.
static func landed(t: Terminal, m: Dictionary) -> void:
	var j := GameState.journal
	var to := "done:" + key(m)
	if m.feat:
		to = "done:" + str(m.fid)
		if Feats.next_at(j, m.fid) != Feats.NOTHING:
			to = "lock:" + str(m.fid)
		for next in j.missions:
			if next.feat and next.fid == m.fid:
				to = key(next)
	if t.flip.has(key(m)):
		t.flip[to] = t.flip[key(m)]
		t.flip.fade = to if to.begins_with("done:") else ""


## Nom d'une mission globale : « Mineur II », « Gros lot » ; vide pour une mission d'étage.
static func name(t: Node, m: Dictionary) -> String:
	if not m.feat:
		return ""
	var own := t.tr("FEAT_" + str(m.fid).to_upper())
	return "%s %s" % [own, ROMAN[mini(int(m.step), ROMAN.size() - 1)]] if Feats.steps(m.fid).size() > 1 else own


## Ce qu'elle demande (icônes {ore:m}, {bill} comprises) : « Casse 1 500 blocs » ; vide pour un exploit, que son nom
## résume (sa description, en bas de l'écran, le détaille : TerminalMissionRow).
static func task(t: Node, m: Dictionary) -> String:
	return "" if m.feat and not Feats.series(m.fid) else _filled(t.tr("MISSION_" + str(m.kind).to_upper()), m)


## Intitulé court, d'un seul tenant (grand écran, lunettes RA).
static func title(t: Node, m: Dictionary) -> String:
	var out := task(t, m)
	return out if not out.is_empty() else name(t, m)


## Détail d'un exploit, ou d'une mission d'étage vendue de loin.
static func dare(t: Node, m: Dictionary) -> String:
	return _filled(t.tr(("FEAT_%s_DESC" if m.feat else "MISSION_%s_DESC") % str(m.fid if m.feat else m.kind).to_upper()), m)


## Texte d'une mission, ses nombres remplis : {n} le but, {ore} le minerai, {m} la distance, {s} la durée de l'essai.
static func _filled(text: String, m: Dictionary) -> String:
	var c := Missions.cfg()
	var out := text.replace("{n}", UiKit.money(m.goal))
	if m.kind.ends_with("_ore"):
		out = out.replace("{ore}", "{ore:%s}" % m.detail)
	elif m.kind in ["trick", "throw"]:
		out = out.replace("{m}", str(int(c[m.kind + "_range"])))
	elif m.kind in MissionPace.KINDS:
		out = out.replace("{s}", str(int(c.goals[m.kind].time)))
	return out


## Avancée : « 12/30 », grands nombres abrégés comme l'argent (« 57K/120K »).
static func count(m: Dictionary) -> String:
	return "%s/%s" % [UiKit.money(m.n), UiKit.money(m.goal)]


## Récompense affichée : pépites de la pluie, argent, bonus offert (icône, deux fois plus long).
static func reward_text(m: Dictionary) -> String:
	var r := Missions.reward(m)
	var parts := PackedStringArray()
	if int(r.count) > 0:
		parts.append("%d {ore:%s}" % [r.count, r.ore])
	if r.money > 0 or int(r.count) == 0:
		parts.append(UiKit.money(r.money) + " {bill}")
	var gift := Feats.bonus(m)
	if not gift.is_empty():
		parts.append("{bonus:%s} ×%d" % [gift, int(Missions.cfg().bonus_time)])
	return " + ".join(parts)
