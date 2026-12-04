class_name NetClock
extends RefCounted
## Horloge d'un autre joueur vue d'ici (multijoueur) : ses messages portent son heure en ms sur 16 bits (Wire.POSE,
## Wire.FRAGS) ; on la déroule (secondes continues) et on estime l'écart avec la nôtre sur le paquet le plus rapide,
## qui remonte doucement si la route s'allonge. play() : son heure à montrer maintenant, DELAY en arrière, pour avoir
## toujours deux paquets à interpoler malgré la gigue des relais. Un long silence repart de zéro (le compteur a pu
## faire le tour).

const DELAY := 0.1  ## s de retard voulu : deux paquets de pose (20 par seconde) d'avance
const DRIFT := 0.02  ## remontée de l'écart vers un paquet plus lent (part par paquet)
const RESET := 10.0  ## s de silence avant de repartir de zéro

var _u := 0.0  ## dernière heure déroulée (s)
var _last := 0  ## dernière heure reçue (ms, 16 bits)
var _off := 0.0  ## notre heure moins la sienne (s)
var _heard := -INF  ## notre heure au dernier paquet
var _has := false
var epoch := 0  ## augmente quand l'horloge repart de zéro : les heures d'avant ne se comparent plus


## Heure déroulée (s) d'un horodatage reçu maintenant ; un paquet en retard rend une heure antérieure.
func stamp(ms: int) -> float:
	var now := local()
	if not _has or now - _heard > RESET:
		if _has:
			epoch += 1
		_has = true
		_u = 0.0
		_last = ms
		_off = now
		_heard = now
		return _u
	var d := ((ms - _last + 32768) & 0xFFFF) - 32768  # écart signé, au plus une demi-tour de compteur
	var u := _u + d / 1000.0
	if d > 0:
		_u = u
		_last = ms
	var off := now - u
	_off = off if off < _off else lerpf(_off, off, DRIFT)
	_heard = now
	return u


## Son heure à montrer maintenant (s, déroulée).
func play() -> float:
	return local() - _off - DELAY


## Vrai si rien n'est arrivé depuis s secondes.
func silent(s: float) -> bool:
	return local() - _heard > s


static func local() -> float:
	return Time.get_ticks_usec() / 1000000.0
