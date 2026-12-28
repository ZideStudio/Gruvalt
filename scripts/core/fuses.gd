class_name Fuses
extends RefCounted
## Tableau électrique de la cabine (FuseBox), données pures : le fusible que tient chaque porte-fusible
## (GameState.fuses), ceux qui ont lâché (GameState.broken), ceux qu'on a sur soi (GameState.carried, « fuse_… »), et
## ce qui en découle pour la cabine. Deux fusibles s'échangent : le grillé (« burnt », à la lumière depuis le début
## du jeu : la cabine n'a que 30 % de sa lumière, phases 1 et 2) et le bon (« good », aux portes : leur verrou tient,
## au 0 elles forcent sans passer). Celui du moteur ne se retire pas. Le grillé aux portes, leur verrou lâche : elles
## s'ouvrent en grand au 0 ; refermées à la main, il cède pour de bon (blow) : plus de courant aux portes, les vitres
## (sur les portes) ne mentent plus. Dès la phase 3, la cabine est figée (fusibles échangés, pleine lumière, vitres vraies) ; au 0,
## ses portes s'ouvrent en grand, à refermer à la main comme à la fin de la phase 2.

const HOLDERS := ["light", "doors", "motor"]  # de gauche à droite dans le boîtier
const FUSES := ["burnt", "good"]  # ceux qui se retirent
const START := {"light": "burnt", "doors": "good", "motor": "motor"}
const WEAK := 0.3  # lumière de la cabine sur le fusible grillé (part de CabinLight.LAMP_ENERGY)
const SWAPPED := {"light": "good", "doors": "burnt", "motor": "motor"}  # dès la phase 3


## Fusible intact que tient le porte-fusible, sinon "".
static func live(holder: String) -> String:
	var f: String = GameState.fuses.get(holder, "")
	return "" if f.is_empty() or f in GameState.broken else f


## Phase 3 et prestiges : le tableau reste ouvert, fusibles échangés ; plus rien ne s'y touche.
static func fixed() -> bool:
	return GameState.phase >= 3


## Portes au 0 : "stuck" elles forcent sans passer (bon fusible : le verrou tient), "wide" elles s'ouvrent en grand
## (fusible grillé ; toujours en phase 3), "" elles ne bougent plus (sans courant : partie quittée pendant la chute
## douce).
static func doors() -> String:
	if fixed():
		return "wide"
	if live("doors").is_empty():
		return ""
	return "wide" if live("doors") == "burnt" else "stuck"


## Part de la lumière de la phase qui reste (CabinLight) : -1, la lumière de la phase telle quelle (sur le bon
## fusible).
static func light() -> float:
	if fixed():
		return -1.0
	match live("light"):
		"burnt":
			return WEAK
		"":
			return 0.0
	return -1.0


## Les vitres montrent le cratère vert tant que les portes ont du courant (jamais plus en phase 3).
static func glass_lies() -> bool:
	return not fixed() and doors() != ""


## Tableau ouvrable : phase 2, après le tourbillon du boss du -1.
static func open() -> bool:
	return GameState.phase == 2 and not GameState.toolbox.is_empty()


## Le 0 est permis : avant le tourbillon, toujours ; après, seulement si les portes s'y ouvriront en grand (ou si leur
## fusible a déjà cédé : partie quittée pendant la chute douce).
static func surface_ok() -> bool:
	return not open() or doors() != "stuck"


## Tableau comme au début (nouvelle phase, réveil après une mort) : revissé, fusibles à leur place de départ.
static func reset() -> void:
	GameState.screws = 4
	GameState.broken = []
	GameState.fuses = START.duplicate()
	tidy(true)


## Portes refermées à la main au 0 : le fusible des portes cède pour de bon.
static func blow() -> void:
	var f := live("doors")
	if not f.is_empty():
		GameState.broken.append(f)


## Fusible sur soi (retiré du tableau) ?
static func carried(fuse: String) -> bool:
	return ("fuse_" + fuse) in GameState.carried


## Fusibles nulle part (ni au tableau, ni sur soi) : remis à leur place de départ, ou au premier porte-fusible libre ;
## celui du moteur toujours au sien. all : ceux qu'on a sur soi aussi (réveil après une mort, nouvelle phase).
static func tidy(all := false) -> void:
	if fixed():
		for f in FUSES:
			if carried(f):
				GameState.carry("fuse_" + f, false)
		GameState.fuses = SWAPPED.duplicate()
		return
	GameState.fuses.motor = "motor"
	var seen := []
	for h in ["light", "doors"]:  # inconnu, en double ou aussi sur soi : retiré
		var f: String = GameState.fuses.get(h, "")
		if not f.is_empty() and (not f in FUSES or f in seen or carried(f)):
			GameState.fuses[h] = ""
		seen.append(f)
	for f in FUSES:
		if all and carried(f):
			GameState.carry("fuse_" + f, false)
		if f in GameState.fuses.values() or carried(f):
			continue
		var home: String = START.find_key(f)
		var free := ["light", "doors"].filter(func(h): return str(GameState.fuses.get(h, "")).is_empty())
		if not free.is_empty():
			GameState.fuses[home if home in free else free[0]] = f
