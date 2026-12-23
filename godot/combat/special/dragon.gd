class_name Dragon
extends RefCounted
## Endkampf gegen den Drachen Arkandor im Tempel des Namenlosen (Sonderkampf 0x493, FN3-8; KAMPF.md 16.5). Anders als
## der Feuerdämon ist das ein gewöhnlicher Kampf auf dem Brett; eigen sind die Eingangssequenz, der Zug des
## Drachen (Wahl der Handlung), seine Darstellung aus DR_PARTS.ACE und die Gnade bei wenig LE.
##
## Darstellung: Der Drache besteht aus vier Figuren auf Feld (0, 0) mit fester Bildlage (linke obere Ecke
## der ACE-Gruppe): Leib (Gruppe 1), Hals (Gruppe = Halsstellung 0–77, 13 Spalten), Kopf (Gruppe 9–13 je Spalte, Lage je
## Stellung) und ein Teil für Sonderfolgen (mit eigener Lage). Sie liegen hinter allen
## Figuren (Sortierung nach x). Bildereignisse der ACE steuern Text, Sprache und den Wechsel der Lage.

## Arkandor hat mindestens so viele LE
const MIN_LIFE := 500
const ANIMATIONS := "res://assets/nlt/fight/special/dragon/animations.json"
const ASSETS := "res://assets/nlt/fight/"
const TEXTS := "DRAGON"
## Länge eines Takts der ACE-Wiedergabe. Vermutung (wie `CutscenePlayer.ACE_TICK`): BIOS-Zeitgeber 18,2 Hz; damit
## passen die Textwechsel der Eingangssequenz zur Länge der Sprachproben.
const TICK := 1.0 / 18.2

const BODY_POS := Vector2i(133, 0)
const NECK_POS := Vector2i(150, 1)
## Lage des Kopfes je Halsstellung; (−1, −1) = Stellung gibt es nicht
const HEAD_POS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(150, -24), Vector2i(153, -24), Vector2i(156, -24), Vector2i(159, -24), Vector2i(162, -24), Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(-1, -1),
	Vector2i(-1, -1), Vector2i(-1, -1), Vector2i(144, -19), Vector2i(147, -19), Vector2i(150, -19), Vector2i(153, -19), Vector2i(156, -19), Vector2i(159, -19), Vector2i(162, -19), Vector2i(165, -19), Vector2i(168, -19), Vector2i(-1, -1), Vector2i(-1, -1),
	Vector2i(138, -14), Vector2i(141, -14), Vector2i(144, -14), Vector2i(147, -14), Vector2i(150, -14), Vector2i(153, -14), Vector2i(156, -14), Vector2i(159, -14), Vector2i(162, -14), Vector2i(165, -14), Vector2i(168, -14), Vector2i(171, -14), Vector2i(175, -14),
	Vector2i(132, -9), Vector2i(136, -9), Vector2i(140, -9), Vector2i(144, -9), Vector2i(148, -9), Vector2i(152, -9), Vector2i(156, -9), Vector2i(160, -9), Vector2i(164, -9), Vector2i(168, -9), Vector2i(172, -9), Vector2i(176, -9), Vector2i(180, -9),
	Vector2i(126, -4), Vector2i(131, -4), Vector2i(136, -4), Vector2i(141, -4), Vector2i(146, -4), Vector2i(151, -4), Vector2i(156, -4), Vector2i(161, -4), Vector2i(166, -4), Vector2i(171, -4), Vector2i(176, -4), Vector2i(181, -4), Vector2i(186, -4),
	Vector2i(120, 1), Vector2i(126, 1), Vector2i(132, 1), Vector2i(138, 1), Vector2i(144, 1), Vector2i(150, 1), Vector2i(156, 1), Vector2i(162, 1), Vector2i(168, 1), Vector2i(174, 1), Vector2i(180, 1), Vector2i(186, 1), Vector2i(192, 1),
]
## Halsstellungen, die es nicht gibt
const NO_POSE: Array[int] = [0, 1, 2, 3, 9, 10, 11, 12, 13, 14, 24, 25]
const POSE_COLUMNS := 13
## Startwert der Halsstellung und die Stellung nach dem Auftritt
const START_POSE := 4
const INTRO_POSE := 0x3B
## Stellung für Fressen und Zaubern
const FRONT_POSE := 0x2D

## Zonen der Wahl: Felder (x, y), Grundchance in % und Angriffsart. Je Feld mit
## einem Helden ein W100; trifft er unter die Chance, ist der Held das Ziel. Reihenfolge wie im Original.
const ZONE_SWEEP: Array[Vector2i] = [Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9), Vector2i(3, 8), Vector2i(4, 8),
	Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8), Vector2i(7, 9), Vector2i(8, 8), Vector2i(9, 8), Vector2i(9, 9),
	Vector2i(9, 10), Vector2i(9, 11), Vector2i(9, 12), Vector2i(8, 12), Vector2i(9, 13), Vector2i(9, 14), Vector2i(9, 15),
	Vector2i(8, 16), Vector2i(9, 16)]
