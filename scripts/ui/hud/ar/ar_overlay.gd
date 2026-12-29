class_name ArOverlay
extends Control
## Lunettes RA (réalité augmentée), dans le HUD : besoins vitaux (BoardNeeds, en petit) puis argent et gains d'épreuve
## (ArWallet) en haut à gauche, cours de la Bourse (ArMarket) à la place de l'InfoPanel quand il n'a pas de carte,
## notifications (ArAlerts) en haut au centre, missions épinglées (ArMissions) en bas à droite, décompte d'un boss
## (ArBoss) ou bonus de la salle (ArBonus) en haut au centre. Chaque élément est une
## amélioration à achat unique, interrupteur du terminal (GameState.enabled) ; lunettes coupées, rien ne s'affiche.
## Caché avec le HUD (paramètre « HUD », touche toggle_hud) et devant un écran (Hud.screen_view).

const MARGIN := 8.0  # au bord de l'écran, comme l'InfoPanel
const BG := Color(0, 0, 0, 0.6)
const BOOT := 0.3  # apparition d'un élément allumé (s)
const CUT := 0.7  # extinction des lunettes arrachées (s)

var hud: Hud
var w: MineFloor
var wallet := ArWallet.new()
var needs := BoardNeeds.new(12.0)
var market := ArMarket.new()
var alerts := ArAlerts.new()
var missions := ArMissions.new()
var boss := ArBoss.new()
var bonus := ArBonus.new()
var _needs_box: PanelContainer
var _parts := {}  # id de l'amélioration -> Control qu'elle montre
var _on := {}  # id -> allumé à l'image d'avant (apparition)
var _cutting := false  # lunettes arrachées : l'affichage grésille encore


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 4)
	left.position = Vector2(MARGIN, MARGIN)
	add_child(left)
	_needs_box = panel(left)
	_needs_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_needs_box.add_child(needs)
	wallet.w = w
	left.add_child(wallet)
	add_child(market)
	alerts.w = w
	alerts.wallet = wallet
	add_child(alerts)
	add_child(missions)
	boss.w = w
	add_child(boss)
	bonus.w = w
	add_child(bonus)
	_parts = {"ar_glasses": wallet, "ar_needs": _needs_box, "ar_market": market, "ar_alerts": alerts, "ar_missions": missions, "ar_boss": boss,
		"ar_bonus": bonus}


## Fond des éléments : noir translucide aux coins à peine arrondis.
static func style() -> StyleBoxFlat:
	var st := UiKit.flat(BG, 3)
	st.content_margin_left = 5
	st.content_margin_right = 5
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	return st


static func panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


## Gain ou perte d'argent d'une épreuve (TrialRoom), à côté du montant ; caption : clé de la mention, note : déjà traduite.
func gain(amount: float, caption: String, note := "") -> void:
	if amount != 0.0:
		wallet.gain(amount, tr(caption), note)


func _process(_delta: float) -> void:
	var worn := GameState.glasses() or _cutting
	var shown: bool = worn and Settings.get_value("hud") and not hud.screen_view
	if worn and not _on.get("ar_glasses", false):
		InfoTips.ar_glasses(w)  # premières lunettes : la carte qui les présente, une seule fois
	for id in _parts:
		var on := worn and GameState.enabled(id) and _wanted(id)
		if on and not _on.get(id, false):
			_boot(_parts[id])
		_on[id] = on
		_parts[id].visible = on and shown
	# Pendant un boss ou un bonus, les alertes passent sous son décompte.
	var above: Control = boss if boss.visible else bonus
	alerts.offset_top = MARGIN + (above.size.y + 4.0 if above.visible else 0.0)
	alerts.listening = worn and GameState.enabled("ar_alerts")


## Lunettes arrachées dans delay s (BossVortex) : tout l'affichage saute, de plus en plus faible, puis s'éteint pour de
## bon.
func cut(delay: float) -> void:
	_cutting = true
	var t := create_tween()
	t.tween_interval(delay)
	var steps := [0.3, 0.9, 0.1, 0.6, 0.05, 0.3, 0.0]
	for a in steps:
		t.tween_property(self, "modulate:a", a, 0.0)
		t.tween_interval(CUT / steps.size())
	t.tween_callback(func():
		_cutting = false
		_process(0.0)  # caché avant que l'opacité ne revienne
		modulate.a = 1.0)


## Un module allumé a-t-il quelque chose à montrer ?
func _wanted(id: String) -> bool:
	match id:
		"ar_needs":
			return Needs.IDS.any(func(n): return Needs.unlocked(n))
		"ar_market":
			return Market.is_open() and hud.info.current.is_empty()  # l'un ou l'autre : la carte d'information passe devant
		"ar_missions":
			return not Missions.pinned().is_empty() or FloorMissions.tally().y > 0
		"ar_boss":
			return boss.fight() != null
		"ar_bonus":
			return w.bonuses.running()
	return true


## Apparition par à-coups, comme un affichage qui s'allume.
func _boot(c: Control) -> void:
	c.modulate.a = 0.0
	var t := c.create_tween()
	for a in [0.6, 0.15, 0.85, 0.4, 1.0]:
		t.tween_property(c, "modulate:a", a, 0.0)
		t.tween_interval(BOOT / 5.0)
