class_name Edition
extends RefCounted
## Édition du jeu : complète, démo ou bêta fermée (« beta » dans le code, la console et le Makefile). La démo s'arrête
## à l'arrivée en phase 2, la bêta au 0 de la phase 2 (EditionEnd) ; toutes deux ferment ce qui spoile ou demanderait des
## tests inutiles (LOCKS), n'ont que trois sauvegardes (GameState.slots) et écrivent les logs d'analyse (Telemetry).

const DEMO := "demo"
const BETA := "beta"
const AUTO := "auto"  ## console : l'édition du build
const OFF := "off"  ## console : le jeu complet
## Édition du build, écrite par `make build` le temps de l'export, toujours "" dans le dépôt. Une constante plutôt qu'un
## réglage de projet : user://window.cfg peut écraser les réglages, donc débloquer la démo.
const BUILT := ""
## Page Steam du jeu ; vide tant qu'elle n'existe pas : le bouton « liste de souhaits » de l'écran de fin reste grisé.
const STEAM_URL := ""
## Page du jeu chez Zide : le bouton de la présence Discord y mène tant que STEAM_URL est vide.
const SITE_URL := "https://zide.fr/fr/project/gruvalt"
## Fonctions fermées, et dans quelles éditions. Le reste du code demande locked(id), jamais l'édition elle-même.
const LOCKS := {
	"cosmetics": [DEMO, BETA],  # page du terminal ; tout se porte d'origine (Cosmetics.usable)
	"prestige": [DEMO, BETA],
	"career": [DEMO, BETA],  # pages du Registre : les chiffres se comptent quand même
	"stats": [DEMO, BETA],
	"frenzy": [DEMO, BETA],  # frénésies de salle ; celle du dernier boss reste
	"trials_all": [DEMO, BETA],  # mission globale infaisable : les salles n'y tirent pas toutes les épreuves
}

static var forced := AUTO  # console (ConsoleMode), retenue dans le fichier du mode dev (DevFile)


## L'édition en cours : "" (complète), DEMO ou BETA.
static func mode() -> String:
	if forced == AUTO:
		return BUILT
	return "" if forced == OFF else forced


## Démo ou bêta fermée.
static func limited() -> bool:
	return not mode().is_empty()


## Ordre des éditions, de la plus courte à la complète.
static func rank(m: String) -> int:
	match m:
		DEMO:
			return 0
		BETA:
			return 1
	return 2


## Édition lue dans un fichier : "" si elle n'existe pas (ou plus).
static func known(m: String) -> String:
	return m if m in [DEMO, BETA] else ""


## m, édition d'une ancienne session ou d'une partie finie, est plus courte que celle en cours ("" : complète).
static func past(m: String) -> bool:
	return rank(m) < rank(mode())


## La partie s'arrête à cette phase dès la sortie de la cabine (la bêta s'arrête déjà au 0 de la phase 2).
static func over(phase: int) -> bool:
	return limited() and phase > last_phase()


## Dernière phase où l'on joue.
static func last_phase() -> int:
	match mode():
		DEMO:
			return 1
		BETA:
			return 2
	return 3


static func locked(id: String) -> bool:
	return mode() in LOCKS.get(id, [])


## Clé du nom affiché de l'édition m (celle en cours par défaut), vide pour le jeu complet.
static func label(m := mode()) -> String:
	return "" if m.is_empty() else "EDITION_" + m.to_upper()
