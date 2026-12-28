class_name BucketAnim
extends Node3D
## Animations du seau (Bucket), un seul nœud dans le monde pour toutes, comme Engulf (jamais enfant du seau : un seau
## lancé copie ses maillages). Coup d'écope : le seau part sur le côté, la bouche tournée vers l'intérieur, balaie bas
## vers le centre puis remonte, redressé. Pépites prises : leurs copies filent à sa bouche sur une courbe en
## rapetissant, comptées à l'arrivée (le tas monte alors). Versement : secousse continue et fluide une fois renversé.

const FLY := 0.2  # s : d'une pépite prise à la bouche du seau
const SHRINK := 0.35  # taille d'une copie à l'arrivée
const ARC := 0.35  # m : bosse de la courbe au-dessus de la droite
const SHAKE_HZ := 12.0
const SHAKE := Vector2(0.035, 0.005)  # secousse du versement : roulis (rad), hauteur (m)
const SHAKE_IN := 0.15  # s pour qu'elle atteigne son ampleur
const SHAKEN := 2.2  # ampleur quand le joueur le secoue (Bucket.shaking)
## Coup d'écope, depuis REST et LOOK du seau : [décalage, rotation en plus, part de la durée].
const SWEEP := [[Vector3(0.1, -0.07, 0.02), Vector3(-0.35, 0, 0.6), 0.3], [Vector3(-0.12, -0.1, -0.05), Vector3(-0.25, 0, 0.25), 0.4],
	[Vector3.ZERO, Vector3.ZERO, 0.3]]

var b: Bucket
var _flying: Array = []  # [copie, départ, avancée 0..1, minerai, valeur, nombre, taille de départ]
var _spare: Array[MeshInstance3D] = []
var _shake := 0.0  # s de secousse écoulées


func setup(bucket: Bucket) -> void:
	b = bucket
	set_process(false)


## Coup d'écope en trois temps, sur time s.
func sweep(time: float) -> void:
	var tw := b.restart()
	for key in SWEEP:
		tw.tween_property(b, "position", Bucket.REST + key[0], time * key[2])
		tw.parallel().tween_property(b, "rotation", Bucket.LOOK + key[1], time * key[2])


## Pépites prises : les vraies quittent le monde tout de suite, leurs copies filent au seau.
func take(fs: Array) -> void:
	for f: Fragment in fs:
		var mi: MeshInstance3D
		if _spare.is_empty():
			mi = MeshInstance3D.new()
			add_child(mi)
		else:
			mi = _spare.pop_back()
			mi.visible = true
		mi.mesh = f.mesh.mesh
		mi.material_override = f.mesh.material_override
		mi.global_transform = f.mesh.global_transform
		_flying.append([mi, mi.global_position, 0.0, f.mat, f.value, f.count, mi.scale])
		f.deactivate()
	set_process(true)


## Pépites en vol, pas encore comptées dans le seau : leur place est déjà prise.
func in_flight() -> int:
	var n := 0
	for e in _flying:
		n += e[5]
	return n


## Seau rangé : tout ce qui vole y entre d'un coup.
func flush() -> void:
	for e in _flying:
		_land(e)
	_flying.clear()
	_shake = 0.0


func _process(delta: float) -> void:
	var mouth := b.mouth()
	for k in range(_flying.size() - 1, -1, -1):
		var e: Array = _flying[k]
		e[2] = minf(e[2] + delta / FLY, 1.0)
		var t: float = e[2]
		var from: Vector3 = e[1]
		var mid := (from + mouth) / 2.0 + Vector3.UP * ARC
		e[0].global_position = from.lerp(mid, t).lerp(mid.lerp(mouth, t), t)  # courbe de Bézier
		e[0].scale = e[6] * lerpf(1.0, SHRINK, t * t)
		if t >= 1.0:
			_land(e)
			_flying.remove_at(k)
	_pour_shake(delta)
	if _flying.is_empty() and not b.pouring:
		set_process(false)


## Une copie arrivée : sa pépite compte dans le seau (sinon, place prise entre-temps : elle retombe de la bouche).
func _land(e: Array) -> void:
	var mi: MeshInstance3D = e[0]
	mi.visible = false
	_spare.append(mi)
	if GameState.scoop(e[3], e[4], e[5]):
		b.p.world.sfx.at("pick", b.mouth(), -12.0, 0.15)
		return
	b.p.world.spawn_fragment(e[3], e[4], b.mouth(), Vector3.ZERO, e[5])


## Versement : une fois le seau renversé (bascule finie), roulis et hauteur oscillent vite, l'ampleur montant en douceur.
func _pour_shake(delta: float) -> void:
	if not b.pouring or b.tilting():
		_shake = 0.0
		return
	_shake += delta
	var amp := minf(_shake / SHAKE_IN, 1.0) * (SHAKEN if b.shaking() else 1.0)
	var wave := sin(_shake * TAU * SHAKE_HZ)
	b.rotation.z = Bucket.POUR.z + wave * SHAKE.x * amp
	b.position.y = Bucket.POUR_AT.y + cos(_shake * TAU * SHAKE_HZ) * SHAKE.y * amp
