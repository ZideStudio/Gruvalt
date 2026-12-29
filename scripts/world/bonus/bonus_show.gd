class_name BonusShow
extends RefCounted
## Ce que la salle montre d'un bonus (Bonuses) : croix au sol à sa couleur, musique, sons de début, des dernières
## secondes et de fin. Filon : plafond tamisé en fondu et projecteurs de la grille à la couleur du minerai, le temps
## de son ambiance (balance.json, mood). Tient l'éclairage de la salle (w.rig.show, comme SlotShow) : ce qui le prend
## (épreuve, skin) l'arrête d'abord (stop) ; il le reprend ensuite, au prochain tick.

const LAST := 3  # dernières secondes marquées d'un son
const FADE := 0.8  # par seconde : plafond vers sa lumière

var b: Bonuses
var _lights: RoomLights
var _k := 1.0  # intensité du plafond
var _t := 0.0  # temps depuis le début (s)
var _sec := 0


func _init(bonuses: Bonuses) -> void:
	b = bonuses


func begin() -> void:
	_t = 0.0
	_sec = LAST + 1
	b.w.sfx.ui("synth_bonus_start", -3.0)
	b.w.music.bonus = true


func finish() -> void:
	stop()
	b.w.music.bonus = false
	b.w.sfx.ui("synth_bonus_end", -5.0)


func tick(delta: float) -> void:
	_t += delta
	_hold()
	if b.id != "vein":
		if ceili(b.left) <= LAST and ceili(b.left) < _sec and b.left > 0.0:
			_sec = ceili(b.left)
			b.w.sfx.ui("synth_bonus_tick", -6.0)
		return
	var moody := _t < float(Bonuses.cfg("vein").mood)
	b.w.music.bonus = moody
	var want := float(Bonuses.cfg("vein").light) if moody else 1.0
	if _lights == null or _k == want:
		return
	_k = move_toward(_k, want, delta * FADE)
	_lights.dim(_k)
	if _k == 1.0:
		_lights.grid(null)
	else:
		_lights.grid(Economy.color(BonusVein.best(b.w.blocks.spec)[0]).lerp(Color.WHITE, 0.35), lerpf(1.0, 0.6, 1.0 - _k))


## Rend l'éclairage de la salle comme on l'a trouvé.
func stop() -> void:
	if _lights != null and b.w.rig.get("show") == self:  # sinon l'étage a changé : ce n'est plus notre salle
		b.w.rig.erase("show")
		_lights.reset()
	_lights = null
	_k = 1.0


func _hold() -> void:
	if _lights != null and b.w.rig.get("show") == self or not b.w.rig.has("strip"):
		return
	_lights = RoomLights.new(b.w)
	b.w.rig.show = self
	_lights.marks(Bonuses.COLOR)