const ZONE_EAT_LEFT: Array[Vector2i] = [Vector2i(2, 10), Vector2i(2, 9)]
const ZONE_EAT_RIGHT: Array[Vector2i] = [Vector2i(6, 17), Vector2i(7, 17)]
const ZONE_TAIL: Array[Vector2i] = [Vector2i(6, 17), Vector2i(7, 17)]
## Feueratem
const ZONE_FIRE: Array[Vector2i] = [Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4),
	Vector2i(7, 5), Vector2i(7, 6), Vector2i(7, 7), Vector2i(8, 0), Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3),
	Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6), Vector2i(8, 7), Vector2i(9, 0), Vector2i(9, 1), Vector2i(9, 2),
	Vector2i(9, 3), Vector2i(9, 4), Vector2i(9, 5), Vector2i(9, 6), Vector2i(9, 7), Vector2i(11, 11), Vector2i(10, 12),
	Vector2i(10, 5), Vector2i(11, 4), Vector2i(12, 3), Vector2i(13, 2), Vector2i(14, 1), Vector2i(15, 0), Vector2i(10, 6),
	Vector2i(11, 5), Vector2i(12, 4), Vector2i(13, 3), Vector2i(14, 2), Vector2i(15, 1), Vector2i(16, 0), Vector2i(10, 7),
	Vector2i(11, 6), Vector2i(12, 5), Vector2i(13, 4), Vector2i(14, 3), Vector2i(15, 2), Vector2i(16, 1), Vector2i(10, 8),
	Vector2i(11, 7), Vector2i(12, 6), Vector2i(13, 5), Vector2i(14, 4), Vector2i(15, 3), Vector2i(16, 2), Vector2i(10, 9),
	Vector2i(11, 8), Vector2i(12, 7), Vector2i(13, 6), Vector2i(14, 5), Vector2i(15, 4), Vector2i(16, 3), Vector2i(11, 9),
	Vector2i(12, 8), Vector2i(13, 7), Vector2i(14, 6), Vector2i(15, 5), Vector2i(16, 4), Vector2i(17, 3), Vector2i(10, 10),
	Vector2i(11, 10), Vector2i(12, 10), Vector2i(13, 10), Vector2i(14, 10), Vector2i(15, 10), Vector2i(16, 10),
	Vector2i(17, 10), Vector2i(18, 10), Vector2i(19, 10), Vector2i(20, 10)]
const CHANCE_SWEEP := 30
const CHANCE_EAT := 10
const CHANCE_TAIL := 30
const CHANCE_FIRE := 40
const CHANCE_SPELL := 20
## Art des Angriffs
enum Strike { TAIL = 0, EAT_LEFT = 1, EAT_RIGHT = 2, SWEEP = 3 }
## Handlung
enum Action { NONE, STRIKE, SPELL, FIRE, SPARED }

## Kopfstoß (Art 3): Zielfeld → [Halsstellung, getroffene Felder]. Bei (8,8)/(9,8) steht im Original
## (9, 0) statt (9, 8) in der Liste; A113 modern trifft (9, 8) (`_sweep_plan`).
const SWEEP_TARGETS := {
	Vector2i(1, 9): [0x41, [Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9)]],
	Vector2i(2, 9): [0x41, [Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9)]],
	Vector2i(3, 9): [0x41, [Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9)]],
	Vector2i(3, 8): [0x42, [Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8)]],
	Vector2i(4, 8): [0x42, [Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8)]],
	Vector2i(5, 8): [0x42, [Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8)]],
	Vector2i(6, 8): [0x45, [Vector2i(6, 8), Vector2i(7, 8), Vector2i(7, 9)]],
	Vector2i(7, 8): [0x45, [Vector2i(6, 8), Vector2i(7, 8), Vector2i(7, 9)]],
	Vector2i(7, 9): [0x45, [Vector2i(6, 8), Vector2i(7, 8), Vector2i(7, 9)]],
	Vector2i(8, 8): [0x46, [Vector2i(8, 8), Vector2i(9, 0)]],
	Vector2i(9, 8): [0x46, [Vector2i(8, 8), Vector2i(9, 0)]],
	Vector2i(9, 9): [0x48, [Vector2i(9, 9), Vector2i(9, 10)]],
	Vector2i(9, 10): [0x48, [Vector2i(9, 9), Vector2i(9, 10)]],
	Vector2i(9, 11): [0x4A, [Vector2i(9, 11), Vector2i(9, 12), Vector2i(8, 12), Vector2i(9, 13)]],
	Vector2i(9, 12): [0x4A, [Vector2i(9, 11), Vector2i(9, 12), Vector2i(8, 12), Vector2i(9, 13)]],
	Vector2i(8, 12): [0x4A, [Vector2i(9, 11), Vector2i(9, 12), Vector2i(8, 12), Vector2i(9, 13)]],
	Vector2i(9, 13): [0x4A, [Vector2i(9, 11), Vector2i(9, 12), Vector2i(8, 12), Vector2i(9, 13)]],
	Vector2i(9, 14): [0x4C, [Vector2i(9, 14), Vector2i(9, 15)]],
	Vector2i(9, 15): [0x4C, [Vector2i(9, 14), Vector2i(9, 15)]],
	Vector2i(8, 16): [0x4D, [Vector2i(8, 16), Vector2i(9, 16)]],
	Vector2i(9, 16): [0x4D, [Vector2i(8, 16), Vector2i(9, 16)]],
}
## Kopfgruppe des Stoßes und ihr Versatz zur Kopflage, je Spalte der Halsstellung (<3, <5, <8, <10, sonst)
const SWEEP_HEADS := [[0x72, Vector2i(-15, 13)], [0x73, Vector2i(-3, 13)], [0x74, Vector2i(10, 15)],
	[0x75, Vector2i(9, 16)], [0x76, Vector2i(5, 8)]]
