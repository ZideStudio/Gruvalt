class_name AudioBuses
extends RefCounted
## Bus des bruitages par catégorie, créés en code (pas de .tres), tous envoyés vers Master ; leur volume suit son
## réglage (Settings.apply) : interface, effets (le reste du jeu), blocs et pioche, pépites, autres joueurs. La
## musique a le sien (Music). Sfx choisit le bus d'un son d'après son id (of).

const UI := "Interface"
const WORLD := "Effects"
const BLOCKS := "Blocks"
const NUGGETS := "Nuggets"
const PLAYERS := "Players"
const SETTING := {UI: "sfx_ui", WORLD: "sfx_world", BLOCKS: "sfx_blocks", NUGGETS: "sfx_nuggets", PLAYERS: "sfx_players"}
## Sons sans position qui ne sont pas de l'interface : signaux du jeu (épreuves, boss, besoins).
const CUES := ["alarm", "trial_won", "trial_lost", "boss_won", "boss_lost", "whoosh", "step", "beep", "land", "doors", "bell"]


## Crée les bus manquants (une fois) et règle leur volume ; 0 : coupé.
static func apply() -> void:
	for bus: String in SETTING:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			AudioServer.add_bus()
			i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
		var v := float(Settings.get_value(SETTING[bus]))
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
		AudioServer.set_bus_mute(i, v <= 0.0)


## Bus d'un son : flat pour un son sans position (Sfx.ui).
static func of(id: String, flat := false) -> String:
	if id.begins_with("synth_holo_"):
		return PLAYERS
	if id.begins_with("hit_") or id == "break":
		return UI if flat else BLOCKS  # dans le menu : texte cassé
	if id == "clink" or id == "pick":
		return NUGGETS
	if flat:
		return WORLD if id in CUES or id.begins_with("synth_") else UI
	return WORLD
