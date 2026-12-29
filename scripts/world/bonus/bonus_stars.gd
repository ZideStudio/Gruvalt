class_name BonusStars
extends Node3D
## Étoiles d'un bloc bonus cassé (BonusBlock.stars) : l'une après l'autre, elles filent du bloc vers le joueur, tournent
## une seconde autour de lui, face à lui et devant ses yeux, puis s'envolent en rétrécissant et s'effacent. Le bonus part alors
## (Bonuses.arrived). Elles suivent le joueur, qui reste libre de ses mouvements. Sons : une note par étoile qui arrive, de plus
## en plus haute, un scintillement pendant le tour, un souffle à l'envol.

const GATHER := 0.4  # du bloc au joueur (s)
const LAG := 0.25  # écart entre la première et la dernière au départ (s)
const ORBIT := 1.0  # tour autour du joueur, toutes arrivées (s)
const RISE := 0.45  # envol (s)
const SPIN := 7.5  # rad/s autour du joueur
const RADIUS := 1.15  # m
const BELOW := 0.2  # sous les yeux (m)
const WAVE := 0.13  # elles montent et descendent en tournant (m)
const SMALL := 0.5  # taille près du joueur : un bloc en fait de grosses
const ARC := 0.7  # détour vers le haut entre le bloc et le joueur (m)
const HIGH := 3.2  # hauteur gagnée à l'envol (m)
const NOTES := 5  # sons synth_bonus_star_1 à 5

var b: Bonuses
var _from: Array[Transform3D]
var _stars: Array[MeshInstance3D] = []
var _t := 0.0
var _heard := 0  # étoiles arrivées
var _flown := false


func _init(bonuses: Bonuses, from: Array[Transform3D]) -> void:
	b = bonuses
	_from = from


func _ready() -> void:
	for x in _from:
		var mi := MeshInstance3D.new()
		mi.mesh = BonusBlock.mesh(b.w)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = x
		_stars.append(mi)
	b.w.sfx.ui("synth_bonus_spin", -9.0)


func _process(delta: float) -> void:
	_t += delta
	var eye := b.w.player.cam.global_position
	var up := clampf((_t - LAG - GATHER - ORBIT) / RISE, 0.0, 1.0)
	if up > 0.0 and not _flown:
		_flown = true
		b.w.sfx.ui("synth_bonus_rise", -7.0)
	var n := _stars.size()
	var came := 0
	for k in n:
		var g := clampf((_t - LAG * k / maxf(n - 1.0, 1.0)) / GATHER, 0.0, 1.0)
		came += int(g >= 1.0)
		_place(k, eye, smoothstep(0.0, 1.0, g), up)
	while _heard < came:
		b.w.sfx.ui("synth_bonus_star_%d" % (mini(_heard, NOTES - 1) + 1), -10.0)
		_heard += 1
	if up >= 1.0:
		queue_free()
		b.arrived()


## g : avancée du bloc (0) à sa place autour du joueur (1) ; up : envol.
func _place(k: int, eye: Vector3, g: float, up: float) -> void:
	var a := TAU * k / _stars.size() + SPIN * _t + up * up * 2.5
	var side := Vector3(cos(a), 0.0, sin(a))
	var to := eye + side * RADIUS * (1.0 - 0.45 * up) + Vector3.UP * (WAVE * sin(a * 2.0) - BELOW + HIGH * up * up)
	var from := _from[k].origin
	var pos := from.lerp(to, g) + Vector3.UP * ARC * sin(g * PI)
	var out := eye - pos
	var face := _from[k].basis
	if out.length() > 0.05 and absf(out.normalized().y) < 0.99:
		face = Basis.looking_at(-out) * Basis(Vector3.BACK, 0.35 * sin(_t * 6.0 + k))  # face (+z) au joueur, en se dandinant
	var turn := Basis(_from[k].basis.get_rotation_quaternion().slerp(face.get_rotation_quaternion(), g))
	var mi := _stars[k]
	mi.global_transform = Transform3D(turn.scaled(Vector3.ONE * lerpf(1.0, SMALL, g) * (1.0 - 0.7 * up)), pos)
	mi.transparency = up