## Feueratem: Kopf je Spalte und Versatz (Lage = Kopflage − Versatz + (31, 40)); Strahlen 99 (gerade), 100 (schräg),
## 101 (Reihe y = 10)
const FIRE_HEADS := [[0x5E, Vector2i(35, 26)], [0x5F, Vector2i(22, 26)], [0x60, Vector2i(22, 26)],
	[0x61, Vector2i(23, 26)], [0x62, Vector2i(27, 26)]]
## Zaubern: Kopf je Spalte und Versatz (Lage = Kopflage + (31 − Versatz, 14))
const SPELL_HEADS := [[0x50, 0x1C], [0x51, 0x13], [0x52, 0x16], [0x53, 0x17], [0x54, 0x1B]]
## Monstersprüche, aus denen der Drache würfelt: Blitz, Böser Blick, Fulminictus, Ignifaxius, Plumbumbarum,
## Eisenrost
const SPELL_TABLE: Array[int] = [7, 3, 9, 10, 11, 9, 8, 9, 9, 10, 10, 7, 7]
const SPELL_CHANCE := 50
## Asthenilring und Feuerbann halbieren den Feueratem
const ASTHENIL_RING := 286
## Zauber-Wirbel: DR_MAGIC wächst in sieben Stufen (Größe und Lage je Stufe), zuletzt ganz bei
## (41, 8)
const MAGIC_SIZES: Array[Vector2i] = [Vector2i(20, 12), Vector2i(34, 21), Vector2i(62, 37), Vector2i(91, 55),
	Vector2i(119, 70), Vector2i(156, 93), Vector2i(216, 132)]
const MAGIC_POS: Array[Vector2i] = [Vector2i(176, 44), Vector2i(169, 43), Vector2i(154, 38), Vector2i(139, 36),
	Vector2i(126, 34), Vector2i(107, 29), Vector2i(78, 22)]
const MAGIC_FULL_POS := Vector2i(41, 8)
## Getroffen von einem Zauber: zwei feste Halsfolgen, dazu Gruppe 2 bzw. 3
const HURT_NECK_A: Array[int] = [45, 45, 45, 46, 60, 60, 72, 72, 56, 54, 52, 53, 39, 41, 43, 44, 45, 46, 45, 45, 45, 45,
	45, 45, 45, 45]
const HURT_NECK_B: Array[int] = [19, 19, 7, 8, 20, 31, 44, 44, 45, 45, 58, 73, 75, 61, 49, 36, 22, 20, 20, 20, 20, 20, 20,
	20]

## Eingangssequenz: der Priester; Zeilen nach Wiederholungen der Gruppe 111:
## [ab Wiederholung, DRAGON.LTX-Zeile oder −1 = Text weg, Sprachprobe]
const PRIEST_LINES := [[0, 3, 25], [7, -1, 0], [9, 4, 26], [11, -1, 0], [12, 5, 27], [16, -1, 0], [17, 6, 28]]
const PRIEST_POS := Vector2i(165, 95)
const PRIEST_RISE_POS := Vector2i(165, 37)
## Auftritt des Drachen: Gruppen nacheinander, die erste bei (116, 0), die übrigen bei (175, 5); die
## Bildereignisse 1–15 bringen Zeilen und Geräusche: Ereignis → [Zeile oder −1, Sprachprobe]
const ENTRANCE_GROUPS: Array[int] = [78, 102, 104, 106, 107, 103, 105]
## Sprachproben vor dem Auftritt: Knurren, Schritt, Schritt
const ENTRANCE_SOUNDS: Array[int] = [5, 11, 11]
const ENTRANCE_EVENTS := {1: [-2, 10], 2: [-2, 10], 3: [-2, 6], 4: [-2, 7], 5: [-2, 7], 6: [-2, 7], 7: [-2, 6],
	8: [0, 2], 9: [-1, 0], 10: [1, 3], 11: [-1, 0], 12: [-2, 8], 13: [2, 4], 14: [-1, 0], 15: [-2, 9]}
