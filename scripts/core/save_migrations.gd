class_name SaveMigrations
## Version des sauvegardes et chaîne de migrations : une sauvegarde est remise à la version du jeu, étape par étape
## (une fonction par version, de N à N + 1), avant que GameState n'en lise les champs. Sans champ : version 0.

const CURRENT := 2  ## version écrite par ce jeu ; l'augmenter ajoute une étape à STEPS
const KEY := "save_version"


## Version d'une sauvegarde lue (0 : écrite avant le versionnage).
static func version(d: Dictionary) -> int:
	return int(d.get(KEY, 0))


## Écrite par une version plus récente du jeu : on ne sait pas la lire sans risquer de la perdre.
static func too_new(d: Dictionary) -> bool:
	return version(d) > CURRENT


## Sauvegarde remise à la version CURRENT (à n'appeler que si too_new() est faux).
static func migrate(d: Dictionary) -> Dictionary:
	var steps := [_v0_to_v1, _v1_to_v2]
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
