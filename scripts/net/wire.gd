class_name Wire
extends RefCounted
## Protocole des messages directs entre joueurs (multijoueur) : liste blanche de types, tailles fixes ou calculées,
## valeurs bornées. Un message mal formé est refusé en entier (faux, -1 ou vide), jamais lu à moitié, et sa taille est
## toujours vérifiée avant toute lecture (un decode_* hors bornes écrirait une erreur). Rien n'est décodé de façon
## générique (ni bytes_to_var, ni str_to_var, ni JSON) : un pair ne choisit ni le type ni la taille de ce qu'on alloue.

const PING := 1  ## jeton u32 (diagnostic : console `net ping`)
const PONG := 2  ## le même jeton, renvoyé
const POSE := 3  ## Pose : silhouette d'un voisin, caméra d'un joueur regardé
const STATUS := 4  ## grand écran d'un voisin : argent, sac, stockage
const GRID := 5  ## grille entière : étage, phase, côté, pile de chaque case
const GRID_CELL := 6  ## une case changée
const FRAGS := 7  ## pépites d'un joueur regardé
const WATCH := 8  ## « je te regarde »
const UNWATCH := 9
const LIFT := 11  ## ascenseur d'un joueur regardé : portes, hauteur de la cabine, étage affiché, saisie au pavé
const VIEW := 10  ## état d'un joueur regardé : salle, ascenseur (cible : étage visé), boss, épreuve, brouillé
const TRIAL := 12  ## épreuve commune du groupe (TrialSync) : ordre de tirage, une permutation des rangs d'Trials.KINDS
const LOOK := 13  ## skins d'un joueur regardé (WireView.look) : salle, ascenseur, outils, animations, palier de pioche
const MARKET := 14  ## moment du changement des cours du marché, de l'hôte (WireMarket.clock) ; 15 : libre
const RANK := 16  ## résultat d'une épreuve commune, à tout le groupe (WireRank, TrialRanking)
const CLIMB := 17  ## avancée d'un membre : nouvel étage, le 0, la chute (WireClimb), à tout le groupe
const LAST := CLIMB
const ENTRY_MAX := 4  ## saisie au pavé de la cabine : « - » et chiffres seulement

const MAX_SIZE := 2048  ## plus gros message accepté (octets) : une grille 13 × 13 pleine sur 5 (GRID) en fait 1 863
const MAX_GRID := 13  ## côté de grille le plus grand accepté
const MAX_STACK := 5  ## blocs empilés sur une case (Blocks.MAX_H)
const MAX_FRAGS := 100  ## pépites par message
const MAX_KINDS := 32  ## épreuves dans un ordre de tirage (TRIAL) ; le destinataire exige le compte d'Trials.KINDS
const GONE := 255  ## matériau d'une pépite retirée (FRAGS)
const FLOORS := Vector2i(-99, 0)  ## étages acceptés (0 : la surface)
const PHASES := Vector2i(1, 9)
enum View { ROOM, ELEVATOR, BOSS, TRIAL, SCRAMBLED }

const _POSE_SIZE := 19
const FRAG_SIZE := 9  ## octets d'une pépite (FRAGS)

static var _materials := PackedStringArray()
static var _frag_cap := 0


## Type d'un message reçu, 0 s'il est vide, trop gros ou inconnu.
static func kind(data: PackedByteArray) -> int:
	if data.is_empty() or data.size() > MAX_SIZE:
		return 0
	var t := data[0]
	return t if t >= PING and t <= LAST else 0


