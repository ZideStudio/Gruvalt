class_name LogScrub
extends RefCounted
## Efface d'un texte libre (message d'erreur, journal de Godot) ce qui dirait qui joue : dossier et nom d'utilisateur,
## pseudos Steam du groupe, identifiants Steam. Le reste des logs n'écrit jamais rien de tel.

## C:\Users\nom, /Users/nom, /home/nom : jusqu'au séparateur suivant, un nom peut contenir des espaces.
const HOMES := "((?:[A-Za-z]:)?[\\\\/](?:Users|home)[\\\\/])[^\\\\/\"'\\n]+"
const IDS := "\\b\\d{17,18}\\b"  # joueur ou groupe Steam
const SHORT := 3  # nom plus court : trop de mots le contiendraient

static var _rules: Array = []  # [RegEx, remplacement]
static var _known := ""  # noms pour lesquels les règles sont faites


static func clean(text: String) -> String:
	var names := _names()
	if "|".join(names) != _known or _rules.is_empty():
		_known = "|".join(names)
		_rules = [[RegEx.create_from_string(HOMES), "$1<nom>"], [RegEx.create_from_string(IDS), "<id>"]]
		for n in names:
			_rules.append([RegEx.create_from_string("(?i)(?<![\\p{L}\\d])%s(?![\\p{L}\\d])" % _escape(n)), "<nom>"])
	return _apply(text, _rules.size())


## Les dossiers personnels et identifiants seulement : une pile d'appels doit garder les noms de ses scripts.
static func paths(text: String) -> String:
	clean("")
	return _apply(text, 2)


static func _apply(text: String, most: int) -> String:
	for r in _rules.slice(0, most):
		text = r[0].sub(text, r[1], true)
	return text


## Noms à effacer : l'utilisateur de la machine, le joueur et les membres de son groupe.
static func _names() -> PackedStringArray:
	var out := PackedStringArray()
	for v in ["USER", "USERNAME", "LOGNAME", "COMPUTERNAME", "HOSTNAME", "HOME", "USERPROFILE"]:
		out.append(OS.get_environment(v).replace("\\", "/").get_file())
	out.append(Net.my_name())
	for id in Net.members():
		out.append(Net.name_of(id))
	var kept := PackedStringArray()
	for n in out:
		if n.length() >= SHORT and not n in kept:
			kept.append(n)
	return kept


static func _escape(n: String) -> String:
	var out := ""
	for c in n:
		out += "\\" + c if c in "\\^$.|?*+()[]{}-#/" else c
	return out
