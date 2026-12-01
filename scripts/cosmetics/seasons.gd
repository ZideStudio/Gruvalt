class_name Seasons
extends RefCounted
## Saisons du calendrier (data/cosmetics.json « seasons »), bornes comprises, à l'heure locale : « MM-DD » à « MM-DD »
## (une période peut enjamber le 1er janvier), ou autour de Pâques, en jours (« easter » : [-6, 1], du lundi saint au
## lundi de Pâques), date recalculée chaque année.

static var forced := ""  # saison imposée par la console (AdminConsole, « off » : aucune) ; vide : la date du jour


static func ids() -> Array:
	return Cosmetics.data.seasons.keys()


## Saison en cours, ou "" hors saison.
static func current() -> String:
	if not forced.is_empty():
		return "" if forced == "off" else forced
	return at(Time.get_date_dict_from_system())


## Saison d'une date ({year, month, day}), ou "".
static func at(date: Dictionary) -> String:
	var day := _day(int(date.year), int(date.month), int(date.day))
	for id in ids():
		for y in [int(date.year) - 1, int(date.year)]:  # une période commencée l'an dernier peut durer encore
			var w := window(id, y)
			if day >= w[0] and day <= w[1]:
				return id
	return ""


## Premier et dernier jour (temps unix, à midi) de la saison id commencée l'année y.
static func window(id: String, y: int) -> Array:
	var s: Dictionary = Cosmetics.data.seasons[id]
	if s.has("easter"):
		var e := easter(y)
		var d := _day(y, e[0], e[1])
		return [d + int(s.easter[0]) * 86400, d + int(s.easter[1]) * 86400]
	var a: PackedStringArray = str(s.from).split("-")
	var b: PackedStringArray = str(s.to).split("-")
	var start := _day(y, int(a[0]), int(a[1]))
	var end := _day(y, int(b[0]), int(b[1]))
	if end < start:
		end = _day(y + 1, int(b[0]), int(b[1]))
	return [start, end]


## Période de la saison id en texte (« 22/03 → 29/03 »), pour la console.
static func span(id: String, y: int) -> String:
	var w := window(id, y)
	return "%s → %s" % [_short(w[0]), _short(w[1])]


## Mois et jour de Pâques de l'année y (calendrier grégorien : algorithme de Meeus, Jones et Butcher).
@warning_ignore("integer_division")
static func easter(y: int) -> Array:
	var a := y % 19
	var b := y / 100
	var c := y % 100
	var d := b / 4
	var e := b % 4
	var f := (b + 8) / 25
	var g := (b - f + 1) / 3
	var h := (19 * a + b - d - g + 15) % 30
	var i := c / 4
	var k := c % 4
	var l := (32 + 2 * e + 2 * i - h - k) % 7
	var m := (a + 11 * h + 22 * l) / 451
	var n := h + l - 7 * m + 114
	return [n / 31, n % 31 + 1]


static func _day(y: int, m: int, d: int) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12})


static func _short(t: int) -> String:
	var d := Time.get_date_dict_from_unix_time(t)
	return "%02d/%02d" % [d.day, d.month]
