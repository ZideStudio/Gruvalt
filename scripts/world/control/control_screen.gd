class_name ControlScreen
extends Control
## Grand écran de la salle de monitoring : le suivi de tous les prisonniers (ControlPeople), du plus avancé au moins
## avancé : nom, titre, prestige (supplémentaire en exposant), argent, étage en cours et plus haut étage atteint ;
## notre ligne à la couleur du jeu. Trop nombreux : plusieurs pages qui se relaient. Dessiné d'un bloc (_draw).

const RES := Vector2i(1440, 540)
const PAGE := 4.0  # durée d'une page (s)
const TOP := 112.0  # sous le titre et les en-têtes
const PAD := 22.0
const BACK := Color(0.015, 0.03, 0.04)
const LINE := Color(0.25, 0.85, 1.0)
## Colonnes : clé de l'en-tête, bord gauche, largeur, alignement.
const COLUMNS := [
	["CONTROL_NAME", 76.0, 440.0, HORIZONTAL_ALIGNMENT_LEFT], ["CONTROL_RANK", 530.0, 200.0, HORIZONTAL_ALIGNMENT_LEFT],
	["TERM_PRESTIGE", 740.0, 170.0, HORIZONTAL_ALIGNMENT_CENTER], ["CONTROL_MONEY", 920.0, 190.0, HORIZONTAL_ALIGNMENT_RIGHT],
	["CONTROL_FLOOR", 1160.0, 120.0, HORIZONTAL_ALIGNMENT_CENTER], ["CONTROL_MAX", 1290.0, 130.0, HORIZONTAL_ALIGNMENT_CENTER],
]

var w: MineFloor
var _rows := []
var _page := 0
var _bills: Array[Icon] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()


## Relit les joueurs ; vrai si l'image a changé.
func refresh() -> bool:
	var rows := ControlPeople.rows(w)
	var page := int(Time.get_ticks_msec() / 1000.0 / PAGE) % _pages(rows.size())
	if rows == _rows and page == _page:
		return false
	_rows = rows
	_page = page
	queue_redraw()
	return true


static func _per_page(count: int) -> int:
	return clampi(count, 6, 8) if count <= 8 else (10 if count <= 10 else 15)


static func _pages(count: int) -> int:
	return maxi(1, ceili(count / float(_per_page(count))))


func _draw() -> void:
	var size_px := Vector2(RES)
	draw_rect(Rect2(Vector2.ZERO, size_px), BACK)
	draw_rect(Rect2(0, 0, size_px.x, 62), Color(LINE, 0.14))
	draw_rect(Rect2(0, 60, size_px.x, 3), LINE)
	draw_string(UiKit.TITLE_FONT, Vector2(PAD, 45), tr("CONTROL_TITLE").to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 1050, 36, LINE)
	var pages := _pages(_rows.size())
	var note := tr("CONTROL_COUNT") % _rows.size() + ("   %d/%d" % [_page + 1, pages] if pages > 1 else "")
	draw_string(UiKit.TEXT_FONT, Vector2(size_px.x - 380 - PAD, 44), note, HORIZONTAL_ALIGNMENT_RIGHT, 380, 36, UiKit.TEXT)
	for c in COLUMNS:
		draw_string(UiKit.TEXT_FONT, Vector2(c[1], 98), tr(c[0]).to_upper(), c[3], c[2], 28, Color(LINE, 0.7))
	var per := _per_page(_rows.size())
	var tall := (size_px.y - TOP - 10.0) / per
	for k in per:
		var i := _page * per + k
		var bill := _bill(k)
		bill.visible = i < _rows.size() and _rows[i].money >= 0.0
		if i < _rows.size():
			_line(_rows[i], i, TOP + k * tall, tall, bill)
	for k in range(per, _bills.size()):
		_bills[k].visible = false


func _line(p: Dictionary, i: int, y: float, tall: float, bill: Icon) -> void:
	var px := roundi(minf(tall * 0.82, 44.0))
	var base := y + tall / 2 + px * 0.32
	var c := UiKit.ACCENT if p.me else UiKit.TEXT
	if p.me:
		draw_rect(Rect2(8, y + 1, RES.x - 16, tall - 2), Color(UiKit.ACCENT, 0.2))
	elif i % 2 == 0:
		draw_rect(Rect2(8, y + 1, RES.x - 16, tall - 2), Color(LINE, 0.05))
	draw_string(UiKit.TEXT_FONT, Vector2(PAD, base), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 50, px, Color(c, 0.55))
	var top: bool = p.prestige > 0
	var texts := [p.name, NetPeople.rank(p.phase) if p.phase > 0 else "—", str(p.prestige) if top else "—",
		UiKit.money(p.money) if p.money >= 0.0 else "—", _floor(p.floor), _floor(p.max)]
	for k in COLUMNS.size():
		var at: Array = COLUMNS[k]
		draw_string(UiKit.TEXT_FONT, Vector2(at[1], base), texts[k], at[3], at[2], px, c)
	if top and p.extra > 0:  # exposant
		var half := UiKit.TEXT_FONT.get_string_size(texts[2], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
		draw_string(UiKit.TEXT_FONT, Vector2(COLUMNS[2][1] + COLUMNS[2][2] / 2 + half + 3, base - px * 0.3), "+%d" % p.extra,
			HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * 0.6), Color(0.35, 1.0, 0.45))
	bill.size = Vector2.ONE * px * 0.75
	bill.position = Vector2(COLUMNS[3][1] + COLUMNS[3][2] + 6, y + tall / 2 - px * 0.37)


static func _floor(f: int) -> String:
	return "—" if f > 0 else str(f)


func _bill(k: int) -> Icon:
	while _bills.size() <= k:
		_bills.append(UiKit.icon(self, "bill", 10))
		_bills[-1].custom_minimum_size = Vector2.ZERO
	return _bills[k]
