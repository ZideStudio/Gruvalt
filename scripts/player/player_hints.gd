class_name PlayerHints
extends RefCounted
## Aide contextuelle du HUD, selon ce que vise le réticule et l'outil en main ; les touches affichées suivent les
## paramètres (action principale, secondaire, E). Un objet qui se sert aux deux (PlayerUse) n'affiche que sa touche
## première : le clic pour les écrans, E pour le reste.

## Aide contextuelle « [touche]  action » pour ce que vise le réticule.
static func for_target(p: Player, c: Object) -> String:
	var use := "[%s]  " % Settings.key_label("grab")
	var click := "[%s]  " % Settings.key_label("hit")
	# Pépites en main : de quoi les lancer, où que porte le regard (rien de visé compris).
	if not p.held.is_empty() and not PlayerUse.usable(c) and not (c is Fragment and p.held.size() < int(GameState.value("grab"))):
		return click + p.tr("THROW") + "   " + use + p.tr("DROP")
	if p.tool == Player.Tool.BUCKET and not PlayerUse.usable(c) and not (c is Collector or c is StorageCollector) \
			and not p.bucket.reachable().is_empty():  # des pépites autour du point visé
		return p.tr("BUCKET_FULL") if p.bucket.full() else _hold(p, "alt") + p.tr("SCOOP_UP")
	if c == null:
		return "[%s]  %s   [%s]  %s" % [Settings.key_label("hit"), p.tr("EAT_SNACK"), Settings.key_label("throw"), p.tr("THROW")] if p.tool == Player.Tool.PANINI else ""
	if c is Fragment:
		return _hold(p, "alt") + p.tr("SUCK_UP") if p.tool == Player.Tool.VACUUM else use + p.tr("PICK_UP")
	if c.has_method("hovering"):
		return click + p.tr("CLICK") if c.hovering() else ""
	if c is Collector or c is StorageCollector:  # l'inventaire ne se vide qu'en expulsant ses pépites à l'aspirateur
		var sell := c is Collector
		if p.tool == Player.Tool.VACUUM and GameState.bag_count() > 0:
			return _hold(p, "hit") + p.tr("SELL_NUGGETS" if sell else "STORE_NUGGETS")
		if p.tool == Player.Tool.BUCKET and GameState.bucket_count() > 0:
			return _hold(p, "hit") + p.tr("POUR_BUCKET")
		return p.tr("BRING_TO_SELL" if sell else "BRING_TO_STORE")
	# Objet qui donne sa propre aide : au clic s'il se clique, sans touche s'il est inutilisable.
	if c.has_method("hint"):
		if c.hint().is_empty():  # rien à dire (portes du 0 avant une première mort) : pas de touche seule
			return ""
		var key := click if c.has_method("click") else use
		return (key if not c.has_method("usable") or c.usable() else "") + c.hint()
	if c.has_meta("press"):  # boutons : E ; ceux de l'ascenseur sont muets hors tension
		if not c.has_meta("on_press") and not p.world.elevator.powered:
			return ""
		if not PlayerUse.locked(c).is_empty():
			return PlayerUse.locked(c)
		return use + p.tr(c.get_meta("hint", Elevator.HINTS.get(c.get_meta("press"), "PRESS")))
	if c.has_meta("hint"):
		return use + p.tr(c.get_meta("hint"))
	if c.has_meta("cell"):
		if not "pickaxe" in GameState.carried:
			return ""
		return click + p.tr("BREAK") if p.tool == Player.Tool.PICKAXE else "[%s]  " % Settings.key_label(p.slot_action(Player.Tool.PICKAXE)) + p.tr("EQUIP_PICKAXE")
	return ""


## « [touche (maintenu)]  » pour une action qu'on maintient.
## Touche à maintenir : un bouton de souris se dessine avec son petit chrono (IconMouse), une touche dit « maintenu ».
static func _hold(p: Player, action: String) -> String:
	var b := Settings.mouse_button(action)
	if b > 0:
		return "{mouse:%d:hold}  " % b
	return "[%s]  " % (p.tr("HOLD_KEY") % Settings.key_label(action))
