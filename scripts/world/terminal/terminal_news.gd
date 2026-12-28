class_name TerminalNews
extends RefCounted
## Notifications du terminal : ce qui s'est ouvert, a été trouvé ou relevé depuis la dernière visite de sa page. Une
## clé est nouvelle tant que sa valeur courante dépasse celle déjà vue (Journal.seen) : onglet ouvert (up:, page:),
## plafond d'amélioration relevé (cap:), pépite trouvée (ore:), étage découvert (floor:), mission arrivée (1) ou finie
## (2) (mission:), skin gagné (cos:), fiche d'épreuve ou de boss à lire aux Tutoriels (guide:). La page qui l'affiche la marque vue ;
## sa pastille y reste tant qu'on ne quitte pas la page (shown).
## Chaque nouvelle clé sonne une fois (Journal.seen sous « heard: »), près du terminal.

var shown := {}  # clés nouvelles à l'entrée de la page en cours


## Clés de tout ce qui existe déjà, et leur valeur courante.
static func current() -> Dictionary:
	var out := {}
	var j := GameState.journal
	for tab in TerminalUpgrades.TABS:
		if not GameState.available(tab):
			continue
		out["up:" + tab] = 1
		for id in TerminalUpgrades.ROWS[tab]:
			if TerminalTabs.later(id):  # rien n'en paraît dans l'onglet : pas de pastille qu'on ne pourrait lire
				continue
			var cap := GameState.cap(id)
			if cap > 0:
				out["cap:" + id] = cap
	if GameState.available("registry"):
		out["page:registry"] = 1
		for k in j.found:
			if k.begins_with("ore:"):
				out[k] = 1
		for f in FloorFacts.discovered(GameState.phase):  # la phase en cours seulement, comme le Registre
			out["floor:%d:%d" % [GameState.phase, f]] = 1
	for id in TerminalGuide.NOTIFY:  # épreuves et boss rencontrés : leur fiche est à lire
		if j.has(id):
			out["guide:" + id] = 1
	if GameState.available("missions"):
		out["page:missions"] = 1
		for m in j.missions:
			out["mission:%d" % int(m.id)] = 2 if Missions.done(m) else 1
	for k in Cosmetics.news_keys():  # skins gagnés (saison) ou obtenus (DLC), des onglets ouverts (outil acheté)
		if TerminalCosmetics.is_open(k.get_slice(":", 0).trim_suffix("_deploy")):
			out["cos:" + k] = 1
	return out


## Notifications en attente (toutes, ou celles dont la clé commence par l'un des prefixes).
static func pending(prefixes := []) -> Array:
	var out := []
	var j := GameState.journal
	var cur := current()
	if j.legacy:  # ancienne sauvegarde : ce qui existe déjà passe pour vu
		j.legacy = false
		ack_existing()
		return out
	for k in cur:
		if j.news(k, cur[k]) and (prefixes.is_empty() or prefixes.any(func(p): return k.begins_with(p))):
			out.append(k)
	return out


static func any(prefixes: Array) -> bool:
	return not pending(prefixes).is_empty()


## Marque k vu (valeur courante value) ; vrai s'il était nouveau à l'entrée de la page : sa pastille s'affiche.
func see(k: String, value := 1) -> bool:
	if GameState.journal.see(k, value):
		shown[k] = true
	return shown.has(k)


## Pastille de la ligne line (clé k, nouvelle à l'entrée de la page), sur anchor : comme celles des améliorations,
## elle s'éteint à la sortie du survol (Terminal, « on_leave ») et ne revient pas quand la page se refait.
func dot(line: Control, anchor: Control, k: String, r := 3.5) -> void:
	var d := NotifDot.on(anchor, r)
	line.set_meta("on_leave", func() -> void:
		shown.erase(k)
		if is_instance_valid(d):
			d.queue_free())


func fresh(k: String) -> bool:
	return shown.has(k)


func leave() -> void:
	shown.clear()


## Tout ce qui existe passe pour vu et entendu, sans pastille ni bip : nouvelle partie (ce qui est ouvert d'emblée),
## ancienne sauvegarde.
static func ack_existing() -> void:
	var cur := current()
	for k in cur:
		GameState.journal.see(k, cur[k])
		GameState.journal.see("heard:" + k, cur[k])


## « Tout marquer comme lu » : tout ce qui existe passe pour vu.
static func ack_all() -> void:
	var cur := current()
	for k in cur:
		GameState.journal.see(k, cur[k])
	GameState.save_game()


## Nouvelles clés pas encore annoncées par le bip ; les marque annoncées.
static func unheard() -> bool:
	var j := GameState.journal
	var cur := current()
	var any_new := false
	for k in cur:
		if j.news(k, cur[k]) and j.see("heard:" + k, cur[k]):
			any_new = true
	return any_new


## Nouvelles clés pas encore annoncées, sans les marquer.
static func to_hear() -> bool:
	var j := GameState.journal
	var cur := current()
	for k in cur:
		if j.news(k, cur[k]) and j.news("heard:" + k, cur[k]):
			return true
	return false
