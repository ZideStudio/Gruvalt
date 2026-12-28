class_name ConsoleSpectate
extends RefCounted
## Console `net spectate` : trafic par type de message depuis le dernier appel (messages et octets par seconde, reçus
## et envoyés), temps de rendu de la vue d'un joueur regardé (SpectateView) et de la vue principale, palier de rendu.
## La mesure des viewports ne s'allume qu'au premier appel (elle a un petit coût).

const NAMES := {Wire.PING: "ping", Wire.PONG: "pong", Wire.POSE: "pose", Wire.STATUS: "status", Wire.GRID: "grid",
	Wire.GRID_CELL: "cell", Wire.FRAGS: "frags", Wire.WATCH: "watch", Wire.UNWATCH: "unwatch", Wire.VIEW: "view",
	Wire.LIFT: "lift", Wire.TRIAL: "trial", Wire.LOOK: "look", Wire.RANK: "rank", Wire.CLIMB: "climb"}

static var _last := {}
static var _at := 0.0
static var _measured := {}  ## RID des viewports déjà mesurés


static func report(w: MineFloor) -> String:
	var now := Time.get_ticks_msec() / 1000.0
	var dt := maxf(now - _at, 0.001) if _at > 0.0 else 0.0
	var lines := PackedStringArray()
	lines.append("Trafic par type%s : reçu msg/s · o/s | envoyé msg/s · o/s" % ("" if dt > 0.0 else " (rappeler pour les débits)"))
	var traffic := Net.guard.traffic
	var keys := traffic.keys()
	keys.sort()
	for k in keys:
		var t: PackedInt64Array = traffic[k]
		var old: PackedInt64Array = _last.get(k, PackedInt64Array([0, 0, 0, 0]))
		if dt > 0.0:
			lines.append("  %s : %.1f · %d | %.1f · %d" % [NAMES.get(k, str(k)), (t[0] - old[0]) / dt,
				roundi((t[1] - old[1]) / dt), (t[2] - old[2]) / dt, roundi((t[3] - old[3]) / dt)])
		else:
			lines.append("  %s : %d msg · %d o | %d msg · %d o" % [NAMES.get(k, str(k)), t[0], t[1], t[2], t[3]])
		_last[k] = t.duplicate()
	_at = now
	lines.append("Spectateurs de notre caméra : %d" % w.feed.watchers.size())
	lines.append("Vue principale : %s" % _time(w.get_viewport().get_viewport_rid()))
	var sv: SpectateView = w.board.spectate if is_instance_valid(w.board) else null
	if not is_instance_valid(sv):
		lines.append("Aucun joueur regardé")
	else:
		lines.append("Vue de %s : %s · %s" % [Net.name_of(sv.id), _time(sv.vp.get_viewport_rid()), sv.render_info()])
	return "\n".join(lines)


static func _time(rid: RID) -> String:
	if not _measured.has(rid):
		_measured[rid] = true
		RenderingServer.viewport_set_measure_render_time(rid, true)
		return "mesure lancée"
	return "CPU %.2f ms · GPU %.2f ms" % [RenderingServer.viewport_get_measured_render_time_cpu(rid),
		RenderingServer.viewport_get_measured_render_time_gpu(rid)]