## Vrai si data est un message complet et bien formé de son type.
static func valid(data: PackedByteArray) -> bool:
	match kind(data):
		PING, PONG:
			return read_token(data) >= 0
		POSE:
			return read_pose(data, Pose.new())
		STATUS:
			return not read_status(data).is_empty()
		GRID:
			return not read_grid(data).is_empty()
		GRID_CELL:
			return not read_cell(data).is_empty()
		FRAGS:
			return not WireView.read_frags(data).is_empty()
		WATCH, UNWATCH:
			return data.size() == 1
		VIEW:
			return not WireView.read_view(data).is_empty()
		LIFT:
			return not WireView.read_lift(data).is_empty()
		TRIAL:
			return not read_trial(data).is_empty()
		LOOK:
			return not WireView.read_look(data).is_empty()
		MARKET:
			return not WireMarket.read_clock(data).is_empty()
		RANK:
			return not WireRank.read_rank(data).is_empty()
		CLIMB:
			return not WireClimb.read_climb(data).is_empty()
	return false


## Matériaux dans un ordre fixe (triés) : leur indice passe sur le réseau. Même version du jeu chez tous (groupe).
static func materials() -> PackedStringArray:
	if _materials.is_empty():
		_load()
	return _materials


## Plafond des pépites (fragment_cap) : un identifiant de pépite reçu reste en dessous.
static func frag_cap() -> int:
	if _materials.is_empty():
		_load()
	return _frag_cap


## Lus dans notre propre balance.json, sans l'autoload Economy : le fuzz (tools/net_fuzz.gd, --script) n'en a pas.
static func _load() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/balance.json"))
	var keys := PackedStringArray(d.materials.keys())
	keys.sort()
	_materials = keys
	_frag_cap = int(d.fragment_cap.max())  # le plus haut des niveaux de graphismes : chacun a le sien


static func bare(t: int) -> PackedByteArray:
	return PackedByteArray([t])


static func token(t: int, value: int) -> PackedByteArray:
	var b := PackedByteArray([t, 0, 0, 0, 0])
	b.encode_u32(1, value & 0xFFFFFFFF)
	return b


## Jeton d'un PING ou d'un PONG, -1 si le message est mal formé.
static func read_token(data: PackedByteArray) -> int:
	if data.size() != 5 or (data[0] != PING and data[0] != PONG):
		return -1
	return data.decode_u32(1)


static func pose(p: Pose) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(_POSE_SIZE)
	b.encode_u8(0, POSE)
	b.encode_u16(1, p.seq & 0xFFFF)
	for k in 3:
		b.encode_s16(3 + k * 2, clampi(roundi(p.pos[k] * 100.0), -32767, 32767))
	b.encode_u16(9, int(fposmod(p.yaw, TAU) / TAU * 65536.0) & 0xFFFF)
	b.encode_s8(11, clampi(roundi(p.pitch / (PI / 2) * 127.0), -127, 127))
	b.encode_u8(12, clampi(roundi(p.crouch * 127.0), 0, 127) | int(p.bonus) << 7)
	b.encode_u8(13, int(p.on_floor) | int(p.sliding) << 1 | int(p.in_cabin) << 2 | int(p.inspecting) << 3 | int(p.acting) << 4 \
		| (clampi(p.posture, 0, 3) << 5) | int(p.riding) << 7)
	b.encode_u8(14, (clampi(p.tool, 0, 4) if p.tool <= 4 else 0) | clampi(p.emote, 0, 4) << 3 | (p.strikes & 3) << 6)  # outil 4 : le panini ; au-delà (tournevis), rien en main
	b.encode_u8(15, clampi(roundi(p.gesture * 255.0), 0, 255))
	b.encode_u8(16, clampi(p.trial, 0, 255))
	b.encode_u8(17, int(p.glasses) | int(p.rules) << 1 | (p.poke & 31) << 2 | int(p.settled) << 7)
	b.encode_u8(18, int(p.out))
	return b


