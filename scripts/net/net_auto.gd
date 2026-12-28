class_name NetAuto
extends RefCounted
## Multijoueur automatique (paramètre auto_multiplayer, actif par défaut), si Steam le permet (compte connecté). Au
## lancement, on cherche la partie ouverte d'un ami en ligne (même version) et on la rejoint (plusieurs : au hasard
## parmi celles des amis favoris, sinon parmi toutes, NetGames) ; sinon, au bout de SEARCH secondes, on héberge en
## silence (ouverte à nos amis selon friends_open). Seul dans la sienne, on surveille
## ses amis : l'un a une partie ouverte, on la rejoint ; s'il y est seul lui aussi, hébergée par le multijoueur
## automatique (présence `ga`, NetRoster.presence ; inconnue : comme seul), seulement si elle est plus ancienne (numéro
## plus petit) : deux amis lancés ensemble finissent dans une seule partie, sans aller-retour. Un groupe où l'on n'a
## pas pu entrer est écarté pour la session. Le joueur reprend la main (quitter, créer, rejoindre ; exclu) : plus rien d'automatique
## jusqu'au prochain lancement, sauf s'il rallume le paramètre.

const SEARCH := 4.0  ## s laissées aux présences des amis avant d'héberger
const WATCH := 10.0  ## s entre deux regards sur les parties des amis, seul dans la nôtre

var n: Node  ## Net
var on := false  ## mode automatique en cours
var hosted := false  ## notre partie a été créée par lui : seuls, rien ne s'affiche
var _t := 0.0
var _skip := {}  ## groupe -> vrai : écarté pour la session
var _trying := 0  ## groupe qu'on essaie de rejoindre


func start() -> void:
	if not _allowed():
		return
	on = true
	hosted = false
	_t = SEARCH


func stop() -> void:
	on = false


## Chaque image (Net._process) : rejoindre une partie d'ami, sinon héberger ; seul, regarder s'il en apparaît une.
func tick(delta: float) -> void:
	if not on or n.pending:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = WATCH
	var lobby := _pick()
	if not n.in_group():
		if lobby:
			_join(lobby)
		else:
			hosted = true
			n._create(Settings.get_value("friends_open"))
	elif lobby and _alone():
		_join(lobby)


## Présence d'un ami changée : on regarde tout de suite (s'il y a lieu).
func poke(_friend: int, _app: int) -> void:
	if on and (not n.in_group() or _alone()) and _pick():
		_t = 0.0


## Entrée dans un groupe (Net._on_entered) : réussie, c'est la nôtre ou la sienne ; ratée, on l'écarte et on héberge.
func entered(ok: bool) -> void:
	if not _trying:
		return
	if not ok:
		_skip[_trying] = true
		_t = 0.0
	else:
		hosted = false
	_trying = 0


## Paramètre changé : coupé, on quitte notre partie si l'on y est seul ; rallumé, nouvelle recherche.
func setting_changed() -> void:
	var want: bool = Settings.get_value("auto_multiplayer")
	if not want and on:
		on = false
		if hosted and n.in_group() and n.members().size() <= 1:
			n._leave()
	elif want and not on and not n.in_group():
		start()


func _allowed() -> bool:
	return bool(Settings.get_value("auto_multiplayer")) and n.link != null and n.link.logged_on()


## Seuls dans la partie qu'il a hébergée pour nous.
func _alone() -> bool:
	return hosted and n.in_group() and n.members().size() <= 1


## Une partie ouverte d'un ami, au hasard parmi celles des favoris, sinon parmi toutes, hors celles écartées ; seuls
## dans la nôtre, celle d'un ami seul lui aussi ne compte que si elle est plus ancienne. 0 : aucune.
func _pick() -> int:
	var mine: int = n.link.lobby if n.link and n.in_group() else 0
	var fav := []
	var all := []
	for g in NetGames.list(n):  # seul dans une partie d'ami, il y en aurait plusieurs : ses autres amis
		var lobby: int = g[1]
		if _skip.has(lobby) or lobby == mine:
			continue
		if mine and n.link.presence(g[0], "ga") != "0" and lobby > mine:
			continue
		all.append(lobby)
		if g[3] > 0:
			fav.append(lobby)
	var from := fav if not fav.is_empty() else all
	return from.pick_random() if not from.is_empty() else 0


func _join(lobby: int) -> void:
	_trying = lobby
	if n.in_group():
		n._leave()  # la nôtre, où l'on est seul
	n._join(lobby)
