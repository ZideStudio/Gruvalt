class_name ArBoss
extends PanelContainer
## Boss des lunettes RA (ArOverlay), en haut au centre, seulement pendant un combat (BossTrial de l'étage) : temps
## restant, puis selon la phase : pépites rouges cassées (de la face en jeu, ou des quatre d'un boss à frénésie), blocs
## rouges cassés, malus des épreuves ratées, ou, pendant les épreuves (décompte en pause, estompé), faces finies ou
## épreuve de la frénésie en cours.

const TIME_FONT := 18
const FONT := 11
const PAUSED := 0.5  # opacité du décompte arrêté

var w: MineFloor
var _time: Label
var _info: Label
var _red: Icon


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ArOverlay.style())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = ArOverlay.MARGIN
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	_time = UiKit.label(col, "", TIME_FONT)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	_red = UiKit.icon(row, "cube", 9, BossTrial.RED)
	_red.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info = UiKit.label(row, "", FONT)


## Combat en cours à l'étage (décompte lancé, ni fini ni perdu), sinon null.
func fight() -> BossTrial:
	if not is_instance_valid(w.level):
		return null
	for c in w.level.get_children():
		if c is BossTrial and c.phase in [BossTrial.Phase.FIGHT, BossTrial.Phase.SCATTER, BossTrial.Phase.TRIAL, BossTrial.Phase.RETURN]:
			return c
	return null


func _process(_delta: float) -> void:
	if not visible:
		return
	var b := fight()
	if b == null:
		return
	var paused := b.phase == BossTrial.Phase.TRIAL
	var shown := ceili(b.left)
	var flash := not paused and shown <= BossTrial.FLASH and floori(b.t / BossTrial.BLINK) % 2 == 1
	_time.text = "%d s" % shown
	_time.add_theme_color_override("font_color", BossTrial.RED if flash else UiKit.TEXT)
	_time.modulate.a = PAUSED if paused else 1.0
	var penalty := b.phase == BossTrial.Phase.RETURN and b.penalty > 0.0
	_red.visible = not paused and not penalty
	if paused and b.quad():
		_info.text = tr("AR_BOSS_TRIALS") % [b.frenzy.index + 1, b.frenzy.count]
	elif paused:
		_info.text = tr("AR_BOSS_FACES") % [b.stage + 1, BossTrial.stages_of(b.spec)]
	elif penalty:
		_info.text = b.display.penalty_text()
	elif b.phase == BossTrial.Phase.SCATTER:
		var total := int(b.spec.blocks)
		_info.text = tr("AR_BOSS_BLOCKS") % [total - b.scatter.left(), total]
	else:
		_info.text = tr("AR_BOSS_RED") % [_broken(b), int(b.spec.nubs) * (4 if b.quad() else 1)]
	offset_left = 0.0  # reste centré quand le texte raccourcit
	offset_right = 0.0


## Pépites rouges cassées sur la face en jeu, ou sur les quatre. Bloc pas encore posé : ce qui précède, vide, ne compte
## pas.
func _broken(b: BossTrial) -> int:
	if b.phase != BossTrial.Phase.FIGHT or b.block == null or b.block.nubs.left() == 0:
		return 0
	var n := b.block.nubs
	var faces: Array = range(n.slots.size()) if b.quad() else [n.live[0]]
	return faces.reduce(func(total, f): return total + n.slots[f].filter(func(s): return not s.alive).size(), 0)