## Gnade: Gruppe 113, fünfmal, bei (160, −5); Zeilen nach Wiederholung; danach fliegt
## der Drache davon (Gruppe 79 bei (116, 0))
const MERCY_LINES := [[0, 7, 29], [1, -1, 0], [2, 8, 30], [3, -1, 0], [4, 9, 240]]
const MERCY_POS := Vector2i(160, -5)
const LEAVE_POS := Vector2i(116, 0)

var screen: FightScreen
var enemy: DragonEnemy
## Halsstellung
var pose := START_POSE
## Faktor für die Abspielgeschwindigkeit (Prüfläufe schneller)
var time_scale := 1.0
## Untertitel; leer = weg. Prüfläufe ersetzen es
var subtitle: Callable = _subtitle
## Bisher gezeigte Zeilen (für Prüfungen)
var lines_shown: Array[int] = []

var _groups := {}
var _layer := Node2D.new()
var _body := Sprite2D.new()
var _neck := Sprite2D.new()
var _head := Sprite2D.new()
var _extra := Sprite2D.new()
var _voice: AudioStreamPlayer


func _init(fight_screen: FightScreen, dragon: DragonEnemy) -> void:
	screen = fight_screen
	enemy = dragon
	enemy.controller = self
	if FileAccess.file_exists(ANIMATIONS):
		_groups = JSON.parse_string(FileAccess.get_file_as_string(ANIMATIONS)).get("groups", {})
	_layer.name = "Dragon"
	for sprite: Sprite2D in [_body, _neck, _head, _extra]:
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_layer.add_child(sprite)
	# Hinter allen Figuren, über dem Hintergrund (die Teile stehen auf Feld (0, 0))
	screen.battlefield.add_child(_layer)
	screen.battlefield.move_child(_layer, 1)
	_extra.hide()


## Rundenbeginn der ersten Runde: Der erste NPC ist versteinert; nur solange der
## Endkampf noch nie verloren wurde (`dragon_lost`), kommen Priester und Auftritt des Drachen
func start(play_intro := true) -> void:
	for slot in _hero_slots():
		if slot.hero != null and slot.hero.npc_id > 0:
			slot.add_status(&"petrified")
			break
	if play_intro and not GameState.world.dragon_lost:
		_body.hide()
		_neck.hide()
		_head.hide()
		await _priest()
		await _entrance()
	_show_still()


## Gruppen-Ruhebild: Leib, Hals in der aktuellen Stellung, Kopf
func _show_still() -> void:
	_extra.hide()
	_set_frame(_body, 1, 0, BODY_POS)
	_set_frame(_neck, pose, 0, NECK_POS)
	_set_frame(_head, head_group(pose), 0, HEAD_POS[pose])
	_body.show()
	_neck.show()
	_head.show()


## Kopfgruppe zur Spalte einer Halsstellung
static func head_group(neck_pose: int) -> int:
	return 9 + _column_band(neck_pose)


## Band der Spalte (<3, <5, <8, <10, sonst) → 0–4
static func _column_band(neck_pose: int) -> int:
	var column := neck_pose % POSE_COLUMNS
	if column < 3:
		return 0
	if column < 5:
		return 1
	if column < 8:
		return 2
	if column < 10:
		return 3
	return 4


# --- Eingangssequenz ---------------------------------------------------------------------------------------------------

func _priest() -> void:
	await _play(_extra, 110, PRIEST_POS, 0, 1)
	var next := 0
	var group: Dictionary = _groups.get("111", {})
	for repetition in 21:
		for frame in group.get("frames", []).size():
			if next < PRIEST_LINES.size() and repetition >= PRIEST_LINES[next][0]:
				_line(PRIEST_LINES[next][1], PRIEST_LINES[next][2])
				next += 1
			_set_frame(_extra, 111, frame, PRIEST_POS)
			await _wait(3)
	_line(-1, 0)
	await _play(_extra, 112, PRIEST_RISE_POS, 0, 1)
	await _wait_voice()
	_extra.hide()


func _entrance() -> void:
	# Auftritt (CD-Fassung): erst Knurren und zweimal Schritte (SPEECH 5 GROWL0, 11 STEP2), je bis
	# die Probe verklungen ist
	for speech in ENTRANCE_SOUNDS:
		_voice = Audio.play_speech(speech)
		await _wait_voice()
	for i in ENTRANCE_GROUPS.size():
		if i == 1:
			pose = INTRO_POSE
			_show_still()
			_head.hide()
		var at := Vector2i(0x74, 0) if i == 0 else Vector2i(0xAF, 5)
		await _play(_extra, ENTRANCE_GROUPS[i], at, 0, 1, _entrance_event)
	_line(-1, 0)