## Lit une POSE dans into ; faux, into intact, si le message est mal formé.
static func read_pose(data: PackedByteArray, into: Pose) -> bool:
	if data.size() != _POSE_SIZE or data[0] != POSE or data[14] & 7 > 4 or (data[14] >> 3) & 7 > 4 \
			or data[18] > 1:
		return false
	into.seq = data.decode_u16(1)
	into.pos = Vector3(data.decode_s16(3), data.decode_s16(5), data.decode_s16(7)) / 100.0
	into.yaw = data.decode_u16(9) / 65536.0 * TAU
	into.pitch = clampf(data.decode_s8(11), -127.0, 127.0) / 127.0 * (PI / 2)
	into.crouch = (data[12] & 127) / 127.0
	into.bonus = data[12] & 128 != 0
	into.on_floor = data[13] & 1 != 0
	into.sliding = data[13] & 2 != 0
	into.in_cabin = data[13] & 4 != 0
	into.inspecting = data[13] & 8 != 0
	into.acting = data[13] & 16 != 0
	into.posture = (data[13] >> 5) & 3
	into.riding = data[13] & 128 != 0
	into.tool = data[14] & 7
	into.emote = (data[14] >> 3) & 7
	into.strikes = data[14] >> 6
	into.gesture = data[15] / 255.0
	into.trial = data[16]
	into.glasses = data[17] & 1 != 0
	into.rules = data[17] & 2 != 0
	into.poke = (data[17] >> 2) & 31
	into.settled = data[17] & 128 != 0
	into.out = data[18] == 1
	return true


## Grand écran d'un voisin : argent, puis le sac et le stockage (matériau -> nombre), dans l'ordre de materials() ;
## enfin le remplissage du sac (0 à 1, au 255e : réservoir de l'aspirateur dans la vue d'un joueur regardé).
static func status(money: float, bag: Dictionary, storage: Dictionary, fill := 0.0) -> PackedByteArray:
	var mats := materials()
	var b := PackedByteArray()
	b.resize(11 + mats.size() * 8)
	b.encode_u8(0, STATUS)
	b.encode_double(1, clampf(money, 0.0, 1e15) if is_finite(money) else 0.0)
	b.encode_u8(9, mats.size())
	for i in mats.size():
		b.encode_u32(10 + i * 4, clampi(int(bag.get(mats[i], 0)), 0, 0x7FFFFFFF))
		b.encode_u32(10 + (mats.size() + i) * 4, clampi(int(storage.get(mats[i], 0)), 0, 0x7FFFFFFF))
	b.encode_u8(10 + mats.size() * 8, clampi(roundi(fill * 255.0), 0, 255) if is_finite(fill) else 0)
	return b


## {"money", "bag", "storage", "fill"}, vide si le message est mal formé.
static func read_status(data: PackedByteArray) -> Dictionary:
	var mats := materials()
	if data.size() != 11 + mats.size() * 8 or data[0] != STATUS or data[9] != mats.size():
		return {}
	var money := data.decode_double(1)
	if not is_finite(money) or money < 0.0 or money > 1e15:
		return {}
	var bag := {}
	var storage := {}
	for i in mats.size():
		var a := data.decode_u32(10 + i * 4)
		var s := data.decode_u32(10 + (mats.size() + i) * 4)
		if a > 0x7FFFFFFF or s > 0x7FFFFFFF:
			return {}
		if a > 0:
			bag[mats[i]] = a
		if s > 0:
			storage[mats[i]] = s
	return {"money": money, "bag": bag, "storage": storage, "fill": data[10 + mats.size() * 8] / 255.0}


## Grille d'un étage : stacks, n × n piles de bas en haut, chaque bloc [indice de matériau, usure 0-255].
static func grid(floor_num: int, phase: int, n: int, stacks: Array) -> PackedByteArray:
	var b := PackedByteArray([GRID, 0, clampi(phase, PHASES.x, PHASES.y), clampi(n, 1, MAX_GRID)])
	b.encode_s8(1, clampi(floor_num, FLOORS.x, FLOORS.y))
	for i in b[3] * b[3]:
		b.append_array(_stack(stacks[i] if i < stacks.size() else []))  # toujours n × n piles
	return b


