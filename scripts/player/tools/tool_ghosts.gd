class_name ToolGhosts
extends Node3D
## Copies translucides de l'Écho (DeployAnims, jouées par ToolDeploy dans la vue) : trois copies de l'outil (maillages
## seuls, comme ToolItem) arrivent de côtés différents, en décalé, et se fondent en lui. Une teinte de fantôme par
## copie (_mats), sans transparence par maillage : seuls trois matériaux changent à chaque image. Copies faites
## d'avance (prepare) par outil et skin (key), oubliées au changement (forget).

const FROM := [Vector3(-0.24, 0.04, 0.02), Vector3(0.26, -0.02, 0.0), Vector3(0.0, -0.28, 0.04)]  # départ de chaque copie
const DELAY := 0.12  # décalage d'arrivée d'une copie à la suivante (part de l'avancement)
const FADE := 0.2  # fondu dans l'outil après MERGE (part de l'avancement)
const TINT := Color(0.78, 0.9, 1)

var _sets := {}  # key -> copies
var _mats: Array[StandardMaterial3D] = []


func _init() -> void:
	for i in FROM.size():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(TINT, 0.0)
		_mats.append(m)
	visible = false


func clear() -> void:
	visible = false


func forget() -> void:
	for copies in _sets.values():
		for c in copies:
			c.free()
	_sets.clear()
	clear()


func echo(tool: Node3D, key: String, k: float) -> void:
	prepare(tool, key)
	visible = true
	var merge := DeployAnims.MERGE
	var gone := clampf((k - merge) / FADE, 0.0, 1.0)
	for other in _sets:
		for c in _sets[other]:
			c.visible = false
	var copies: Array = _sets[key]
	for i in copies.size():
		var c: Node3D = copies[i]
		var p := clampf((k - i * DELAY) / (merge - i * DELAY), 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		c.visible = k > i * DELAY and gone < 1.0
		c.transform = Transform3D(tool.basis, tool.position + FROM[i] * (1.0 - e))
		_mats[i].albedo_color.a = lerpf(0.18, 0.5, e) * (1.0 - gone)  # de plus en plus nette en approchant


## Copies de l'outil pour key, cachées jusqu'à l'Écho.
func prepare(tool: Node3D, key: String) -> void:
	if _sets.has(key):
		return
	var copies := []
	for i in FROM.size():
		var c := tool.duplicate(0) as Node3D  # sans script ni signaux : les maillages seuls
		for n in c.find_children("*", "", true, false):
			if n is AudioStreamPlayer3D or n is GPUParticles3D or n is CPUParticles3D or n is Light3D or n.has_meta(ToolAura.META):
				n.get_parent().remove_child(n)
				n.free()
			elif n is GeometryInstance3D:
				(n as GeometryInstance3D).material_override = _mats[i]
				(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visible = false
		add_child(c)
		copies.append(c)
	_sets[key] = copies