func _entrance_event(event: int) -> void:
	if ENTRANCE_EVENTS.has(event):
		var entry: Array = ENTRANCE_EVENTS[event]
		if entry[0] == -2:
			Audio.play_speech(entry[1])
		else:
			_line(entry[0], entry[1])


# --- Zug des Drachen ---------------------------------------------------------------------------------------------------

## Eine Phase des Drachen
func take_turn() -> void:
	if GameState.world.dragon_spared:
		enemy.life = 0
		return
	if not enemy.is_capable() or enemy.has_status(&"pacified"):
		return
	var choice := await choose()
	match choice.action:
		Action.STRIKE:
			await _strike(choice.strike, choice.target)
		Action.SPELL:
			await _spells()
		Action.FIRE:
			await _fire(choice.target)
		Action.NONE:
			await move_neck(_random_pose())
	_show_still()


## Wahl der Handlung; bei LE ≤ Flucht-LE (100) verschont der Drache die Gruppe.
## Liefert {"action", "strike", "target"}
func choose() -> Dictionary:
	if enemy.life <= enemy.enemy.flee_at_life:
		await spare()
		return {"action": Action.SPARED}
	for zone: Array in [[ZONE_SWEEP, CHANCE_SWEEP, Strike.SWEEP], [ZONE_EAT_LEFT, CHANCE_EAT, Strike.EAT_LEFT],
			[ZONE_EAT_RIGHT, CHANCE_EAT, Strike.EAT_RIGHT], [ZONE_TAIL, CHANCE_TAIL, Strike.TAIL]]:
		for field: Vector2i in zone[0]:
			var slot := _hero_on(field)
			if slot != null and screen._roll(100) < chance(slot, zone[1]):
				return {"action": Action.STRIKE, "strike": zone[2], "target": slot}
	for field in ZONE_FIRE:
		var slot := _hero_on(field)
		if slot != null and screen._roll(100) < chance(slot, CHANCE_FIRE):
			return {"action": Action.FIRE, "target": slot}
	if screen._roll(100) < CHANCE_SPELL:
		return {"action": Action.SPELL}
	return {"action": Action.NONE}


## Trefferchance gegen einen Helden: Dunkelheit (Licht −5) −2, schon pariert +2, Chamaeleoni −3,
## Duplicatus halbiert bzw. drittelt
func chance(slot: FightHeroSlot, base: int) -> int:
	if PartyLight.level(GameState.active().members) == -5:
		base -= 2
	if slot.parried_round == screen.round_number:
		base += 2
	if slot.has_status(&"chameleon"):
		base -= 3
	if slot.has_status(&"duplicatus2"):
		@warning_ignore("integer_division")
		base /= 3
	elif slot.has_status(&"duplicatus"):
		@warning_ignore("integer_division")
		base /= 2
	return base


func _hero_on(field: Vector2i) -> FightHeroSlot:
	var figure := screen._figure_at(field)
	if figure is FightHeroSlot and figure.is_alive() and figure.visible:
		return figure
	return null


func _hero_slots() -> Array[FightHeroSlot]:
	var out: Array[FightHeroSlot] = []
	for node in screen.battlefield.get_node("%Heroes").get_children():
		out.append(node as FightHeroSlot)
	return out


## Halsstellung und getroffene Felder des Kopfstoßes; A113 modern (Bugfix-Fassung 189) statt (9, 0) das Feld (9, 8)
func _sweep_plan(cell: Vector2i) -> Array:
	var plan: Array = SWEEP_TARGETS.get(cell, [pose, [cell]])
	if not Settings.rules.dragon_head_butt_wrong_field and Vector2i(9, 0) in plan[1]:
		var fields: Array = plan[1].duplicate()
		fields[fields.find(Vector2i(9, 0))] = Vector2i(9, 8)
		return [plan[0], fields]
	return plan


## Angriff mit Schwanz, Kopfstoß oder Maul
func _strike(strike: Strike, target: FightHeroSlot) -> void:
	match strike:
		Strike.TAIL:
			# Schwanzhieb (Gruppe 14 bei (224, 22)): Schaden 1. Angriff − RS
			await _play(_extra, 14, Vector2i(0xE0, 0x16), 0, 1)
			await _hurt(target, enemy.enemy.damage_1)
		Strike.SWEEP:
			var plan := _sweep_plan(target.cell)
			var hit: Array[FightHeroSlot] = []
			for field: Vector2i in plan[1]:
				var slot := _hero_on(field)
				if slot != null and not slot in hit:
					hit.append(slot)
			await move_neck(plan[0])
			_head.hide()
			var head: Array = SWEEP_HEADS[_column_band(pose)]
			await _play(_extra, head[0], HEAD_POS[pose] + head[1], 0, 1)
			for slot in hit:
				await _hurt(slot, enemy.enemy.damage_1)
		Strike.EAT_LEFT, Strike.EAT_RIGHT:
			# Fressen: Schaden = ganze LE; Bildereignis 11 nimmt den Helden vom Brett
			await move_neck(FRONT_POSE)
			_body.hide()
			_neck.hide()
			_head.hide()
			var eaten := func(event: int) -> void:
				if event == 11:
					target.hide()
			await target.take_damage(target.hero.life)
			await _play(_extra, 0x5A if strike == Strike.EAT_LEFT else 0x5B,
					Vector2i(99 if strike == Strike.EAT_LEFT else 0x7D, 1), 0, 1, eaten)
			_body.show()
			await _play(_extra, 0x5C, Vector2i(0xA3, 1), 0, 1)
			target.hide()