## {"floor", "phase", "n", "cells"}, vide si le message est mal formé.
static func read_grid(data: PackedByteArray) -> Dictionary:
	if data.size() < 4 or data[0] != GRID:
		return {}
	var f := data.decode_s8(1)
	var n := data[3]
	if f < FLOORS.x or f > FLOORS.y or data[2] < PHASES.x or data[2] > PHASES.y or n < 1 or n > MAX_GRID:
		return {}
	var cells := []
	var at := 4
	for i in n * n:
		at = _read_stack(data, at, cells)
		if at < 0:
			return {}
	if at != data.size():
		return {}
	return {"floor": f, "phase": data[2], "n": n, "cells": cells}


static func cell(index: int, stack: Array) -> PackedByteArray:
	var b := PackedByteArray([GRID_CELL, clampi(index, 0, MAX_GRID * MAX_GRID - 1)])
	b.append_array(_stack(stack))
	return b


## {"index", "stack"}, vide si mal formé. L'appelant vérifie l'indice contre la grille qu'il connaît.
static func read_cell(data: PackedByteArray) -> Dictionary:
	if data.size() < 3 or data[0] != GRID_CELL or data[1] >= MAX_GRID * MAX_GRID:
		return {}
	var out := []
	if _read_stack(data, 2, out) != data.size():
		return {}
	return {"index": data[1], "stack": out[0]}


## Ordre de tirage d'une épreuve commune : rangs dans Trials.KINDS, chacun une fois ; level (1 à 3, console) : la
## première, à ce niveau, imposée à tous ; frenzy : en frénésie (TrialFrenzy).
static func trial(order: PackedByteArray, level := 0, frenzy := false) -> PackedByteArray:
	var b := PackedByteArray([TRIAL, mini(order.size(), MAX_KINDS)])
	b.append_array(order.slice(0, b[1]))
	if level > 0:
		b.append(clampi(level, 1, 3) | int(frenzy) << 2)
	return b


## L'ordre d'un TRIAL (une permutation de 0 à n − 1), vide si le message est mal formé.
static func read_trial(data: PackedByteArray) -> PackedByteArray:
	if data.size() < 3 or data[0] != TRIAL or data[1] > MAX_KINDS or not data.size() - 2 - data[1] in [0, 1] \
			or (data.size() == 3 + data[1] and not data[-1] in [1, 2, 3, 5, 6, 7]):
		return PackedByteArray()
	var order := data.slice(2, 2 + data[1])
	var seen := {}
	for k in order:
		if k >= order.size() or seen.has(k):
			return PackedByteArray()
		seen[k] = true
	return order


## Niveau imposé d'un TRIAL (console), 0 : aucun.
static func trial_level(data: PackedByteArray) -> int:
	return data[2 + data[1]] & 3 if data.size() > 2 and data.size() == 3 + data[1] else 0


## Un TRIAL imposé ouvre une frénésie.
static func trial_frenzy(data: PackedByteArray) -> bool:
	return data.size() > 2 and data.size() == 3 + data[1] and data[2 + data[1]] & 4 != 0


## Vrai si la séquence s est plus récente que last (compteur sur 16 bits qui reboucle).
static func newer(s: int, last: int) -> bool:
	var d := (s - last) & 0xFFFF
	return d > 0 and d < 0x8000


static func _stack(stack: Array) -> PackedByteArray:
	var h := mini(stack.size(), MAX_STACK)
	var b := PackedByteArray([h])
	for k in h:
		b.append(clampi(stack[k][0], 0, GONE - 1))
		b.append(clampi(stack[k][1], 0, 255))
	return b


## Lit la pile qui commence à at et l'ajoute à out ; renvoie la position suivante, -1 si elle est mal formée.
static func _read_stack(data: PackedByteArray, at: int, out: Array) -> int:
	if at >= data.size():
		return -1
	var h := data[at]
	if h > MAX_STACK or at + 1 + h * 2 > data.size():
		return -1
	var mats := materials().size()
	var stack := []
	for k in h:
		var m := data[at + 1 + k * 2]
		if m >= mats:
			return -1
		stack.append([m, data[at + 2 + k * 2]])
	out.append(stack)
	return at + 1 + h * 2
