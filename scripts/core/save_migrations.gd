class_name SaveMigrations
## Version des sauvegardes et chaîne de migrations : une sauvegarde est remise à la version du jeu, étape par étape
## (une fonction par version, de N à N + 1), avant que GameState n'en lise les champs. Sans champ : version 0.

const CURRENT := 11  ## version écrite par ce jeu ; l'augmenter ajoute une étape à STEPS
const KEY := "save_version"
const TUTORIAL_V6 := [0, 1, 2, 3, 4, 4, 6, 6, 7, 8, 8, 9]  ## étape du tutoriel : ancien index -> nouveau (v6)


## Version d'une sauvegarde lue (0 : écrite avant le versionnage).
static func version(d: Dictionary) -> int:
	return int(d.get(KEY, 0))


## Écrite par une version plus récente du jeu : on ne sait pas la lire sans risquer de la perdre.
static func too_new(d: Dictionary) -> bool:
	return version(d) > CURRENT


## Sauvegarde remise à la version CURRENT (à n'appeler que si too_new() est faux).
static func migrate(d: Dictionary) -> Dictionary:
	var steps := [_v0_to_v1, _v1_to_v2, _v2_to_v3, _v3_to_v4, _v4_to_v5, _v5_to_v6, _v6_to_v7, _v7_to_v8, _v8_to_v9, _v9_to_v10, _v10_to_v11]
	for v in range(maxi(version(d), 0), CURRENT):
		d = steps[v].call(d)
		d[KEY] = v + 1
	return d


## Avant le versionnage : rien à changer, les valeurs par défaut de GameState.load_game couvrent ces sauvegardes.
static func _v0_to_v1(d: Dictionary) -> Dictionary:
	return d


## Cadence propre à chaque pioche (au plus le max de la pioche en main), extracteur remplacé par l'ascenseur : son
## niveau disparaît, sans remboursement.
static func _v1_to_v2(d: Dictionary) -> Dictionary:
	var ups: Dictionary = d.get("upgrades", {})
	if ups.has("swing"):
		ups["swing"] = mini(int(ups.swing), int(Economy.upgrade("swing").max))
	ups.erase("extractor")
	return d


## Les épreuves s'appellent « trial » en interne (avant : « event ») : missions, carnet (faits, totaux, fiches lues) et
## dernière fiche des Tutoriels.
static func _v2_to_v3(d: Dictionary) -> Dictionary:
	if d.get("journal") is Dictionary:
		d["journal"] = _trial(d.journal)
	d["guide"] = _trial(str(d.get("guide", "")))
	return d


## Besoins primaires (Needs) : jauges et records de mini-jeux ajoutés, à zéro pour une partie déjà commencée ; noms
## d'épreuve revus aussi (sans effet s'ils le sont déjà) pour les parties de test écrites avant ce réordonnancement.
static func _v3_to_v4(d: Dictionary) -> Dictionary:
	if not d.has("needs"):
		d["needs"] = {}
		d["records"] = {}
	return _v2_to_v3(d)


## Rééquilibrage : pioche fournie d'emblée (son achat « pick » disparaît), collecteur sans amélioration ni switch
## vente/stockage (prestige, plus tard) ; les autres niveaux ramenés au maximum de leur phase (le seau s'arrête en
## phase 2 : aucun palier en phase 3), sans remboursement. Les nouvelles améliorations du seau partent de 0.
static func _v4_to_v5(d: Dictionary) -> Dictionary:
	d.erase("pull_storage")
	var p := int(d.get("phase", 1))
	if not Economy.has_phase(p):
		p = 1
	var ups: Dictionary = d.get("upgrades", {})
	for id in ups.keys():
		if Economy.data.upgrades.has(id):
			ups[id] = mini(int(ups[id]), Economy.upgrade_max(id, p))
		else:
			ups.erase(id)
	return d