## Feueratem: Halsstellung und getroffene Felder nach dem Ziel; Schaden 2. Angriff
## − RS, halbiert mit Asthenilring und noch einmal mit Feuerbann; versteinerte Helden nichts
func _fire(target: FightHeroSlot) -> void:
	var plan := fire_plan(target.cell)
	var hit: Array[FightHeroSlot] = []
	if plan.fields.is_empty():
		hit.append(target)
	for field: Vector2i in plan.fields:
		var slot := _hero_on(field)
		if slot != null and not slot in hit:
			hit.append(slot)
	await move_neck(plan.pose)
	_head.hide()
	var fire_head := int(plan.get("head", -1))
	var offset: Vector2i = plan.get("head_offset", Vector2i.ZERO)
	if fire_head < 0:
		var entry: Array = FIRE_HEADS[_column_band(pose)]
		fire_head = entry[0]
		offset = entry[1]
	await _play(_extra, fire_head, HEAD_POS[pose] - offset + Vector2i(0x1F, 0x28), 0, 1)
	_head.show()
	if plan.has("beam"):
		await _play(_extra, plan.beam, plan.beam_pos, 0, 1)
	for slot in hit:
		var burn := _effect(108, FightFigure.cell_to_board(slot.cell))
		await _hurt(slot, enemy.enemy.damage_2, true)
		burn.queue_free()


## Plan des Feueratems je Zielfeld: {"pose", "fields", "beam", "beam_pos", "head", "head_offset"}
static func fire_plan(target: Vector2i) -> Dictionary:
	var plan := {"fields": []}
	if target.x in [7, 8, 9]:
		plan.pose = {7: 0xF, 8: 0x1E, 9: 0x2B}[target.x]
		plan.beam = 99
		plan.beam_pos = {7: Vector2i(0x45, 0x44), 8: Vector2i(0x56, 0x47), 9: Vector2i(0x52, 0x52)}[target.x]
		for y in 8:
			plan.fields.append(Vector2i(target.x, y))
	elif target == Vector2i(11, 11):
		plan.pose = 0x17
	elif target == Vector2i(10, 12):
		plan.pose = 0x26
	elif target.y == 10:
		plan.pose = 0x15
		plan.beam = 101
		plan.beam_pos = Vector2i(0xBF, 0x45)
		for x in range(10, 0x15):
			plan.fields.append(Vector2i(x, 10))
	else:
		# Schräge Reihen: (x, y) mit x + y = Summe; Anfang (10, Anfangszeile), Länge
		var rows := {15: [0x42, Vector2i(0x8C, 0x50), 5, 6], 16: [0x36, Vector2i(0x96, 0x50), 6, 7],
			17: [0x2A, Vector2i(0xA0, 0x50), 7, 7], 18: [5, Vector2i(0xAA, 0x50), 8, 7], 19: [8, Vector2i(0xB4, 0x50), 9, 7]}
		var sum := target.x + target.y
		var start_x := 10
		var row: Array = rows.get(sum, [])
		if sum == 20:
			row = [0x3E, Vector2i(0xBE, 0x50), 9, 7]
			start_x = 11
		if row.is_empty():
			plan.pose = FRONT_POSE
			return plan
		plan.pose = row[0]
		plan.beam = 100
		plan.beam_pos = row[1]
		plan.head = 0x60
		plan.head_offset = Vector2i(0x16, 0x1A)
		for c in row[3]:
			plan.fields.append(Vector2i(start_x + c, row[2] - c))
	return plan


## Zauber: ein Spruch aus der Liste der Monstersprüche, auf jeden Helden auf dem Brett mit 50 %
func _spells() -> void:
	var spell: Spell = screen.magic.monster_spells.get(GameState.rules.dice.pick(SPELL_TABLE))
	var targets: Array[FightHeroSlot] = []
	for slot in _hero_slots():
		if slot.hero != null and slot.visible and slot.is_alive() and screen._roll(100) < SPELL_CHANCE:
			targets.append(slot)
	await move_neck(FRONT_POSE)
	_head.hide()
	var head: Array = SPELL_HEADS[_column_band(pose)]
	await _play(_extra, head[0], HEAD_POS[pose] + Vector2i(0x1F - head[1], 0xE), 0, 1)
	_show_still()
	if spell == null or targets.is_empty():
		return
	await _magic_swirl()
	for slot in targets:
		if slot.is_alive():
			await screen.magic.cast(enemy, spell, slot, slot.cell, true)


