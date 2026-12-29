class_name LasersTrial
extends RoomTrial
## « Les lasers » : des faisceaux (LaserBeam) partent d'un mur de bout et filent à travers la salle. Bas : sauter
## par-dessus ; haut : passer dessous accroupi ou en glissade ; au niveau 3, rideaux verticaux percés d'une brèche.
## Chacun se charge à son mur avant de partir, et le grand écran annonce celui qui arrive sur le joueur. Les FRONT
## premiers viennent de face (du mur du grand écran), un par un ; le premier qui vient de dos s'annonce (« ATTENTION
## DERRIÈRE ! »). Touché : une vie de moins, une seconde d'invulnérabilité, le faisceau pâlit et passe à travers le
## joueur sans le pousser (LaserBeam.spend) ; par un faisceau haut, la carte
## « s'accroupir » s'affiche s'il ne l'a pas encore fait. Tenir time secondes (trials.lasers) : gagné.

const INVULNERABLE := 1.0  # après une touche (s)
const FIRST := 1.0  # avant le premier faisceau (s)
const RAIL := Color(0.16, 0.17, 0.2)
const FRONT := 4  # premiers faisceaux, tous de face et seuls
const BEHIND := 2.5  # « ATTENTION DERRIÈRE ! » au grand écran (s)

var beams: Array[LaserBeam] = []
var lives := 3
var left := 0.0
var _spawn := FIRST
var _safe := 0.0  # invulnérabilité restante (s)
var _flash := 0.0
var _half := 10.0
var _launched := 0
var _behind := -1.0  # annonce du premier faisceau de dos (s restantes ; -1 : pas encore venu)
var _help: CrouchHelp


func _init(world: MineFloor, lvl: int) -> void:
	super(world, lvl)
	kind = "lasers"
	dim = 0.15


func begin() -> void:
	_half = MineFloor.ROOM_HALF
	_help = CrouchHelp.new(w)
	lives = int(value("lives"))
	left = value("time")
	var steel := w.material(RAIL)
	for s in [-1.0, 1.0]:  # rails des émetteurs, le long des murs latéraux, aux deux hauteurs
		for y in [LaserBeam.LOW_Y, LaserBeam.HIGH_Y]:
			w.box(self, Vector3(0.08, 0.08, _half * 2.0 - 1.0), Vector3(s * (_half - 0.05), y, 0.0), steel)


func play(delta: float) -> void:
	left -= delta
	_safe = maxf(_safe - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_spawn -= delta
	if _spawn <= 0.0 and left > 2.0:
		_spawn = value("gap")
		var early := _launched < FRONT
		var side := -1.0 if early or share.rng.randf() < 0.5 else 1.0  # -1 : du mur du grand écran, face au joueur
		if not early and share.rng.randf() < value("curtain"):
			_launch(LaserBeam.Kind.CURTAIN, side)
		else:
			var k := LaserBeam.Kind.LOW if share.rng.randf() < 0.5 else LaserBeam.Kind.HIGH
			_launch(k, side)
			if not early and share.rng.randf() < value("double"):  # l'autre hauteur, depuis l'autre bout
				_launch(LaserBeam.Kind.HIGH if k == LaserBeam.Kind.LOW else LaserBeam.Kind.LOW, -side)
	var p := w.level.to_local(w.player.global_position)
	var cap := w.player.motion.cap
	for b in beams.duplicate():
		if not b.step(delta):
			beams.erase(b)
			b.queue_free()
		elif _safe <= 0.0 and b.hits(p, p.y, p.y + cap.height, cap.radius):
			_hit(b)
	if lives <= 0 and fail():
		return
	if left <= 0.0:
		if lives >= int(value("lives")):  # exploit « Intouchable »
			GameState.journal.record("lasers_clean")
		end(true)
		return
	_board(p.z)


## Classement (TrialScore) : réussie, les vies gardées ; ratée, le temps tenu.
func result() -> Vector2:
	return Vector2(lives, 0.0) if won else Vector2(play_time, 0.0)


func _launch(k: LaserBeam.Kind, side: float) -> void:
	var b := LaserBeam.new()
	add_child(b)
	b.setup(w, k, _half, side, value("speed"), share.rng)
	beams.append(b)
	_launched += 1
	if side > 0.0 and _behind < 0.0:
		_behind = BEHIND


## Touché : une vie de moins, écran rouge, et le faisceau pâlit en passant à travers le joueur (rien ne le pousse).
func _hit(b: LaserBeam) -> void:
	lives = maxi(lives - 1, 0)
	_safe = INVULNERABLE
	_flash = 0.6
	b.spend()
	w.player.shake(0.3)
	w.sfx.at("synth_laser_zap", w.player.global_position + Vector3.UP, -2.0)
	if b.kind == LaserBeam.Kind.HIGH:
		_help.show()


## Le grand écran : ce qui arrive sur le joueur (le faisceau le plus proche devant lui), ses vies, le temps.
func _board(pz: float) -> void:
	var sub := tr("TRIAL_LASERS_LIVES") % lives + "  ·  " + clock(left)
	_behind = maxf(_behind - get_process_delta_time(), 0.0) if _behind > 0.0 else _behind
	if _behind > 0.0:
		screen(tr("TRIAL_LASERS_BEHIND"), SCREEN_RED, WHITE, fmod(_behind, 0.5) < 0.25, sub)
		return
	if _flash > 0.0:
		screen(tr("TRIAL_LASERS_HIT"), SCREEN_RED, WHITE, false, sub)
		return
	var next: LaserBeam = null
	for b in beams:
		var d := b.ahead(pz)
		if d > -0.5 and (next == null or d < next.ahead(pz)):
			next = b
	var word := "TRIAL_LASERS_READY"
	if next:
		word = ["TRIAL_LASERS_JUMP", "TRIAL_LASERS_DUCK", "TRIAL_LASERS_GAP"][next.kind]
	screen(tr(word), SCREEN_ORANGE if next else SCREEN_BLUE, WHITE, false, sub)


func stop() -> void:
	if _help:
		_help.clear()
	for b in beams:
		b.queue_free()
	beams.clear()
