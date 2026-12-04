class_name ToolInspect
extends Node
## Inspection de l'outil en main (touche « inspect », Y par défaut) : la variante de son animation de déploiement
## (InspectAnims), jouée sur la main (ToolDeploy) en tool_inspect[0] s, sans ranger l'outil, qui sert toujours. Une
## autre action (CANCEL), un autre outil ou un rangement l'arrêtent ; la rejouer la reprend au début. Arrêt et reprise
## partent de la pose affichée et y glissent en tool_inspect[1] s (smooth) : jamais de saut.

const CANCEL := ["hit", "alt", "grab", "tool_1", "tool_2", "tool_3", "throw", "inventory"]

var d: ToolDeploy
var t := -1.0  # avancement (0 à 1) ; négatif : pas d'inspection
var _tool := Player.Tool.NONE  # outil inspecté
var _from := Transform3D.IDENTITY  # pose de la main au départ du dernier fondu
var _blend := 1.0  # fondu de _from vers la pose voulue (0 à 1)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("inspect") and _can():
		start()


## Joue l'inspection de l'outil en main (touche, ou drapeau d'une pose reçue : SpectateHand).
func start() -> void:
	_fade()
	t = 0.0
	_tool = d.shown


## Avant le jeu de la touche : l'action part quand même, l'inspection seulement s'arrête.
func _input(e: InputEvent) -> void:
	if t < 0.0 or e.is_echo():
		return
	var wheel: bool = e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	if wheel or CANCEL.any(func(a): return e.is_action_pressed(a)):
		stop()


func stop() -> void:
	if t >= 0.0:
		_fade()
		t = -1.0


## Chaque image, avant la pose (ToolDeploy._process).
func step(delta: float) -> void:
	var cfg: Array = Economy.data.tool_inspect
	_blend = minf(_blend + delta / maxf(float(cfg[1]), 0.01), 1.0)
	if t < 0.0:
		return
	if not d.steady() or d.shown != _tool or not d.on:
		stop()
		return
	var was := t
	t += delta / maxf(float(cfg[0]), 0.01)
	if d.anim == "surge" and was < InspectAnims.STRIKE and t >= InspectAnims.STRIKE:
		d.aura.flash()
	if t >= 1.0:
		t = -1.0  # fini : la pose est déjà celle de repos


## Pose de l'inspection en cours, ou q.
func pose(q: Dictionary) -> Dictionary:
	return InspectAnims.pose(d.anim, t) if t >= 0.0 else q


## Transformation de la main, adoucie depuis la pose d'un arrêt ou d'une reprise.
func smooth(x: Transform3D) -> Transform3D:
	return x if _blend >= 1.0 else _from.interpolate_with(x, smoothstep(0.0, 1.0, _blend))


func _fade() -> void:
	_from = d.transform
	_blend = 0.0


func _can() -> bool:
	var p: Player = d.p
	return p.tool != Player.Tool.NONE and d.steady() and d.on and not p.locked and not p.menu_open \
		and not is_instance_valid(p.grabbed) and not p.pointer.is_valid() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
