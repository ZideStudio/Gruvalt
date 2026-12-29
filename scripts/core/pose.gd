class_name Pose
extends RefCounted
## Pose d'un joueur telle qu'elle passe sur le réseau (Wire.POSE) : position dans le repère de sa salle, regard,
## posture (dont assis et couché : Pose.SIT…), outil en main et geste en cours. Lue par la silhouette des voisins et par la vue d'un joueur, à travers un
## PoseBuffer (interpolée, un peu en retard).

const STAND := 0
const SIT := 1  ## assis aux toilettes
const BED := 2  ## couché dans le lit
const FLOOR := 3  ## endormi sur place (vigilance à fond), allongé au sol

var seq := 0  ## horodatage de l'émetteur (ms, sur 16 bits, NetClock) : place la pose dans le temps, ordonne les paquets
var pos := Vector3.ZERO  ## m, dans le repère de sa salle (MineFloor.level)
var yaw := 0.0  ## rad
var pitch := 0.0  ## rad, tangage de la caméra
var crouch := 0.0  ## 0 debout, 1 accroupi au plus bas
var on_floor := true
var sliding := false
var in_cabin := false
var inspecting := false  ## inspection de l'outil en main en cours (ToolInspect)
var acting := false  ## action maintenue : aspirateur qui aspire, seau qui ramasse ou se vide, panini qu'on mange
var tool := 0  ## Player.Tool
var gesture := 0.0  ## 0 à 1 : avancée du coup de pioche (Pickaxe.gesture_of), seau renversé, panini mangé
var posture := STAND  ## STAND, SIT, BED, FLOOR
var riding := false  ## debout sur un Roombot qui le porte (RoombotRide)
var emote := 0  ## Emotes.WAVE… ; 0 : aucune
var strikes := 0  ## coups de pioche portés à un bloc, compteur sur 2 bits (Blocks.strikes) : on les entend
var trial := 0  ## repère de son épreuve commune (TrialSync.tag), 0 : aucune ; seuls ceux de la même s'y voient
var glasses := false  ## lunettes RA portées (ArOverlay) : visière sur l'hologramme
var rules := false  ## il a besoin des règles de l'épreuve commune qui commence (Trials.needs_rules) : tous les voient
var poke := 0  ## appuis d'une épreuve (TrialPeers.poke : tri) : compteur sur 4 bits, bit 4 le dernier bouton
var bonus := false  ## bonus de salle en cours (Bonuses) : son hologramme s'enflamme (Holograms)
var settled := false  ## replacé au repère commun à la fin de l'épreuve (TrialPeers.settled : tri en rond)
var out := false  ## a perdu l'épreuve commune en cours (Trials.out) : son hologramme éclate, et revient au classement


func copy_from(o: Pose) -> void:
	seq = o.seq
	pos = o.pos
	yaw = o.yaw
	pitch = o.pitch
	crouch = o.crouch
	on_floor = o.on_floor
	sliding = o.sliding
	in_cabin = o.in_cabin
	inspecting = o.inspecting
	acting = o.acting
	tool = o.tool
	gesture = o.gesture
	posture = o.posture
	riding = o.riding
	emote = o.emote
	strikes = o.strikes
	trial = o.trial
	glasses = o.glasses
	rules = o.rules
	poke = o.poke
	bonus = o.bonus
	settled = o.settled
	out = o.out
