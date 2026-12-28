class_name ToolDeploy
extends Node3D
## Main de la vue (enfant de la caméra) qui porte la pioche, le seau et l'aspirateur. Changer d'outil range celui en
## main puis sort le nouveau (balance : tool_swap, [rangement, sortie] en s), à l'animation de déploiement portée par
## cet outil (DeployAnims, Cosmetics « <outil>_deploy ») ; l'outil ne sert qu'une fois sorti (steady). Une demande
## pendant le rangement change seulement l'outil qui sortira ; pendant la sortie, il repart vers le bas : la molette ne
## fait plus clignoter les outils. La pose tourne autour de la main de l'outil (sa pose de repos), ou de son milieu
## (Double salto). Effets, dans fx (frère de la main, qui suit sa pose sans se cacher avec l'outil) : cubes de la
## Téléportation et de la Pixelisation (ToolBits), copies de l'Écho (ToolGhosts), préparés d'avance (_prepare : au
## lancement et au changement de skin, pas au milieu d'une sortie) ; aura (ToolAura) : néon de la Surtension, feu du
## skin Forgé. Skin ou animation tirés au hasard (restyle) : l'outil en main rentre comme avant, ressort au nouveau.
## Inspection (inspect, touche Y) : variante de l'animation jouée sur l'outil en main, sans le ranger. Emotes : pioche
## levée, seau sur la tête (emote, emote_k ; Emotes.hand). Réglage « left_tools » : la main du joueur passe à gauche,
## en miroir de toute sa pose (jamais celle d'un autre joueur : un hologramme tient tout de la main droite).
## Porteur p : le joueur, ou la main de la vue d'un autre joueur (SpectateHand) ; il fournit cam, world, tool, pick,
## bucket, vac et reskin() ; skins et palier de pioche lus par worn et tier (les nôtres par défaut).

const PLAIN := [Player.Tool.PANINI, Player.Tool.SCREWDRIVER, Player.Tool.FUSE]  # sans skin ni animation de déploiement

var p  ## Player, ou SpectateHand
var worn: Callable = Cosmetics.worn  ## skin porté d'une liste (Cosmetics)
var tier := func() -> int: return GameState.pickaxe  ## palier de la pioche (couleur de sa tête)
var shown := Player.Tool.NONE  # outil dans la main, peut-être en train de sortir ou de rentrer
var k := 0.0  # sortie : 0 rangé, 1 en main
var on := true  # faux en vue écran : rien en main
var anim := "rise"  # animation de l'outil montré
var aura := ToolAura.new()
var fx := Node3D.new()
var bits := ToolBits.new()
var ghosts := ToolGhosts.new()
var inspect := ToolInspect.new()
var emote := 0  ## Emotes.PICK ou BUCKET : l'outil en main sert à l'emote (Emotes.hand)
var emote_k := 0.0  ## 0 à 1 : de sa pose en main à celle de l'emote ; au-dessus de 0, il ne sert pas
var _restyle := false  # tirage au hasard en cours : l'outil en main rentre à l'ancien skin (_old_key), puis tout se rhabille
var _old_key := ""
var _tools := {}  # Player.Tool -> [nœud, main dans la vue, milieu dans la vue]


func setup(player) -> void:
	p = player
	_tools = {Player.Tool.PICKAXE: [p.pick, Pickaxe.AT], Player.Tool.BUCKET: [p.bucket, Bucket.REST],
		Player.Tool.VACUUM: [p.vac, VacuumGun.REST]}
	_tools[Player.Tool.PANINI] = [p.snacker.model if p is Player else p.snack, SnackUse.REST]
	if p is Player:  # le tournevis n'existe que chez soi : le réseau ne le montre pas
		_tools[Player.Tool.SCREWDRIVER] = [p.driver, Screwdriver.REST]
		_tools[Player.Tool.FUSE] = [p.fuse_hand, FuseHand.REST]
	for t in _tools:  # milieu de l'outil au repos, d'après ses maillages
		var n: Node3D = _tools[t][0]
		_tools[t].append(n.transform * ToolItem.bounds(n).get_center())
	add_child(aura)
	inspect.d = self
	add_child(inspect)
	p.cam.add_child(fx)
	fx.add_child(bits)
	fx.add_child(ghosts)
	bits.setup(p.world)
	_prepare()


## Outil en main, sorti et prêt à servir.
func steady() -> bool:
	return shown == p.tool and k >= 1.0 and emote_k <= 0.0


