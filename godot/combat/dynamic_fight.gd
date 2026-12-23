class_name DynamicFight
extends RefCounted
## Dynamischer Kampf (Kampf 171, `docs/regeln/KAMPF.md` 8.6): Das Kampfbrett entsteht
## aus der Dungeonkarte rund um die Gruppe, die Gegner kommen aus den Gruppen des Ereignisses. Nachgebaut wie im
## Original, Schritt für Schritt:
## 1. Ausrichtung: freie Felder in −y, +y, +x, −x zählen → Anker 0–4.
## 2. leeres Brett FDEFMAT, 43 Dungeonfelder abtasten (Feldart aus FCONV), je Feld ein 4×4-Block
##    stempeln (Wände nach Wandart FNEIBOUR/FWALLTYP, Objekte, Türen, Wasser, Sumpf), Unerreichbares sperren
##    (mit der Wegsuche), Wandecken und Vorderkanten nachbearbeiten.
## 3. Helden: zufällig im Umkreis des Ankers (Abstand ≤ 4, Weg zum Anker); Gegner: zufällig aufs
##    Brett, bis der Abstand zum nächsten Helden im Band der Gruppe liegt (nach 50 Versuchen egal), Blick zum
##    nächsten Helden, Zweifeld-Gegner brauchen ihr Hinterteil frei; zuletzt schauen die Helden zum nächsten
##    Gegner.
## Brettwerte wie in SCENARIO.LST: 0 frei, 0xFE außerhalb, ab 50 FIGHTOBJ + 50; Helden 0xC9, Gegner 0xCA und Anker 0xCB
## sind Marken während des Aufbaus. Ergebnis ist ein Bauplan für `FightSceneBuilder`.
##
##     var plan := DynamicFight.new().build_plan(map, party.field, groups)
##     var scene := FightSceneBuilder.build(plan)

const DATA := "res://assets/nlt/fight/dynamic.json"
const ROWS := 24
const STRIDE := 25
const CELLS := 43
const HERO := 0xC9
const ENEMY := 0xCA
const ANCHOR := 0xCB
const BLOCKER := 0x8A
const OUTSIDE := 0xFE
const WATER := 0x9C
const SWAMP := 0x9D
## Nummer des dynamischen Kampfs
const NUMBER := 171
## Hintergründe des Kampfbretts (KAMPF.md 8.1): 0 Dungeon, 2 Land (Sumpf, Dungeon 4)
const BACKGROUNDS := {0: "dungback", 2: "landback"}
## Unsichtbare Sperrfelder (FIGHTOBJ 87–90, Brett 0x89–0x8C)
const INVISIBLE := [87, 88, 89, 90]
## Höchstzahl Gegnerplätze
const ENEMY_LIMIT := 20

static var _data: Dictionary = {}

var dice: Dice
var board := PackedByteArray()
## Kopie des Bretts für die Wegsuche
var _copy := PackedByteArray()
var background := 0
## Ausrichtung 0–4
var orientation := 4
## Feldarten der 43 abgetasteten Felder und ihrer seitlichen Nachbarn am Zeilenrand
var _kinds: Array[int] = []
var _edges: Array[int] = []
## Wasser zählt beim Aufbau als begehbar
var _water_passable := false
## Feldart eines Dungeonfelds: func(x: int, y: int) -> int (Feld der Gruppe = 1)
var _kind_of: Callable
var _width := 0
var _height := 0
var _party := Vector2i.ZERO


func _init(rules_dice: Dice = null) -> void:
	dice = rules_dice if rules_dice != null else GameState.rules.dice


