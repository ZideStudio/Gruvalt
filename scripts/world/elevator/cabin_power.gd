class_name CabinPower
extends RefCounted
## Ce que le tableau électrique (FuseBox, Fuses) change à la cabine (Elevator) : plafonnier (part de la lumière de la
## phase, 30 % et vacillant sur le fusible grillé), départ refusé fusible sur soi, 0 refusé tant que les portes ne
## s'ouvriront pas (OK verrouillé, l'aide du HUD dit pourquoi), textes à la
## couleur de la phase, tout éteint pendant une chute (blackout).

## Couleur de la cabine par phase, plafonnier (CabinLight.tone) et textes : vert, rouge dès la chute vers la phase 2,
## jaune du jeu ; 0 : textes éteints.
const TONES := {0: Color(0.1, 0.1, 0.1), 1: Color(0.4, 1, 0.5), 2: Color(1.0, 0.1, 0.06), 3: UiKit.ACCENT}
const BRAVO_SIZE := 13  # « Bravo… » sur l'écran du prix, pendant la chute de fin de phase 3 (px)


## Cabine remise en marche quoi qu'il s'y passe (mort au 0, partie rechargée en pleine chute, fin d'une édition) : chute,
## express et étages traversés ôtés, courant rétabli, alarmes éteintes. À l'appelant de reconstruire l'étage (place).
static func restore(e: Elevator) -> void:
	for c in e.get_children():
		if c is ElevatorCrash or c is ElevatorExpress:
			c.free()
	e.express = null
	for shell in e._shells.values():
		shell.free()
	e._shells.clear()
	e.locked = false
	e.set_powered(true, false)
	e.riding = false
	e.moving = false
	e.warn(0.0)
	e.alarm(0.0)
	e._message_time = 0.0


## Puissance du plafonnier : réduite par le fusible de la lumière ; sur le grillé, elle vacille (CabinFlicker).
static func energy(e: Elevator, delta: float) -> float:
	var k := Fuses.light()
	if k < 0.0:
		return CabinLight.LAMP_ENERGY
	if Fuses.fixed() or Fuses.live("light") != "burnt":
		return CabinLight.LAMP_ENERGY * k
	return CabinLight.LAMP_ENERGY * k * e.flicker.step(delta)


## Départ permis vers target : aucun fusible sur soi ; le 0, seulement si les portes s'y ouvriront en grand.
static func may_ride(e: Elevator, target: int) -> bool:
	if not refusal(e, target).is_empty():
		e.world.sfx.ui("error", -6.0)
		return false
	return true


## Pourquoi la cabine ne part pas vers target (aide du HUD sur OK), "" si elle part.
static func refusal(e: Elevator, target: int) -> String:
	if e.fuses and e.fuses.busy():
		return e.tr("FUSES_CARRIED")
	if target == 0 and not Fuses.surface_ok():
		return e.tr("FUSES_FIRST")
	return ""


## Écran du fond : « Bravo… » pendant la chute de fin de phase 3 (bravo). Vrai : affiché.
static func price(e: Elevator) -> bool:
	if not e.has_meta("bravo"):
		return false
	if e.price_label.text != e.tr("BRAVO_SURVIVED"):
		e.price_label.text = e.tr("BRAVO_SURVIVED")
		e.price_label.get_parent().get_child(1).visible = false  # le billet
	return true


## OK verrouillé : un étage tapé, la cabine ne partirait pas (refusal). Rend l'aide (HUD), "" sinon.
static func ok_lock(e: Elevator) -> String:
	if e.entry.is_empty() or e.riding or not e.powered:
		return ""
	return refusal(e, e.entry.to_int())


## Au 0, portes grandes ouvertes, cabine sans courant : les boutons des portes renvoient à la main (aide du HUD),
## après une première mort dehors.
static func by_hand(e: Elevator) -> String:
	var a := e.world.outdoors.get_node_or_null("SurfaceArrival") as SurfaceArrival if is_instance_valid(e.world.outdoors) else null
	return TranslationServer.translate("DOORS_BY_HAND") if a and a.can_pull() and GameState.outside_deaths > 0 else ""


## Fin de la phase 3 (ElevatorCrash) : pendant la chute, l'écran du prix félicite le joueur, en petit.
static func bravo(e: Elevator, on: bool) -> void:
	if on:
		e.set_meta("bravo", true)
		e.price_label.add_theme_font_size_override("font_size", BRAVO_SIZE)
		e.price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.screen_price.visible = true  # le seul allumé dans la chute
	elif e.has_meta("bravo"):
		e.remove_meta("bravo")
		e.price_label.remove_theme_font_size_override("font_size")
		e.price_label.text = ""  # remis en page au prochain passage (ElevatorCabin.screens)


## Textes des écrans, de la flèche et du pavé, à la couleur de la phase (TONES) ; éteints pendant une chute (blackout).
static func colors(e: Elevator) -> void:
	var key := 0 if e.has_meta("dark") else clampi(GameState.phase, 1, 3)
	if e.get_meta("tone", -1) == key:
		return
	e.set_meta("tone", key)
	var c: Color = TONES[key]
	for l in e.screen_floor.get_parent().get_children():
		if l is Label3D:
			l.modulate = c
	e.screen_level.modulate = Color(c, e.screen_level.modulate.a)
	e.arrow.modulate = c
	e.price_label.add_theme_color_override("font_color", c if key > 0 else UiKit.TEXT)  # « Bravo… » : sans couleur
	for b in e.cabin.get_children():
		if b.has_meta("press"):
			for l in b.get_children():
				if l is Label3D:
					l.modulate = c


## Chute entre deux phases (ElevatorCrash) : tout s'éteint, lumière, alarme, écrans et pavé ; rallumé au choc.
static func blackout(e: Elevator, on: bool) -> void:
	if on == e.has_meta("dark"):
		return
	if on:
		e.set_meta("dark", true)
		e.alarm(0.0)
		e.warn(0.0)
	else:
		e.remove_meta("dark")
	e.set_powered(not on, false)
	e.arrow.visible = not on
	colors(e)
