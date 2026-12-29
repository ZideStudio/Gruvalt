class_name DevFile
extends RefCounted
## Fichier du mode dev (console, AdminConsole), chiffré comme les sauvegardes : le code tapé à l'ascenseur et ce que la
## console force (édition, saison, DLC, skins). On y garde le code lui-même, revérifié à chaque lancement, pas un simple
## drapeau : personne ne fabrique ce fichier sans le connaître, et changer de code referme la console partout (fichier
## périmé : supprimé). Lu avant les sauvegardes (GameState) : l'édition décide des emplacements.

const PATH := "user://dev.sav"
## SHA-256 du code de l'ascenseur : seule son empreinte est dans le jeu exporté.
const CODE := "38bc3d1c4787dd15fb6b16dccd548786cb773da29ffeb075602c76d2ca87f9fd"

static var unlocked := false  # code tapé à l'ascenseur : console, et raccourci F9 de MineFloor
static var data := {}


static func recall() -> void:
	var d = GameState._read_save(PATH)
	if not d is Dictionary:
		return
	if str(d.get("code", "")).sha256_text() != CODE:
		forget()
		return
	unlocked = true
	data = d
	var m := str(d.get("mode", Edition.AUTO))
	Edition.forced = m if m in [Edition.DEMO, Edition.BETA, Edition.OFF] else Edition.AUTO


## Code tapé : le bon ouvre le mode dev, retenu jusqu'à forget.
static func open(code: String) -> bool:
	if code.sha256_text() != CODE:
		return false
	unlocked = true
	data = {"code": code}
	GameState._write_save(PATH, data)
	return true


## Réglages forcés à retenir (d : clés à changer).
static func store(d: Dictionary) -> void:
	if unlocked:
		data.merge(d, true)
		GameState._write_save(PATH, data)


static func forget() -> void:
	unlocked = false
	data = {}
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