## Der Zauber-Wirbel über dem Brett (DR_MAGIC.NVF)
func _magic_swirl() -> void:
	var path: String = ASSETS + "special/dragon/magic.png"
	if not ResourceLoader.exists(path):
		return
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture = load(path)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.battlefield.add_child(sprite)
	var full := Vector2(sprite.texture.get_size())
	for i in MAGIC_SIZES.size():
		sprite.position = Vector2(MAGIC_POS[i])
		sprite.scale = Vector2(MAGIC_SIZES[i]) / full
		await _wait(4)
	sprite.position = Vector2(MAGIC_FULL_POS)
	sprite.scale = Vector2.ONE
	await _wait(4)
	sprite.queue_free()


## Schaden an einem Helden: Würfel − RS, mit Feuer halbiert durch Asthenilring und Feuerbann; versteinert nichts
func _hurt(slot: FightHeroSlot, dice: DiceRoll, fire := false) -> void:
	if slot == null or not slot.is_alive():
		return
	var window: DiceWindow = screen.get_node("%FirstDice")
	screen.get_node("%SecondDice").hide()
	window.open(I18n.t(FightScreen.TEXT_DAMAGE), false, enemy.display_name())
	var total := await screen._roll_with_bonus(window, 6, dice.count, dice.modifier, slot.armour_value())
	if fire:
		if slot.has_effect_of(ASTHENIL_RING):
			@warning_ignore("integer_division")
			total /= 2
		if slot.has_status(&"fire_ward"):
			@warning_ignore("integer_division")
			total /= 2
	if slot.has_status(&"petrified"):
		total = 0
	window.show_result(I18n.t(FightScreen.TEXT_DAMAGE_RESULT) % total)
	var before := FightScreen.figure_state(slot)
	await slot.take_damage(total)
	screen.log_damage(slot, total, before)
	screen._refresh_active_hero()
	await screen._hold(screen.damage_hold_ms)
	screen._close_windows()


# --- Reaktionen --------------------------------------------------------------------------------------------------------

## Im Nahkampf getroffen bzw. pariert: der Hals fährt in eine zufällige Stellung
func flinch() -> void:
	await move_neck(_random_pose())
	_show_still()


## Von einem Zauber getroffen: Halsfolge und Gruppe 2 bzw. 3
func spell_hit() -> void:
	var second := GameState.rules.dice.chance(2)
	await move_neck(0x2D if second else 0x13)
	_head.hide()
	var sequence := HURT_NECK_A if second else HURT_NECK_B
	var at := Vector2i(0x8C, 5) if second else Vector2i(0xA1, -10)
	var group := 2 if second else 3
	var frames: Array = _groups.get(str(group), {}).get("frames", [])
	for i in sequence.size():
		pose = sequence[i]
		_set_frame(_neck, pose, 0, NECK_POS)
		if i < frames.size():
			_set_frame(_extra, group, i, at)
			_extra.show()
		await _wait(1)
	_show_still()


func _random_pose() -> int:
	var next := START_POSE
	while true:
		next = GameState.rules.dice.between(4, 0x4C)
		if not next in NO_POSE:
			break
	return next


## Hals schrittweise von der aktuellen in die Stellung `target`: je Schritt eine Zeile (±13) und eine
## Spalte (±1) näher, Stellungen, die es nicht gibt, werden übersprungen; der Kopf folgt (Ereignis 0x21)
func move_neck(target: int) -> void:
	for step in neck_path(pose, target):
		pose = step
		_set_frame(_neck, pose, 0, NECK_POS)
		_set_frame(_head, head_group(target), 0, HEAD_POS[pose])
		_neck.show()
		await _wait(3)
	pose = target


static func neck_path(from: int, target: int) -> Array[int]:
	var steps: Array[int] = []
	var current := from
	var column := target % POSE_COLUMNS
	var guard := 0
	while current != target and guard < 100:
		guard += 1
		var right := current % POSE_COLUMNS < column
		var tries := 0
		while true:
			tries += 1
			if target < current:
				if target + POSE_COLUMNS <= current:
					current -= POSE_COLUMNS
			elif current <= target - POSE_COLUMNS:
				current += POSE_COLUMNS
			var near := absi(current - target) < POSE_COLUMNS
			if right and current % POSE_COLUMNS < column and near:
				current += 1
			elif not right and column < current % POSE_COLUMNS and near:
				current -= 1
			# Stellungen ohne Bild überspringt das Original in derselben Schleife (Schutz gegen Endlosschleifen)
			if not current in NO_POSE or tries > 20:
				break
		steps.append(current)
	if steps.is_empty() or steps[-1] != target:
		steps.append(target)
	return steps


# --- Gnade -------------------------------------------------------------------------------------------------------------

