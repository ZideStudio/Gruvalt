class_name Roll
extends Node
## Chiffre qui roule (impression de fluidité) : le libellé parent glisse de la valeur affichée à la nouvelle en TIME s,
## vite d'abord puis en douceur ; une nouvelle valeur en route repart d'où il en est. La valeur affichée reste en
## méta « roll » du libellé : un libellé refait (page reconstruite) repart de celle de l'ancien (from).

const TIME := 0.45

var _from := 0.0
var _to := 0.0
var _t := 1.0
var _fmt: Callable


## Le libellé l vers value, au format fmt (valeur → texte) ; from : valeur affichée jusque-là (sinon sa méta « roll »,
## sinon value : posée d'emblée).
static func to(l: Label, value: float, fmt: Callable, from := NAN) -> void:
	var r: Roll = l.get_node_or_null("Roll")
	if r == null:
		r = Roll.new()
		r.name = "Roll"
		r.set_process(false)
		l.add_child(r)
		var start: float = from if not is_nan(from) else float(l.get_meta("roll", value))
		r._to = start
		_put(l, start, fmt)
	r._fmt = fmt
	if is_equal_approx(value, r._to):
		return
	r._from = float(l.get_meta("roll"))
	r._to = value
	r._t = 0.0
	r.set_process(true)


## Valeur posée d'un coup, sans rouler (un décompte qui a sa propre animation vient de finir).
static func snap(l: Label, value: float, fmt: Callable) -> void:
	var r: Roll = l.get_node_or_null("Roll")
	if r:
		r._to = value
		r.set_process(false)
	_put(l, value, fmt)


static func _put(l: Label, v: float, fmt: Callable) -> void:
	l.set_meta("roll", v)
	l.text = fmt.call(v)


func _process(delta: float) -> void:
	_t = minf(_t + delta / TIME, 1.0)
	var v := _to if _t >= 1.0 else lerpf(_from, _to, 1.0 - pow(1.0 - _t, 3.0))
	_put(get_parent(), v, _fmt)
	if _t >= 1.0:
		set_process(false)