## L'outil en main part d'un coup (lancé, rendu à la forge) : pas de rangement.
func drop() -> void:
	shown = Player.Tool.NONE
	k = 0.0
	apply()


## Skin ou animation changés (Cosmetics).
func reskin() -> void:
	anim = _anim_of(shown)
	aura.strip()
	bits.forget()
	ghosts.forget()
	_prepare()
	apply()


## change() (Cosmetics.reroll) change peut-être les skins : sans outil en main, tout se rhabille aussitôt ; sinon, si
## le sien change, il rentre d'abord à l'ancien skin et à l'ancienne animation. Vrai si un skin a changé.
func restyle(change: Callable) -> bool:
	var key := "" if shown == Player.Tool.NONE else _key(shown)
	if not change.call():
		return false
	if not on or k <= 0.0 or key.is_empty() or (key == _key(shown) and anim == _anim_of(shown)):
		p.reskin()
	else:
		_old_key = key
		_restyle = true
	return true


func _process(delta: float) -> void:
	var swap: Array = Economy.data.tool_swap
	inspect.step(delta)
	if shown != p.tool or _restyle:
		k = maxf(k - delta / float(swap[0]), 0.0)
		if k <= 0.0:
			if _restyle:
				_restyle = false
				p.reskin()
			shown = p.tool
			anim = _anim_of(shown)
	elif k < 1.0:
		var was := k
		k = minf(k + delta / float(swap[1]), 1.0)
		var at := DeployAnims.STRIKE if anim == "surge" else 0.5  # Surtension : quand le tube prend
		if was < at and k >= at:
			aura.flash()
	apply()


const MIRROR := Transform3D(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK, Vector3.ZERO)


## Visibilité des outils et pose de la main.
func apply() -> void:
	if _tools.is_empty():
		return
	for t in _tools:
		_tools[t][0].visible = on and t == shown and k > 0.0
	if shown == Player.Tool.NONE:
		transform = Transform3D.IDENTITY
		aura.follow(null, Vector3.ZERO, 0.0)
		bits.clear()
		ghosts.clear()
		return
	var q := inspect.pose(DeployAnims.pose(anim, k, shown != p.tool or _restyle))
	var c: Vector3 = _tools[shown][2 if q.get("center", false) else 1]
	var tool: Node3D = _tools[shown][0]
	var e := emote if [emote, shown] in [[Emotes.PICK, Player.Tool.PICKAXE], [Emotes.BUCKET, Player.Tool.BUCKET]] else Emotes.NONE
	transform = Emotes.hand(e, emote_k, inspect.smooth(DeployAnims.hand(q, c)), tool)
	if p is Player and Settings.get_value("left_tools"):
		transform = MIRROR * transform
	visible = q.shown
	var key := _old_key if _restyle else _key(shown)
	var glow := "neon" if anim == "surge" else ("fire" if key.get_slice(":", 1) == "forge" else "")
	aura.follow(tool if on and not glow.is_empty() else null, c, k, glow if not glow.is_empty() else "neon")
	fx.transform = transform
	if on and q.has("bits"):
		bits.teleport(tool, key, q.bits)
	elif on and int(q.get("voxels", 0)) > 0:
		bits.voxels(tool, key, q.voxels)
	else:
		bits.clear()
	if on and q.has("echo") and float(q.echo) < DeployAnims.MERGE + ToolGhosts.FADE:  # fondues : plus rien à jouer
		ghosts.echo(tool, key, q.echo)
	else:
		ghosts.clear()


## Clé des cubes et des copies d'un outil : son nœud, son skin, le palier de la pioche (couleur de sa tête).
func _key(t: Player.Tool) -> String:
	return "%s:%s:%d" % [_tools[t][0].name, "" if t in PLAIN else worn.call(Player.id_of(t)), tier.call()]


## Sommets, voxels et copies des outils qui en auront besoin, calculés d'avance.
func _prepare() -> void:
	for t in _tools:
		var a := _anim_of(t)
		if a in ["pixelate", "teleport"]:
			bits.prepare(_tools[t][0], _key(t), a == "pixelate")
		elif a == "echo":
			ghosts.prepare(_tools[t][0], _key(t))


func _anim_of(t: Player.Tool) -> String:
	return "rise" if t == Player.Tool.NONE or t in PLAIN else worn.call(Player.id_of(t) + "_deploy")
