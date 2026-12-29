class_name PickAuto
extends RefCounted
## Frappe continue de la pioche (amélioration « pick_auto ») : un clic sur un bloc lance la pioche, qui frappe au rythme
## de sa cadence tant qu'un bloc est visé, au travers des pépites devant lui (block : leur calque n'est pas lu). Sans
## bloc visé, elle attend sans frapper dans le vide ; revisé avant `pick_auto_grace` s, elle reprend, sinon elle
## s'arrête. L'outil changé, un menu, un écran, un levier tenu ou les mains pleines l'arrêtent aussi. Le clic maintenu
## frappe comme avant (Player). Bloc bonus cassé : suspendue tant que ses étoiles volent (suspend, BonusStars), pour ne pas
## casser d'autres blocs sans le vouloir ; un nouveau clic sur un bloc, voulu, la relance aussitôt.

var on := false
var _lost := 0.0  # s passées sans bloc visé
var _paused := false  # suspendue (suspend)


## Clic de l'action principale : lancée s'il vise un bloc (ou ce qui se frappe), pioche en main.
func press(p: Player) -> void:
	if GameState.enabled("pick_auto") and p.tool == Player.Tool.PICKAXE and p.held.is_empty() and block(p):
		on = true
		_lost = 0.0
		_paused = false


## En suspens jusqu'à la fin de l'envol des étoiles d'un bloc bonus, ou au prochain clic sur un bloc.
func suspend() -> void:
	_paused = true


## À chaque image physique : frappe quand la cadence le permet, tant qu'un bloc est visé.
func tick(p: Player, delta: float) -> void:
	if not on:
		return
	if p.locked or p.menu_open or is_instance_valid(p.grabbed) or p.pointer.is_valid() or p.tool != Player.Tool.PICKAXE \
			or not p.held.is_empty() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		on = false
		return
	_paused = _paused and p.world.bonuses.flying()
	if _paused:
		return
	if not block(p):
		_lost += delta
		if _lost > float(Economy.data.pick_auto_grace):
			on = false
		return
	_lost = 0.0
	if Input.is_action_pressed("hit") or p.cooldown > 0.0 or not p.deploy.steady():
		return  # le clic maintenu frappe déjà ; coup en cours ; pioche pas encore en main
	p._use()
	if p.cooldown <= 0.0:  # rien n'est parti (écran, poste visé) : on n'insiste pas
		on = false


## Un bloc (ou ce qui se frappe) à portée du réticule, pépites ignorées : la frappe passe au travers. Jamais un bloc
## « manual » (TrialBlocks, bloc et pépites du boss : chaque coup y est voulu).
static func block(p: Player) -> bool:
	var body: Object = p._ray(1 | Player.TARGETS | Roombot.LAYER | ToolItem.LAYER).get("collider")
	return body != null and (body.has_meta("cell") or body.has_meta("on_hit")) and not body.has_meta("manual")