## Die Tabellen (`tools/kampf_dynamisch_godot.py`); leer, wenn sie fehlen
static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		# JSON liefert Zahlen als float; die Tabellen sind ganzzahlig (Array.find/has vergleichen typgenau)
		_data = EditorFileLoader.whole_numbers(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	return _data


## Der Kampf hier: Karte und Feld der aktiven Gruppe in der Erkundung, Gegner aus `groups` (gewürfelt), als Szene;
## null ohne Erkundung bzw. Dungeonkarte
static func scene_here(groups: Array) -> PackedScene:
	var mode := SceneRouter.current
	if mode == null or SceneRouter.current_mode != &"exploration":
		return null
	var map := mode.get_node_or_null("Screen/View3D/Map") as MapLoader
	if map == null or not supports(map.map):
		return null
	var party := GameState.active()
	var members := party.members.filter(func(hero: Hero) -> bool: return hero != GameState.guest)
	var plan := DynamicFight.new().build_plan(map, party.field, groups, members.size(), GameState.guest != null)
	if plan.is_empty():
		return null
	var root := FightSceneBuilder.build(plan)
	root.set_meta(&"plan", plan)   # zum Speichern im Kampf (FightSave)
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## Ist hier ein dynamischer Kampf möglich (Erkundung auf einer Dungeonkarte)?
static func available_here() -> bool:
	var mode := SceneRouter.current
	if mode == null or SceneRouter.current_mode != &"exploration":
		return false
	var map := mode.get_node_or_null("Screen/View3D/Map") as MapLoader
	return map != null and supports(map.map)


## Gibt es für diese Karte einen dynamischen Kampf (eine Dungeonkarte mit FCONV-Zeile)?
static func supports(map_name: String) -> bool:
	return data().get("maps", {}).has(map_name.to_upper())


## Die Gegnergruppen eines Kampfknotens auswerten (`groups`: monster, count (Zahl/Formel), band, round, chance %, roll):
## jede Chance einzeln mit W100, gleiche Wurfkennung = ein gemeinsamer Wurf. Liefert [{monster, count, band, round}];
## leer = keine Gruppe kam zustande (kein Kampf). `count_of` rechnet eine Anzahl aus (Formeln des Ereignisses).
static func roll_groups(groups: Array, count_of: Callable, rules_dice: Dice) -> Array:
	var rolls := {}
	var result: Array = []
	for group: Dictionary in groups:
		if group.has("chance"):
			var roll: int
			var key: Variant = group.get("roll")
			if key != null and rolls.has(key):
				roll = rolls[key]
			else:
				roll = rules_dice.roll(100)
				if key != null:
					rolls[key] = roll
			if roll > int(group.chance):
				continue
		var count := int(count_of.call(group.get("count", 1)))
		if count > 0:
			result.append({"monster": int(group.monster), "count": count, "band": int(group.get("band", 0)),
				"round": int(group.get("round", 0))})
	return result


## Bauplan des Kampfs auf der Karte `map` (geladen) für die Gruppe auf `field`: Brett, Helden (Plätze 1–6 und 7 für den
## Begleiter) und die Gegner aus `groups` (Ergebnis von `roll_groups`); leer, wenn die Karte keine Dungeonkarte ist
func build_plan(map: MapLoader, field: Vector2i, groups: Array, heroes := 6, guest := false) -> Dictionary:
	var map_data: Dictionary = data().get("maps", {}).get(map.map.to_upper(), {})
	if map_data.is_empty():
		return {}
	var dungeon: int = map_data.dungeon
	var fconv: Array = data().fconv[dungeon - 1]
	var models: Dictionary = map_data.models
	var open_tiles: Array = map_data.open
	var kind_of := func(x: int, y: int) -> int:
		var tile := map.tile_index(Vector2i(x, y))
		var model := int(models.get(str(tile), 0)) if tile >= 0 else 0
		if model <= 0 or model > fconv.size():
			return 0
		var kind := int(fconv[model - 1])
		# Tür mit Zusatzwert (offen) wird Art 6
		if kind == 5:
			var door := map.door_at(Vector2i(x, y))
			if tile in open_tiles or (door != null and door.is_open()):
				kind = 6
		return kind
	return build_from(kind_of, map.width, map.height, field, dungeon, groups, heroes, guest)


## Wie `build_plan`, aber mit einer eigenen Feldart-Abfrage (Prüfungen): `kind_of(x, y)` liefert die FCONV-Art
func build_from(kind_of: Callable, width: int, height: int, field: Vector2i, dungeon: int, groups: Array,
		heroes := 6, guest := false) -> Dictionary:
	_kind_of = kind_of
	_width = width
	_height = height
	_party = field
	orientation = _choose_anchor()
	background = 2 if dungeon == 4 else 0
	_water_passable = true
	board = PackedByteArray()
	for row: Array in data().fdefmat:
		for v in row:
			board.append(int(v))
	_sample()
	_stamp()
	_water_passable = false
	var plan := {"nr": NUMBER, "name": "DYNAMIC", "scenario_name": "DYNAMIC", "background": BACKGROUNDS[background],
		"heroes": [], "enemies": []}
	# Helden: Plätze 1–6 der Reihe nach, der Begleiter auf Platz 7
	var slots: Array[int] = []
	for i in mini(heroes, 6):
		slots.append(i + 1)
	if guest:
		slots.append(7)
	for slot in slots:
		var placed := _place_hero()
		plan.heroes.append({"slot": slot, "x": placed.x, "y": placed.y, "facing": placed.z, "round": 0})
	for group: Dictionary in groups:
		for i in int(group.count):
			if plan.enemies.size() >= ENEMY_LIMIT:
				break
			var two: bool = int(group.monster) in data().two_field
			var placed := _place_monster(int(group.band), two)
			plan.enemies.append({"monster": int(group.monster), "x": placed.x, "y": placed.y, "facing": placed.z,
				"round": int(group.get("round", 0))})
	_face_heroes(plan.heroes)
	for i in board.size():
		if board[i] == HERO or board[i] == ENEMY:
			board[i] = 0
	_fill_lists(plan)
	plan["open_doors"] = _open_doors()
	return plan


## Offene Türen (Art 6) zwischen zwei Mauern: [x, y, Stück] des ersten ihrer vier Felder, für die eigene Dekoration (A122)
func _open_doors() -> Array:
	var out: Array = []
	var corners: Array = data().fbtables[5]
	for i in 40:
		if _kinds[i] != 6:
			continue
		var x := int(corners[i][0])
		var y := int(corners[i][1])
		if _is_wall(x + 1, y - 1) and _is_wall(x + 1, y + 4):
			out.append([x + 1, y, "Q"])
		elif _is_wall(x - 1, y + 1) and _is_wall(x + 4, y + 1):
			out.append([x, y + 1, "O"])
	return out


# --- Brett ------------------------------------------------------------------------------------------------------------

func _at(x: int, y: int) -> int:
	if x < 0 or x >= STRIDE or y < 0 or y >= ROWS:
		return 0
	return board[y * STRIDE + x]


func _put(x: int, y: int, value: int) -> void:
	if x >= 0 and x < STRIDE and y >= 0 and y < ROWS:
		board[y * STRIDE + x] = value & 0xFF


func _copy_get(x: int, y: int) -> int:
	if x < 0 or x >= STRIDE or y < 0 or y >= ROWS:
		return 0
	return _copy[y * STRIDE + x]


## Feldart eines Dungeonfelds: das Feld der Gruppe ist Boden
func _cell_kind(x: int, y: int) -> int:
	if x == _party.x and y == _party.y:
		return 1
	if x < 0 or y < 0 or x >= _width or y >= _height:
		return 0
	return int(_kind_of.call(x, y))


static func _stops(kind: int) -> bool:
	return kind in [0, 2, 5, 7, 8]


## Ausrichtung: freie Felder nach oben, unten, rechts und links zählen
func _choose_anchor() -> int:
	var up := 0
	var y := _party.y
	while true:
		y -= 1
		if y < 0 or _stops(_cell_kind(_party.x, y)):
			break
		up += 1
	var down := 0
	y = _party.y
	while true:
		y += 1
		if y == 64 or _stops(_cell_kind(_party.x, y)):
			break
		down += 1
	var right := 0
	var x := _party.x
	while true:
		x += 1
		if x == _width or _stops(_cell_kind(x, _party.y)):
			break
		right += 1
	var left := 0
	x = _party.x
	while true:
		x -= 1
		if x < 0 or _stops(_cell_kind(x, _party.y)):
			break
		left += 1
	if up - down < 3:
		if down - up < 3:
			if right - left < 4:
				return 4 if left - right < 4 else 1
			return 3
		if right - left < 4:
			return 0 if left - right < 4 else 1
		return 3
	if right - left < 4:
		return 2 if left - right < 4 else 1
	return 3


## Abtasten: die 43 Felder der Ausrichtung abtasten, am Zeilenrand dazu den seitlichen Nachbarn
func _sample() -> void:
	# Zuordnung Ausrichtung → Tabelle (Ausrichtung 0 → Tabelle 3, 1 → 4, 2 → 1, 3 → 2, 4 → 5)
	var table: Array = data().fbtables[[2, 3, 0, 1, 4][orientation]]
	var row_first: Array = data().row_first
	var row_last: Array = data().row_last
	_kinds.clear()
	_kinds.resize(CELLS)
	_edges.clear()
	_edges.resize(20)
	_edges.fill(0)
	for i in CELLS:
		var outside := false
		var x := _party.x + int(table[i][0])
		var y := _party.y + int(table[i][1])
		if x < 0:
			outside = true
			x = 0
		elif x > _width - 1:
			outside = true
			x = _width - 1
		if y < 0:
			y = 0
			outside = true
		elif y > _height - 1:
			outside = true
			y = _height - 1
		_kinds[i] = 0 if outside else _cell_kind(x, y)
		var first := row_first.find(i)
		if first == -1:
			var last := row_last.find(i)
			if last != -1:
				if not outside and x + 1 > _width - 1:
					outside = true
				_edges[10 + last] = 0 if outside else _cell_kind(x + 1, y)
		else:
			if not outside and x - 1 < 0:
				outside = true
			_edges[first] = 0 if outside else _cell_kind(x - 1, y)


## Wandart eines Felds (0–15 nach den vier Nachbarn; 0 auch außerhalb), −1 = keine Wand
func _wall_type(index: int) -> int:
	var grid: Array = data().fneibour
	var row := -1
	var col := -1
	for r in 10:
		col = (grid[r] as Array).find(index)
		if col != -1:
			row = r
			break
	var neighbour := func(r: int, c: int) -> int:
		var n := int(grid[r][c]) if r >= 0 and r < 10 and c >= 0 and c < 9 else -1
		return 2 if n == -1 else _kinds[n]
	var up: int = neighbour.call(row - 1, col)
	var right: int = neighbour.call(row, col + 1)
	var down: int = neighbour.call(row + 1, col)
	var left: int = neighbour.call(row, col - 1)
	if _kinds[index] == 2:
		if up == 2:
			if right == 2:
				if down == 2:
					return 0 if left == 2 else 11
				return 13 if left == 2 else 5
			if down == 2:
				return 12 if left == 2 else 6
			return 7 if left == 2 else 1
		if right == 2:
			if down == 2:
				return 14 if left == 2 else 9
			return 8 if left == 2 else 2
		if down == 2:
			return 10 if left == 2 else 3
		return 4 if left == 2 else 15
	if _kinds[index] == 0:
		return 0
	return -1


## Wand (FIGHTOBJ 0–19)
func _is_wall(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x > 24 or y > 24:
		return false
	var v := _at(x, y)
	return v > 0x31 and v < 0x46


## Türteil (FIGHTOBJ 108–123)
func _is_door(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x > 24 or y > 24:
		return false
	var v := _at(x, y)
	return v > 0x9D and v < 0xAE


## Unsichtbares Sperrfeld 0x89–0x8C
static func _is_blocker(value: int) -> bool:
	return value > 0x88 and value < 0x8D


## Blöcke stempeln und nachbearbeiten
func _stamp() -> void:
	var corners: Array = data().fbtables[5]
	var border: Array = data().border
	var walltyp: Array = data().fwalltyp
	var row_first: Array = data().row_first
	var row_last: Array = data().row_last
	for i in 40:
		if not (i > 3 and i != 7 and i != 12 and i != 18 and i != 25 and i != 32 and i < 38):
			continue
		var bx := int(corners[i][0])
		var by := int(corners[i][1])
		var wall := _wall_type(i)
		if wall != -1:
			for k in 12:
				var x := bx + int(border[k][0])
				var y := by + int(border[k][1])
				if x >= 0 and x < 24 and y >= 0 and y < 24 and (_at(x, y) == 0 or _at(x, y) == OUTSIDE):
					_put(x, y, int(walltyp[wall][k]) + 0x32)
			for offset: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
				var x := bx + offset.x
				var y := by + offset.y
				if x >= 0 and x < 24 and y >= 0 and y < 24:
					_put(x, y, BLOCKER)
		match _kinds[i]:
			3:
				if bx + 2 >= 0 and bx + 2 < 24 and by + 2 >= 0 and by + 2 < 24:
					_put(bx + 2, by + 2, 0x5E)
			10:
				if bx + 1 >= 0 and bx + 1 < 24 and by + 1 >= 0 and by + 1 < 24:
					_put(bx + 1, by + 1, 0x88)
			7, 8:
				for dy in 4:
					for dx in 4:
						var x := bx + dx
						var y := by + dy
						if x >= 0 and x < 24 and y >= 0 and y < 24:
							_put(x, y, WATER if _kinds[i] == 7 else SWAMP)
			5:
				var first := row_first.find(i)
				var left: int = _kinds[i - 1] if first == -1 else _edges[first]
				var last := row_last.find(i)
				var right: int = _kinds[i + 1] if last == -1 else _edges[10 + last]
				if left == 1 and right == 1:
					_put_checked(bx + 1, by, 0xA6)
					_put_checked(bx + 1, by + 1, 0xA7)
					_put_checked(bx + 1, by + 2, 0xA8)
					_put_checked(bx + 1, by + 3, 0xA9)
				else:
					_put_checked(bx, by + 1, 0xAA)
					_put_checked(bx + 1, by + 1, 0xAB)
					_put_checked(bx + 2, by + 1, 0xAC)
					_put_checked(bx + 3, by + 1, 0xAD)
	_block_unreachable()
	_wall_corners()
	_front_edge()
	_cut_front_walls()
	if background != 0:
		for y in 24:
			for x in 24:
				if not _is_wall(x, y):
					continue
				if background == 1 or background == 3:
					_put(x, y, _at(x, y) + 0x14)
					if _at(x, y) == 0x1D:
						_put(x + 1, y, 0x18)
						_put(x, y - 1, 0x17)
					if _at(x, y) == 0x27:
						_put(x + 1, y, 0x22)
						_put(x, y - 1, 0x21)
				elif background == 2:
					_put(x, y, _at(x, y) + 0x2D)


func _put_checked(x: int, y: int, value: int) -> void:
	if x >= 0 and x < 24 and y >= 0 and y < 24:
		_put(x, y, value)


## Was vom Anker aus nicht erreichbar ist, wird gesperrt (Wände an Türen bleiben)
func _block_unreachable() -> void:
	_copy = board.duplicate()
	var anchor := _anchor()
	_copy[anchor.y * STRIDE + anchor.x] = ANCHOR
	var x := 16
	var y := 0
	for i in 8:
		if not _is_wall(x, y):
			_copy[y * STRIDE + x] = 0
		x += 1
		y += 1
	x = 8
	y = 23
	for i in 16:
		if not _is_wall(x, y):
			_copy[y * STRIDE + x] = 0
		x += 1
		y -= 1
	for row in 24:
		var searching := true
		for col in 24:
			var v := _at(col, row)
			if searching:
				if v == BLOCKER:
					continue
				var reach := 1
				if col != anchor.x or row != anchor.y:
					reach = 1 if _reaches_anchor(col, row) else 0
				if reach == 0:
					searching = true
					# Das Sperrfeld bekommt hier ein vorzeichenbehaftetes Byte: Sperrfelder zählen nicht (wie im Original)
					if v == 0:
						_put(col, row, BLOCKER)
					else:
						var block := true
						if _is_wall(col, row):
							block = not (_at(col - 1, row) == 0xAD or _at(col + 1, row) == 0xAA
								or _at(col, row - 1) == 0xA9 or _at(col, row + 1) == 0xA6)
						if block:
							_put(col, row, BLOCKER)
						else:
							if v > 0x3B and v < 0x40:
								_put(col, row, 0x3C)
							if v > 0x3F and v < 0x44:
								_put(col, row, 0x43)
				elif v == 0:
					searching = false
			elif v != 0:
				searching = true


## Führt ein Weg von (x, y) zum Anker? (Breitensuche auf der Kopie, höchstens 49 Schritte; Wasser nur beim Aufbau)
func _reaches_anchor(x: int, y: int) -> bool:
	var dist := PackedByteArray()
	dist.resize(ROWS * STRIDE)
	dist.fill(0xFF)
	dist[y * STRIDE + x] = 0
	var steps: Array = data().neighbours
	var level := 0
	var progress := true
	while progress and level <= 0x31:
		progress = false
		level += 1
		for row in 24:
			for col in 24:
				if dist[row * STRIDE + col] != (level - 1) & 0xFF:
					continue
				for step: Array in steps:
					var nx := col + int(step[0])
					var ny := row + int(step[1])
					if nx < 0 or nx >= 24 or ny < 0 or ny >= 24 or dist[ny * STRIDE + nx] != 0xFF:
						continue
					var v := _copy_get(nx, ny)
					if v == 0 or (v == WATER and _water_passable):
						dist[ny * STRIDE + nx] = level
						progress = true
					elif v == OUTSIDE or v > 0x31 and v != ANCHOR:
						dist[ny * STRIDE + nx] = 0xCC
					elif v == ANCHOR:
						return true
	return false


## Nachbearbeitung: Sperrfelder an Wandecken werden Eck- und Endstücke
func _wall_corners() -> void:
	for y in 24:
		for x in 24:
			var v := _at(x, y)
			if v != 0x8A and v != 0x89:
				continue
			if y >= 1 and x >= 1 and _is_wall(x, y - 1) and _is_wall(x - 1, y) and not _is_wall(x - 1, y - 1):
				_put(x, y, 0x43)
				_put(x - 1, y, 0x43)
				_put(x, y - 1, 0x3F)
			elif y >= 1 and x <= 24 and _is_wall(x, y - 1) and _is_wall(x + 1, y) and not _is_wall(x + 1, y - 1):
				_put(x, y, 0x45)
				_put(x + 1, y, 0x40)
				_put(x, y - 1, 0x3F)
			elif y < 24 and x > 0 and _is_wall(x, y + 1) and _is_wall(x - 1, y) and not _is_wall(x - 1, y + 1):
				_put(x, y, 0x3C)
				_put(x - 1, y, 0x43)
				_put(x, y + 1, 0x3C)
			elif y < 24 and x < 25 and _is_wall(x, y + 1) and _is_wall(x + 1, y) and not _is_wall(x + 1, y + 1):
				_put(x, y, 0x3C)
				_put(x + 1, y, 0x40)
				_put(x, y + 1, 0x3C)


## Hintere Kanten: Zeile 0 und die rechte obere Diagonale
func _front_edge() -> void:
	for x in range(1, 20):
		if _at(x, 0) == BLOCKER and _at(x - 1, 1) == 0:
			_put(x, 0, 0x3C)
	for x in 20:
		var v := _at(x, 0)
		if v == BLOCKER:
			_put(x, 0, 0x89)
		elif v == 0x45:
			_put(x, 0, 0x40)
		elif v == 0x3F:
			_put(x, 0, 0x3C)
		elif v == 0x42 and (_at(x + 1, 0) < 0x3C or _at(x + 1, 0) > 0x45):
			_put(x, 0, 0x43)
	for i in 8:
		if _at(16 + i, 1 + i) == BLOCKER:
			_put(16 + i, 1 + i, 0x89)
			_put(16 + i, i, 0x89)
		elif _at(16 + i, i) == 0:
			_put(16 + i, i, OUTSIDE)
		elif _at(16 + i, i) == BLOCKER:
			_put(16 + i, i, 0x89)
		if _at(17 + i, i) == OUTSIDE and _is_wall(16 + i, i) and _is_wall(17 + i, i + 1):
			_put(17 + i, i, 0x3C)


## Zuletzt: die vorderste Wandreihe je Zeile wird niedriger (−10, Türteile −8), wenn die Felder
## schräg links darunter frei sind. Die Prüfung schräg unten vertauscht wie das Original x und y.
func _cut_front_walls() -> void:
	for y in 24:
		var x := 0
		while x < 24:
			if _is_blocker(_at(x, y)):
				x += 1
				continue
			if not (_is_wall(x, y) or _is_door(x, y)):
				break
			var lower := true
			if not _is_wall(x, y - 1) and not _is_wall(x, y + 1) and not _is_wall(x + 1, y) \
					and not _is_door(x, y - 1) and not _is_door(x, y + 1) and not _is_door(x + 1, y):
				lower = false
				x = _cut_run(x, y)
				break
			if _at(x, y + 1) == 0:
				lower = false
			else:
				lower = _diagonal_blocked(x, y)
			if lower:
				_lower(x, y)
			x = _cut_run(x, y)
			break


## Die folgenden Wand- und Türfelder der Reihe, solange die Diagonale darunter zu ist
func _cut_run(x: int, y: int) -> int:
	while true:
		x += 1
		if not (_is_wall(x, y) or _is_door(x, y)):
			return x
		if not _diagonal_blocked(x, y):
			return x
		_lower(x, y)
	return x


## Die Felder schräg links darunter (bis 4 Schritte bzw. zum Rand) sind belegt und nicht frei
## (Bugfix-Fassung 183, F93: das Original prüfte Wand und Tür mit vertauschten Koordinaten)
func _diagonal_blocked(x: int, y: int) -> bool:
	var step := 1
	while true:
		if x < step or y + step > 23 or step > 4:
			return true
		var v := _at(x - step, y + step)
		if v != 0 and _at(x - step, y + step + 1) != 0 and (_is_blocker(v) or _is_wall(x - step, y + step)
				or _is_door(x - step, y + step)):
			step += 1
			continue
		return false
	return false


func _lower(x: int, y: int) -> void:
	_put(x, y, _at(x, y) - (8 if _is_door(x, y) else 10))


# --- Aufstellung ------------------------------------------------------------------------------------------------------

func _anchor() -> Vector2i:
	var a: Array = data().anchors[orientation]
	return Vector2i(int(a[0]), int(a[1]))


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Zufallszahl `low`..`high`
func _between(low: int, high: int) -> int:
	return low + dice.roll(high - low + 1) - 1


## Platz eines Helden (x, y, Blick)
func _place_hero() -> Vector3i:
	var anchor := _anchor()
	var x_low := 0 if anchor.x < 5 else anchor.x - 5
	var x_high := anchor.x + 5 if anchor.x < 20 else 24
	var y_low := 0 if anchor.y < 5 else anchor.y - 5
	var y_high := anchor.y + 5 if anchor.y < 21 else 24
	var saved := _at(anchor.x, anchor.y)
	_put(anchor.x, anchor.y, ANCHOR)
	var spot := Vector2i.ZERO
	for attempt in 10000:
		spot = Vector2i(_between(x_low, x_high), _between(y_low, y_high))
		if _at(spot.x, spot.y) != 0:
			continue
		if _distance(spot, anchor) <= 4 and _reaches_anchor(spot.x, spot.y):
			break
	_put(anchor.x, anchor.y, saved)
	_put(spot.x, spot.y, HERO)
	var facing := (orientation + 1) % 4 if orientation != 4 else dice.roll(4) - 1
	return Vector3i(spot.x, spot.y, facing)


## Nächstes Feld mit dieser Marke (bei gleichem Abstand gewinnt eines in derselben Zeile oder Spalte)
func _nearest(from: Vector2i, marker: int) -> Array:
	var best := 99
	var found := from
	for y in 24:
		for x in STRIDE:
			if _at(x, y) != marker:
				continue
			var d := _distance(from, Vector2i(x, y))
			if d <= best and (d < best or from.x == x or from.y == y):
				found = Vector2i(x, y)
				best = d
	return [best, found]


## Blick von `from` zu `to`: 0, 1, 2, 3 wie im Kampfobjekt
static func _facing_towards(from: Vector2i, to: Vector2i) -> int:
	if from.x == to.x:
		return 1 if to.y < from.y else 3
	if from.y == to.y:
		return 2 if to.x < from.x else 0
	if to.x < from.x:
		if to.y < from.y:
			return 1 if from.x - to.x < from.y - to.y else 2
		return 3 if from.x - to.x < to.y - from.y else 2
	if to.y < from.y:
		return 1 if to.x - from.x < from.y - to.y else 0
	return 3 if to.x - from.x < to.y - from.y else 0


## Platz eines Gegners der Gruppe mit Abstandsband `band`; `two_field`: Hinterteil muss frei sein
func _place_monster(band: int, two_field: bool) -> Vector3i:
	var anchor := _anchor()
	var saved := _at(anchor.x, anchor.y)
	_put(anchor.x, anchor.y, ANCHOR)
	var bands: Array = data().bands
	var limits: Array = bands[clampi(band, 0, bands.size() - 1)]
	var tries := 0
	var spot := Vector2i.ZERO
	var facing := 0
	for attempt in 10000:
		spot = Vector2i(dice.roll(24) - 1, dice.roll(24) - 1)
		if _at(spot.x, spot.y) != 0:
			continue
		var reach := _reaches_anchor(spot.x, spot.y)
		tries += 1
		var nearest := _nearest(spot, HERO)
		var d: int = nearest[0]
		if not reach or not (tries > 50 or (int(limits[0]) <= d and d <= int(limits[1]))):
			continue
		facing = _facing_towards(spot, nearest[1])
		if two_field:
			var tail: Array = data().tail[facing]
			var tx := spot.x + int(tail[0])
			var ty := spot.y + int(tail[1])
			if _at(tx, ty) == 0 and ty >= 0 and ty < 25 and tx >= 0 and tx < 26:
				_put(tx, ty, ENEMY)
			else:
				continue
		break
	_put(anchor.x, anchor.y, saved)
	_put(spot.x, spot.y, ENEMY)
	return Vector3i(spot.x, spot.y, facing)


## Jeder Held schaut zum nächsten Gegner
func _face_heroes(heroes: Array) -> void:
	for hero: Dictionary in heroes:
		var nearest := _nearest(Vector2i(hero.x, hero.y), ENEMY)
		hero.facing = _facing_towards(Vector2i(hero.x, hero.y), nearest[1])


# --- Bauplan ----------------------------------------------------------------------------------------------------------

## Brett → Listen des Bauplans wie `tools/kampf_godot.py` (`kaempfe`) mit der Belegung `kampf.brett_belegen`
func _fill_lists(plan: Dictionary) -> void:
	var objects_data: Dictionary = FightSceneBuilder.manifest().get("objects", {})
	var occupied := []
	occupied.resize(ROWS * STRIDE)
	occupied.fill(0)
	for y in ROWS:
		for x in 24:
			var v := _at(x, y)
			if v >= 0xFD:
				occupied[y * STRIDE + x] = v
			elif v >= 0x89 and v <= 0x8C:
				occupied[y * STRIDE + x] = OUTSIDE
				for i in range(1, 8):
					if v == 0x8B and y + i < ROWS:
						occupied[(y + i) * STRIDE + x] = OUTSIDE
					if v == 0x8C and x + i < STRIDE:
						occupied[y * STRIDE + x + i] = OUTSIDE
			elif v == WATER or v == SWAMP:
				occupied[y * STRIDE + x] = 0xCD
			elif v >= 50:
				var entry: Dictionary = objects_data.get(str(v - 50), {})
				for offset: Array in entry.get("footprint", []):
					var fx := x + int(offset[0])
					var fy := y + int(offset[1])
					if fx >= 0 and fx < 24 and fy >= 0 and fy < ROWS:
						occupied[fy * STRIDE + fx] = -1
				if occupied[y * STRIDE + x] in [0, OUTSIDE]:
					occupied[y * STRIDE + x] = -1
	for i in 16:
		if occupied[(8 + i) * STRIDE + 23 - i] == 0:
			occupied[(8 + i) * STRIDE + 23 - i] = OUTSIDE
	for i in 8:
		if occupied[i * STRIDE + 16 + i] == 0:
			occupied[i * STRIDE + 16 + i] = OUTSIDE
	var objects: Array = []
	var blockers: Array = []
	var placeable: Array = []
	var blocked: Array = []
	for y in ROWS:
		for x in STRIDE:
			var v := _at(x, y)
			if v >= 50 and v < 0xF0:
				(blockers if v - 50 in INVISIBLE else objects).append([v - 50, x, y])
			if x < 24:
				var o: int = occupied[y * STRIDE + x]
				if o == 0:
					placeable.append([x, y])
				elif o == OUTSIDE and v != OUTSIDE:
					blocked.append([x, y])
	plan["objects"] = objects
	plan["invisible_blockers"] = blockers
	plan["placeable"] = placeable
	plan["blocked"] = blocked
