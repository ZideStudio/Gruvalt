class_name ToolAura
extends Node3D
## Aura de l'outil en main (ToolDeploy) : néon pour l'animation Surtension, feu pour le skin Forgé (MODES). Deux
## couches lisses par pièce de l'outil (copies de leurs maillages en enfants) : un liseré qui brille au bord de ce qu'on
## voit (RIM, de face transparent), un halo gonflé vu de l'intérieur qui s'estompe vers l'extérieur (HALO) ; les deux
## s'additionnent d'une pièce à l'autre en une lueur continue que le bloom étale. Plus une petite lampe. Douce en
## continu, elle flamboie à la sortie (flash) puis retombe. Les copies portent META : les copies de l'outil (ToolItem,
## ToolGhosts, ToolBits) les ignorent.

const META := "aura"
const MODES := {
	"neon": {"tints": [Color(0.5, 0.92, 1), Color(0.42, 0.6, 1)], "rest": 0.7, "flicker": 0.12, "speed": 0.7},
	"fire": {"tints": [Color(1, 0.32, 0.04), Color(1, 0.6, 0.16)], "rest": 0.8, "flicker": 0.15, "speed": 1.1},  # discret
}
const FADE := 1.4  # retombée de l'éclat du flash (par seconde)
const LAMP := [0.15, 3.5]  # énergie de la lampe : au repos, au plus fort du flash
const LIFT := Vector3(0, 0.08, 0)  # lampe un peu au-dessus de la main
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, %s;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform float grow = 0.004;
uniform float sharp = 2.0;
void vertex() {
	VERTEX += NORMAL * grow;
}
void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float a = %s;
	ALBEDO = tint.rgb * strength;
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
"""
## Liseré : face avant, fort au bord (fresnel). Halo : face arrière d'une coque plus grosse, fort près de l'outil et nul
## à son bord : la lueur s'efface vers l'extérieur, sans arête.
const RIM := ["cull_back", "pow(1.0 - facing, sharp)", 0.003, 1.6]
const HALO := ["cull_front", "pow(facing, sharp)", 0.022, 2.5]

var mode := ""
var _mats: Array[ShaderMaterial] = []
var _lamp := OmniLight3D.new()
var _on: Node3D  # outil habillé de ses couches
var _flash := 0.0
var _t := 0.0


func _init() -> void:
	for layer in [RIM, HALO]:
		var sh := Shader.new()
		sh.code = SHADER % [layer[0], layer[1]]
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("grow", layer[2])
		m.set_shader_parameter("sharp", layer[3])
		_mats.append(m)
	_lamp.omni_range = 1.8
	_lamp.visible = false
	add_child(_lamp)


func flash() -> void:
	_flash = 1.0


## Chaque image (ToolDeploy) : tool, l'outil à auréoler (null : aucun) ; c, sa main ; k, sa sortie (0 à 1) ; m, le mode.
func follow(tool: Node3D, c: Vector3, k: float, m := "neon") -> void:
	if tool != _on:
		strip()
		if tool:
			_dress(tool)
	mode = m
	var dt := get_process_delta_time()
	_t += dt
	_flash = maxf(_flash - dt * FADE, 0.0)
	_lamp.visible = tool != null and k > 0.0
	if not _lamp.visible:
		return
	var p: Dictionary = MODES[mode]
	var speed: float = p.speed
	var wave := (sin(_t * speed) * sin(_t * speed * 0.63 + 1.7) + 1.0) / 2.0  # flamme : irrégulière ; néon : lente
	var tint: Color = p.tints[0].lerp(p.tints[1], wave)
	var glow: float = (p.rest * (1.0 - p.flicker + p.flicker * wave) + 2.5 * _flash * _flash) * k
	_mats[0].set_shader_parameter("tint", Color(tint, minf(glow, 1.0)))
	_mats[0].set_shader_parameter("strength", 1.2 + 2.0 * _flash)
	_mats[1].set_shader_parameter("tint", Color(tint, minf(glow * 0.55, 1.0)))
	_mats[1].set_shader_parameter("strength", 1.0 + 1.5 * _flash)
	_lamp.position = c + LIFT
	_lamp.light_color = tint
	_lamp.light_energy = lerpf(LAMP[0], LAMP[1], _flash * _flash) * k


## Couches retirées (outil changé, skin refait).
func strip() -> void:
	if is_instance_valid(_on):
		for n in _on.find_children("*", "MeshInstance3D", true, false):
			if n.has_meta(META):
				n.get_parent().remove_child(n)
				n.free()
	_on = null


## Couches autour des pièces de l'outil : toutes pour la pioche, celles notées d'un skin pour les autres (pas les pépites).
func _dress(tool: Node3D) -> void:
	_on = tool
	for mi: MeshInstance3D in tool.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta(META) or not (tool is Pickaxe or mi.has_meta("skin")):
			continue
		for m in _mats:
			var s := MeshInstance3D.new()
			s.mesh = mi.mesh
			s.material_override = m
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.set_meta(META, true)
			mi.add_child(s)