## Ancien nom d'épreuve remplacé, dans une chaîne, et récursivement dans les clés et valeurs d'un tableau ou d'un
## dictionnaire : « event », « events_all », « event_2 », « event:moves », « guide:event:moves ».
static func _trial(v: Variant) -> Variant:
	if v is String:
		var s: String = v
		if s == "event" or s.begins_with("event_") or s.begins_with("events_"):
			return "trial" + s.substr(5)
		if s.begins_with("event:"):
			return "trial:" + s.substr(6)
		return s.replace(":event:", ":trial:")
	if v is Array:
		return (v as Array).map(_trial)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[_trial(k)] = _trial(v[k])
		return out
	return v


## Tutoriel refait : PRICE et ELEVATOR fondus dans STORE et OBJECTIVE, POWER avant EARN. Étape en cours remise sur
## la nouvelle liste (TUTORIAL_V6) ; au-delà, tutoriel fini, inchangé.
static func _v5_to_v6(d: Dictionary) -> Dictionary:
	var t := int(d.get("tutorial", 1000))
	if t >= 0 and t < TUTORIAL_V6.size():
		d.tutorial = TUTORIAL_V6[t]
	return d


## Écho, niveau par morceau (Journal.songs) : un morceau déjà réussi l'a été au moins au niveau 1, il revient au 2.
static func _v6_to_v7(d: Dictionary) -> Dictionary:
	var j = d.get("journal")
	if j is Dictionary and not j.has("songs"):
		var songs := {}
		for k in j.get("found", []):
			if str(k).begins_with("won:echo:"):
				songs[str(k).substr(9)] = 1
		j["songs"] = songs
	return d


## Fin de la phase 2 (Fuses, BossVortex) : une partie de phase 2 dont le boss du -1 est déjà battu trouve la caisse à
## outils dans sa salle, et ses outils sont perdus comme après le tourbillon.
static func _v7_to_v8(d: Dictionary) -> Dictionary:
	if int(d.get("phase", 1)) == 2 and -1 in d.get("bosses", []).map(func(f): return int(f)):
		d["toolbox"] = "closed"
	return d


## Fusibles renommés (Fuses.FUSES : le grillé est à la lumière, le bon aux portes) : tableau remis à son départ,
## rien de cassé, aucun fusible sur soi.
static func _v8_to_v9(d: Dictionary) -> Dictionary:
	d.erase("fuses")
	d["broken"] = []
	if d.get("carried") is Array:
		d["carried"] = d.carried.filter(func(t): return not str(t).begins_with("fuse_"))
	return d


## Machine à sous refaite (mise réglable, recharge améliorable) : moins de niveaux de mise et de lancers, ceux d'avant sont
## ramenés aux nouveaux maximums.
static func _v9_to_v10(d: Dictionary) -> Dictionary:
	var ups: Dictionary = d.get("upgrades", {})
	for id in ["slot_bet", "slot_heat"]:
		if ups.has(id):
			ups[id] = mini(int(ups[id]), Economy.upgrade_max(id, int(d.get("phase", 1))))
	return d


## Missions refaites (FloorMissions, Feats) : celles de l'étage sont retirées à l'arrivée en salle ; une globale déjà réclamée
## vaut son premier palier, et ceux que la partie a déjà dépassés passent pour réclamés, sans gain (ils tomberaient tous
## d'un coup).
static func _v10_to_v11(d: Dictionary) -> Dictionary:
	var j = d.get("journal")
	if not j is Dictionary:
		return d
	var old: Array = j.feats if j.get("feats") is Array else []
	var totals: Dictionary = j.totals if j.get("totals") is Dictionary else {}
	var feats := {}
	for id in Missions.cfg().feats:
		var k := 1 if id in old else 0
		while k < Feats.steps(id).size() and float(totals.get(Feats.kind(id), 0.0)) >= maxf(Feats.goal(id, k), 1.0):
			k += 1
		if k > 0:
			feats[id] = k
	j["feats"] = feats
	j["missions"] = []
	j["claimed"] = []
	var found: Array = j.get("found", []).filter(func(k): return not str(k).begins_with("missions:"))
	Economy.within(int(d.get("phase", 1)), func() -> void:
		found.append_array(Feats.ores_before(int(d.get("max_floor", Economy.data.floor_min)))))
	j["found"] = found
	return d
