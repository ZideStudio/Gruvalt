class_name RoombotEscape
extends RefCounted
## Ce qui débloque un Roombot (un par robot). Il bute : détour de biais, et sa pépite est oubliée, pour de bon s'il n'a
## pas d'autre robot contre lui (Roombots.abandon : derrière le lit, sous un meuble). Il ne s'en rapproche plus :
## abandonnée aussi. Pris dans la grille (trou entre deux piles, largué ou frappé dedans) : il saute hors des croix ;
## coincé ailleurs trop longtemps, vers le milieu de la salle. Rien de tout cela tant qu'il cède au joueur (RoombotAvoid).

const WINDOW := 0.8  # fenêtre où juger qu'il n'avance plus (s)
const BUDGE := 0.2  # en deçà, sur une fenêtre, il est bloqué (m)
const DETOUR := 0.7  # (s)
const BAN := 15000  # pépite oubliée un moment, un autre robot le gênant (ms)
const PROGRESS := 0.3  # rapprochement de sa pépite qui compte (m)
const GIVE_UP := 6.0  # sans s'en rapprocher, contournement des croix compris : hors d'atteinte (s)
const ROAM := 1.0  # tant qu'il reste si près de son point d'ancrage en voulant rouler, il est coincé (m)
const CAGED := 1.5  # coincé dans le carré des croix avant d'en sauter (s)
const TRAPPED := 8.0  # coincé ailleurs avant de sauter vers le milieu de la salle (s)
const LEAP := 2.5  # longueur de ce saut (m)

var bot: Roombot
var _frame := -10
var _window := 0.0
var _last := Vector2.ZERO
var _anchor := Vector2.ZERO
var _held := 0.0
var _detour := 0.0
var _dir := Vector2.ZERO
var _banned := {}  # pépites oubliées un moment -> fin de l'interdiction (ms)
var _chase: Fragment
var _closest := 0.0
var _since := 0.0


func banned(f: Fragment, now: int) -> bool:
	return _banned.get(f, 0) > now


## Direction voulue, remplacée le temps d'un détour.
func steer(d: Vector2, delta: float) -> Vector2:
	if _detour <= 0.0:
		return d
	_detour -= delta
	return _dir


## Après chaque choix de vitesse want, en p (xz de l'étage).
func check(delta: float, p: Vector2, want: Vector2) -> void:
	var frame := Engine.get_physics_frames()
	if frame - _frame > 1 or want.length() < 0.3 or bot.avoid.yielding:  # au repos, de retour au sol, ou il cède
		_window = 0.0
		_held = 0.0
		_last = p
		_anchor = p
	_frame = frame
	_watch(delta, p)
	if want.length() < 0.3:
		return
	if p.distance_to(_anchor) > ROAM:
		_anchor = p
		_held = 0.0
	_held += delta
	var fleet := bot.fleet
	if fleet.paths.inside(p) and _held > CAGED:
		bot.air.hop(fleet.paths.exit(p))
		return
	if _held > TRAPPED:
		var to := p - p.normalized() * LEAP
		bot.air.hop(fleet.paths.exit(to) if fleet.paths.inside(to) else to)
		return
	_window += delta
	if _window < WINDOW:
		return
	_window = 0.0
	if p.distance_to(_last) < BUDGE:
		_detour = DETOUR
		var side := 1.0 if randf() < 0.5 else -1.0
		_dir = want.normalized().rotated(randf_range(PI * 0.4, PI * 0.9) * side)
		if bot.target:
			_lose(not _crowded())
	_last = p


## Sa pépite : s'il ne s'en rapproche plus, elle est hors d'atteinte.
func _watch(delta: float, p: Vector2) -> void:
	var t := bot.target
	if bot.state != Roombot.State.SEEK or t == null or not t.active:
		_chase = null
		return
	var d := p.distance_to(bot.fleet.where(t))
	if t != _chase or d < _closest - PROGRESS:
		_chase = t
		_closest = d
		_since = 0.0
		return
	if not bot.avoid.yielding:  # le joueur sur sa route ou sur sa pépite : ce n'est pas elle qui est hors d'atteinte
		_since += delta
	if _since > GIVE_UP:
		_lose(true)


## Sa pépite oubliée : pour toute la flotte tant qu'elle ne bouge pas (for_good), sinon par lui seul, un moment.
func _lose(for_good: bool) -> void:
	if for_good:
		bot.fleet.abandon(bot.target)
	else:
		_banned[bot.target] = Time.get_ticks_msec() + BAN
	bot.target = null
	_chase = null


## Un autre robot posé contre lui : c'est peut-être lui qui le gêne, pas un meuble.
func _crowded() -> bool:
	for o in bot.fleet.bots:
		if o != bot and o.state != Roombot.State.AIR and o.state != Roombot.State.WAIT \
				and o.position.distance_to(bot.position) < Roombots.SPACE + 0.3:
			return true
	return false
