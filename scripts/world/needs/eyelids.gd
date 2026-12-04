class_name Eyelids
extends CanvasLayer
## Paupières : deux bandes noires, du haut et du bas de l'écran, au bord un peu flou, au-dessus de tout (HUD compris).
## `droop` : part de l'écran qu'elles couvrent en permanence (elle glisse vers sa valeur) ; `weaken(c)` : une faiblesse,
## les paupières s'affaissent de haut en bas, luttent, retombent plus fort un instant puis remontent, sans jamais se fermer ;
## `fall_asleep()` : l'endormissement, de plus en plus lourd jusqu'à l'écran noir ; `wake()` : réveil. Celle du haut descend
## davantage que celle du bas.

const SOFT := 36.0  # flou du bord des paupières (px)
const OVERLAP := 3.0  # le dégradé empiète sur le noir (px)
const BOTTOM_K := 0.45  # le bas bouge moins que le haut, sauf quand les yeux sont presque clos

var droop := 0.0  # 0 à 0.5
var _droop_now := 0.0
var _cover := 0.0  # fermeture de la faiblesse ou de l'endormissement en cours (0 à 0.5)
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _top_edge := TextureRect.new()
var _bottom_edge := TextureRect.new()
var _tween: Tween


func _init() -> void:
	layer = 10
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 32
	for r in [_top, _bottom]:
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	for e in [_top_edge, _bottom_edge]:
		e.texture = tex
		e.stretch_mode = TextureRect.STRETCH_SCALE
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(e)
	_bottom_edge.flip_v = true


func _process(delta: float) -> void:
	_droop_now = move_toward(_droop_now, droop, delta * 0.05)
	var c := clampf(maxf(_cover, _droop_now), 0.0, 0.5)
	var h := get_viewport().get_visible_rect().size
	var top := ceilf(h.y * c)  # au pixel près : pas de ligne entre le noir et le dégradé
	var bottom := ceilf(h.y * c * lerpf(BOTTOM_K, 1.0, smoothstep(0.3, 0.5, c)))
	var soft := SOFT * clampf(c * 10.0, 0.0, 1.0) * (1.0 - smoothstep(0.45, 0.5, c))
	_top.position = Vector2.ZERO
	_top.size = Vector2(h.x, top)
	_top_edge.position = Vector2(0, top - OVERLAP)  # le dégradé démarre sous le noir
	_top_edge.size = Vector2(h.x, soft + OVERLAP)
	_bottom.size = Vector2(h.x, bottom)
	_bottom.position = Vector2(0, h.y - bottom)
	_bottom_edge.size = Vector2(h.x, soft + OVERLAP)
	_bottom_edge.position = Vector2(0, h.y - bottom - soft)


func _go(to: float, time: float, ease_type := Tween.EASE_IN_OUT) -> void:
	_tween.tween_property(self, "_cover", to, time).set_trans(Tween.TRANS_SINE).set_ease(ease_type)


func _fresh() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


## Faiblesse : les paupières s'affaissent peu à peu, se rouvrent à moitié (les yeux luttent), retombent plus lourdement
## un instant (jusqu'à `amount`, 0 à 0.4), puis remontent lentement.
func weaken(amount: float) -> void:
	var a := clampf(amount, 0.02, 0.4)
	_fresh()
	_go(a * 0.45, 1.1)
	_go(a * 0.25, 0.6)
	_go(a, 1.3)
	_tween.tween_interval(0.3)
	_go(a * 0.35, 0.9)
	_go(0.0, 1.4)


## Endormissement : de plus en plus lourd, par vagues douces, jusqu'à l'écran noir. Rend le tween.
func fall_asleep() -> Tween:
	_fresh()
	_go(0.07, 1.0)
	_tween.tween_interval(0.25)
	_go(0.04, 0.8)
	_go(0.16, 1.5)
	_go(0.1, 0.7)
	_go(0.27, 1.5)
	_go(0.2, 0.7)
	_go(0.5, 2.0)
	return _tween


## Réveil : les yeux se rouvrent lentement, un peu lourds au début.
func wake(time := 1.4) -> Tween:
	_droop_now = 0.0  # plus de trace de fatigue après le sommeil
	_fresh()
	_go(0.22, time * 0.45, Tween.EASE_OUT)
	_go(0.14, time * 0.2)
	_go(0.0, time * 0.45)
	return _tween
