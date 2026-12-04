class_name SpectateRender
extends RefCounted
## Cadence et résolution de la vue d'un joueur regardé (SpectateView). Face au grand écran (à toute distance) : une
## image à chaque image, pleine résolution, MSAA 2× en graphismes hauts et épiques. De dos : une image sur BACK, à
## mi-résolution (l'écran ne fige pas quand on se retourne). Page ou vue sans image : rien. On y monte tout de suite,
## on n'en redescend qu'après HOLD s (pas de réallocations en rafale). Garde-fou : si nos images dépassent le budget
## (max_fps, sinon l'écran) pendant SLOW s, face à l'écran on passe à une image sur deux, et on remonte après CALM s.

enum Tier { OFF, BACK, FRONT }

const ON := 0.25  ## cosinus pour passer face à l'écran
const OFF := 0.1  ## cosinus pour le quitter (hystérésis)
const BACK := 4
const HOLD := 0.5
const SLOW := 1.0
const CALM := 5.0

var tier := Tier.OFF
var skip := 1  ## face à l'écran : une image sur skip
var _vp: SubViewport
var _held := 0.0
var _slow := 0.0
var _calm := 0.0
var _frame := 0


func _init(vp: SubViewport, level: int) -> void:
	_vp = vp
	_vp.msaa_3d = Viewport.MSAA_2X if level >= 2 else Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Chaque image : shown, l'image a où se montrer ; dot, cosinus entre notre regard et l'écran.
func update(delta: float, shown: bool, dot: float) -> void:
	var want := Tier.OFF
	if shown:
		want = Tier.FRONT if dot > (OFF if tier == Tier.FRONT else ON) else Tier.BACK
	_held = _held + delta if want < tier else 0.0
	if want > tier or (want < tier and (_held >= HOLD or want == Tier.OFF)):
		tier = want
		_vp.scaling_3d_scale = 0.5 if tier == Tier.BACK else 1.0
	_budget(delta)
	_frame += 1
	var every := BACK if tier == Tier.BACK else skip
	var draw := tier != Tier.OFF and _frame % every == 0
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if draw else SubViewport.UPDATE_DISABLED


## Pour la console (net spectate).
func info() -> String:
	return "%s · une image sur %d · échelle %.1f" % [["éteinte", "de dos", "face à l'écran"][tier],
		BACK if tier == Tier.BACK else skip, _vp.scaling_3d_scale]


func _budget(delta: float) -> void:
	var fps := float(Engine.max_fps) if Engine.max_fps > 0 else DisplayServer.screen_get_refresh_rate()
	var target := 1.0 / maxf(fps if fps > 0.0 else 60.0, 1.0)
	if delta > target * 1.3:
		_slow += delta
		_calm = 0.0
	else:
		_calm += delta
		_slow = maxf(_slow - delta * 0.5, 0.0)
	if _slow >= SLOW and skip == 1 and tier == Tier.FRONT:
		skip = 2
		_slow = 0.0
	elif _calm >= CALM and skip > 1:
		skip = 1
		_calm = 0.0
