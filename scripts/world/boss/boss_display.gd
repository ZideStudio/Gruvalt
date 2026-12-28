class_name BossDisplay
extends RefCounted
## Ce que le boss (BossTrial) montre : l'écran d'alerte et le sous-titre de son décompte, le repère au-dessus de la face
## à attaquer.

var trial: BossTrial
var w: MineFloor
var _shown := ""  # dernier état de l'écran appliqué (texte et couleurs)


func _init(boss: BossTrial) -> void:
	trial = boss
	w = boss.w


## Écran d'alerte : fond bg et texte fg, inversés si swap ; sous-titre sub. Rien n'est repeint tant que rien ne change.
func screen(text: String, bg: Color, fg: Color, swap: bool, sub := "") -> void:
	var key := text + sub + str(swap) + bg.to_html()
	if key == _shown:
		return
	_shown = key
	w.board.show_alert(text, fg if swap else bg, bg if swap else fg, sub)


## Le prochain écran se repeint, même identique : une épreuve est passée dessus.
func repaint() -> void:
	_shown = ""


## Malus des épreuves ratées, en toutes lettres.
func penalty_text() -> String:
	if trial.fails > 1:
		return trial.tr("BOSS_PENALTIES") % [trial.fails, int(trial.penalty)]
	return trial.tr("BOSS_PENALTY") % int(trial.penalty)


## Sous-titre du décompte : le malus des épreuves ratées à leur retour, puis ce qu'il reste à faire ; bonus : une
## pépite dorée vient d'être cassée.
func caption(bonus: bool) -> String:
	if trial.phase == BossTrial.Phase.RETURN:
		return penalty_text() if trial.penalty > 0.0 else ""
	if bonus:
		return trial.tr("BOSS_BONUS") % int(trial.spec.gold_time)
	if trial.phase == BossTrial.Phase.SCATTER:
		return trial.tr("BOSS_BLOCKS") % trial.scatter.left() if trial.scatter.hot else ""
	var block := trial.block
	if block == null or block.nubs.live.is_empty():
		return ""
	if block.nubs.live.size() > 1:
		return trial.tr("BOSS_SIDE")
	return trial.tr("BOSS_RED") % block.nubs.left()


## Repère au-dessus de la face à attaquer (pas sur ses pépites), la plus proche de celles en jeu ; parti dès sa
## première pépite rouge cassée, revenu une fois la face finie.
func cue() -> void:
	w.hud.cue.color = BossTrial.CUE
	w.hud.cue.point(_face_spot)


func _face_spot() -> Variant:
	var block := trial.block
	if trial.phase != BossTrial.Phase.FIGHT or not is_instance_valid(block) or block.nubs.live.is_empty():
		return null
	var n := block.nubs
	if n.current in n.live:
		return null
	var me := w.player.global_position
	var best: Variant = null
	for f in n.live:
		var p := n.to_global(BossNubs.NORMALS[f] * n.half + Vector3.UP * n.half * 1.8)
		if best == null or me.distance_squared_to(p) < me.distance_squared_to(best):
			best = p
	return best