## LE ≤ Flucht-LE: Arkandor verschont die Gruppe (`dragon_spared`) und fliegt davon; er gilt
## als besiegt. Der versteinerte NPC ist wieder frei.
func spare() -> void:
	GameState.world.dragon_spared = true
	await move_neck(FRONT_POSE)
	_head.hide()
	var next := 0
	var group: Dictionary = _groups.get("113", {})
	for repetition in 5:
		for frame in group.get("frames", []).size():
			if next < MERCY_LINES.size() and repetition >= MERCY_LINES[next][0]:
				_line(MERCY_LINES[next][1], MERCY_LINES[next][2])
				next += 1
			_set_frame(_extra, 113, frame, MERCY_POS)
			_extra.show()
			await _wait(3)
	await _wait_voice()
	_line(-1, 0)
	_body.hide()
	_neck.hide()
	await _play(_extra, 79, LEAVE_POS, 0, 1)
	_extra.hide()
	release_companion()
	enemy.life = 0
	# G20.2 (B-41, Nutzerentscheidung 02.12.2026): Die Gnade beendet den Kampf. Feindliche Beschwörungen verschwinden mit dem
	# Drachen (wie geflohen, ohne AP); im Original gilt der Sieg erst, wenn auch sie besiegt sind
	for other in screen._enemies_on_board():
		if other != enemy and other.is_alive() and not other.has_status(&"ally") and not other.has_status(&"bewitched"):
			screen.leave_board(other)


## Der beim Auftritt versteinerte NPC ist wieder frei (Gnade; mit A46 modern jeder Sieg). Die Versteinerung ist ein Merker
## am Helden (wie im Original, G20.1b) und bliebe sonst nach dem Kampf bestehen.
func release_companion() -> void:
	for slot in _hero_slots():
		if slot.hero != null and slot.hero.npc_id > 0:
			slot.remove_status(&"petrified")


# --- Wiedergabe --------------------------------------------------------------------------------------------------------

## Gruppe `group` an der Lage `at` (linke obere Ecke der Gruppe) abspielen; `on_event` bekommt die Bildereignisse
func _play(sprite: Sprite2D, group: int, at: Vector2i, delay: int, repeats: int, on_event := Callable()) -> void:
	var frames: Array = _groups.get(str(group), {}).get("frames", [])
	if frames.is_empty():
		return
	sprite.show()
	for _r in repeats:
		for i in frames.size():
			_set_frame(sprite, group, i, at)
			var event := int(frames[i].get("event", 0))
			Fx.special_marker(Fx.DRAGON_MARKS, event)   # Kampfgeräusch der Figur 0x9F (G15.10)
			if event != 0 and on_event.is_valid():
				on_event.call(event)
			await _wait(maxi(delay, 1))


func _set_frame(sprite: Sprite2D, group: int, index: int, at: Vector2i) -> void:
	var frames: Array = _groups.get(str(group), {}).get("frames", [])
	if index >= frames.size():
		return
	var frame: Dictionary = frames[index]
	var path: String = ASSETS + str(frame.file)
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
	sprite.position = Vector2(at) + Vector2(frame.offset[0], frame.offset[1])


## Effekt auf dem Brett (Brand auf einem Getroffenen, Gruppe 108 mit eigenem Anker)
func _effect(group: int, foot: Vector2) -> Node2D:
	var holder := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(sprite)
	holder.z_index = 1
	screen.battlefield.get_node("%Board").add_child(holder)
	var data: Dictionary = _groups.get(str(group), {})
	var anchor: Array = data.get("anchor", [0, 0])
	var frames: Array = data.get("frames", [])
	if not frames.is_empty():
		var frame: Dictionary = frames[0]
		if ResourceLoader.exists(ASSETS + str(frame.file)):
			sprite.texture = load(ASSETS + str(frame.file))
		sprite.position = foot + Vector2(anchor[0], anchor[1]) + Vector2(frame.offset[0], frame.offset[1])
	return holder


func _wait(ticks: int) -> void:
	await screen.get_tree().create_timer(ticks * TICK / time_scale).timeout


## Zeile `index` aus DRAGON.LTX zeigen und Sprachprobe `speech` sprechen; −1 nimmt den Text weg
func _line(index: int, speech: int) -> void:
	if index < 0:
		subtitle.call("")
		return
	lines_shown.append(index)
	subtitle.call(NltTexts.plain(NltTexts.text(TEXTS, index)))
	if speech > 0:
		_voice = Audio.play_speech(speech)


func _subtitle(text: String) -> void:
	screen.show_subtitle(text)
	if not text.is_empty():
		screen.log_line(text)


func _wait_voice() -> void:
	while _voice != null and _voice.playing and not Settings.muted and time_scale <= 1.0:
		await screen.get_tree().process_frame


## Aufräumen am Kampfende (Untertitel)
func finish() -> void:
	screen.show_subtitle("")
