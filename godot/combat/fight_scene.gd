class_name FightScene
extends Node2D
## Wurzel einer Kampfszene (docs/formate/KAMPFSZENEN.md). Der Ereignis-Editor verweist auf die
## Szene; Beute, Abenteuerpunkte und Folgen des Kampfes regelt das Ereignis.
##
## Felder zählen wie im Original (x = Spalte nach rechts unten, y = Zeile nach rechts oben);
## die Godot-Zelle der TileMapLayer ist (y, x).

## Brettgröße im Original: 25 Spalten, 24 Zeilen
const BOARD_SIZE := Vector2i(25, 24)

## Nummer in FIGHT.LST (−1 = eigener Kampf)
@export var fight_id := -1
@export var fight_name := ""
## Brett aus SCENARIO.LST, von dem die Szene erzeugt wurde
@export var scenario_name := ""

enum Initiative { RANDOM, HEROES, ENEMIES }

## Kampfart `game_next_fight_mode` (KAMPF.md 9.1), Werte wie im Original; Ereignisse setzen sie. Umgesetzt sind
## 3 (der erste Gegner handelt nicht), 4 (Gegner verängstigt, sie ziehen immer zuerst, keine
## Nachzügler) und 5 (Zweikampf: der erste Held gegen den ersten Gegner)
## Kampfart (`game_next_fight_mode`, KAMPF.md 9.1; im Original setzen sie die Ereignisse vor dem Kampf, im Port der Merker
## `game_next_fight_mode`, sonst diese Szene): 2 fällt ein Gegner, fliehen die übrigen (Markthalle Lowangen),
## 3 der erste Gegner handelt nicht (Sumpfrantze), 4 Gegner verängstigt (Hensger), 5 Zweikampf, 6 Bannbaladin auf ein
## Skelett beendet den Kampf (Tempel des Namenlosen, Ebene 2)
enum Kind { NORMAL = 0, ONE_FALLS_ALL_FLEE = 2, FIRST_ENEMY_IDLE = 3, ENEMIES_FRIGHTENED = 4, DUEL = 5,
	SKELETON_PEACE = 6 }

## Wer die erste Runde beginnt (KAMPF.md 3; im Original setzen das Ereignisse).
## Ab der zweiten Runde entscheidet der Zufall.
@export var initiative := Initiative.RANDOM
## Sonderkampf mit eigenem Ablauf statt Runden auf dem Brett (KAMPF.md 16.5): 0x493 (Drache), 0x495 (Feuerdämon)
enum Special { NONE, DRAGON, FIRE_DEMON }
@export var special := Special.NONE
@export var kind := Kind.NORMAL
## Beute beim Sieg (FIGHT.LST, KAMPF.md 16.2): Gegenstandsnummern (ITEMS.DAT), eine je Stück
@export var loot: Array[int] = []
## Geld beim Sieg in Hellern (Dukaten · 100 + Silber · 10 + Heller)
@export var money := 0
## Kampfmusik (G3.8); leer = QCOMBAT wie in jedem Kampf des Originals (die Sonderkämpfe 0x493 und
## 0x495 spielen DRAGON bzw. FIREGHST)
@export var music: MusicTrack
## Felder ohne Figur und Objekt, die trotzdem die Sicht sperren (Drache 0x493: Brettwert 0xCC, KAMPF.md 12.3)
@export var sight_blocking_fields: Array[Vector2i] = []

## Eigene Dekoration (A122, `FightDecor`): Themen des Bretts, danach richtet sich die Auswahl
@export var decor_themes: PackedStringArray = []
## Zufallskampf: bei jedem Kampf neu verteilen statt wie in dieser Szene gezeigt
@export var shuffle_decor := false
## Was hier steht (`FightDecor.apply`): [{name, x, y, removed: [[FIGHTOBJ, x, y], …]}]; ohne die Dekoration kommen die
## Objekte in `removed` zurück
@export var decor_placements: Array = []
## Stand der Verteilung beim Bau der Szene (`FightDecor.VERSION`)
@export var decor_version := 0

## QCOMBAT.XMI
const DEFAULT_MUSIC := 26


func _ready() -> void:
	# Begehbare Felder und Sperrmarken sind nur eine Hilfe im Editor
	%Placeable.hide()
	%Blocked.hide()


static func to_field(cell: Vector2i) -> Vector2i:
	return Vector2i(cell.y, cell.x)


static func to_cell(field: Vector2i) -> Vector2i:
	return Vector2i(field.y, field.x)


## Feld unter einem Punkt im Koordinatensystem von %Board
func field_at(board_position: Vector2) -> Vector2i:
	return to_field(%Grid.local_to_map(board_position))


## Alle Felder des Bretts: mit Raster (Ebene Grid) und die der Umgebungsobjekte
func board_fields() -> Array[Vector2i]:
	var seen := {}
	var fields: Array[Vector2i] = []
	for cell in %Grid.get_used_cells():
		seen[to_field(cell)] = true
		fields.append(to_field(cell))
	# Umgebungsobjekte am Rand (Bäume, Mauern) liegen oft außerhalb des Rasters: Sie gehören trotzdem zum Brett und
	# sind kein Weg hinaus – sonst flohen Figuren in einen Baum hinein und verschwanden (Playtest PT15)
	for field: Vector2i in object_fields():
		if not seen.has(field):
			fields.append(field)
	# Eine offene Tür, hinter der nichts mehr kommt, führt hinaus
	var ways_out := {}
	for field in FightDoors.passages(self):
		if not _leads_on(field):
			ways_out[field] = true
	return fields if ways_out.is_empty() else fields.filter(func(field: Vector2i) -> bool: return not ways_out.has(field))


## Geht es hinter dem Durchgang einer offenen Tür auf dem Brett weiter?
func _leads_on(field: Vector2i) -> bool:
	var ground := %Placeable as TileMapLayer
	if ground.get_cell_source_id(to_cell(field)) >= 0:
		return true
	return FightFigure.STEPS.filter(func(step: Vector2i) -> bool:
		return ground.get_cell_source_id(to_cell(field + step)) >= 0).size() > 1


## Felder, die Umgebungsobjekte belegen (Ankerfeld und Grundfläche aus Custom Data "footprint"),
## Feld → durchsichtig (Custom Data "see_through")
func object_fields() -> Dictionary:
	var out := {}
	for cell in %Objects.get_used_cells():
		var data: TileData = %Objects.get_cell_tile_data(cell)
		var field := to_field(cell)
		var see_through: bool = data.get_custom_data("see_through")
		out[field] = see_through
		for offset: Vector2 in data.get_custom_data("footprint"):
			out[field + Vector2i(offset)] = see_through
	# Eigene Dekoration: "footprint" nennt alle Felder, auch das eigene (Wandschmuck und Hinterstücke haben keine)
	for layer_name: String in ["%Masonry", "%Decor"]:
		var decor := get_node_or_null(layer_name) as TileMapLayer
		if decor == null:
			continue
		for cell in decor.get_used_cells():
			var data := decor.get_cell_tile_data(cell)
			for offset: Vector2 in data.get_custom_data("footprint"):
				out[to_field(cell) + Vector2i(offset)] = data.get_custom_data("see_through")
	return out


## Art des Bodens auf `field` (`FightGround.Kind`, A122)
func ground_at(field: Vector2i) -> FightGround.Kind:
	var ground := get_node_or_null("%Ground") as FightGround
	return ground.kind_at(field) if ground != null else FightGround.Kind.NONE


## Tiefes Wasser oder Sumpf: Wer hineingeht, muss schwimmen (A122)
func is_deep_water(field: Vector2i) -> bool:
	var ground := get_node_or_null("%Ground") as FightGround
	return ground != null and ground.is_deep(field)


## Eisfläche, auf der man einbrechen kann (A124)
func is_ice(field: Vector2i) -> bool:
	var ground := get_node_or_null("%Ground") as FightGround
	return ground != null and ground.is_ice(field)


## Begehbare Felder laut Ebene Placeable, ohne Felder mit Umgebungsobjekten
func walkable_fields() -> Array[Vector2i]:
	var objects := object_fields()
	var fields: Array[Vector2i] = []
	for cell in %Placeable.get_used_cells():
		var field := to_field(cell)
		if not objects.has(field):
			fields.append(field)
	for field in FightDoors.passages(self):
		if _leads_on(field) and not field in fields:
			fields.append(field)
	return fields


## Alle Figuren, die gerade auf dem Brett stehen (sichtbar, keine Nachzügler, nicht tot)
func figures_on_board() -> Array[FightFigure]:
	var out: Array[FightFigure] = []
	for group in [%Enemies, %Heroes]:
		for node in group.get_children():
			var figure := node as FightFigure
			if figure.visible and figure.appear_round == 0 and figure.is_alive():
				out.append(figure)
	return out


## Bresenham-Linie von `from` nach `to`, beide Enden eingeschlossen
static func line_fields(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var fields: Array[Vector2i] = []
	var d := (to - from).abs()
	var s := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var err := d.x - d.y
	var p := from
	while true:
		fields.append(p)
		if p == to:
			break
		var e2 := 2 * err
		if e2 > -d.y:
			err -= d.y
			p.x += s.x
		if e2 < d.x:
			err += d.x
			p.y += s.y
	return fields


## Sichtlinie wie im Original (KAMPF.md 12.3): Die Felder zwischen `from` und `to`
## (ohne beide Enden) dürfen weder ein undurchsichtiges Objekt noch eine handlungsfähige Figur tragen
func line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	return line_clear(from, to, sight_blockers())


## Felder, die die Sicht sperren (Feld → true): undurchsichtige Objekte und Figuren, die die Sicht
## versperren. Für viele Sichtprüfungen hintereinander einmal holen und an `line_clear` geben.
func sight_blockers() -> Dictionary:
	var blocked := {}
	for field in sight_blocking_fields:
		blocked[field] = true
	var objects := object_fields()
	for field in objects:
		if not objects[field]:
			blocked[field] = true
	for figure in figures_on_board():
		if figure.blocks_sight():
			for field in figure.occupied_fields():
				blocked[field] = true
	return blocked


## Ist die Linie zwischen den Endfeldern frei von `blocked`?
static func line_clear(from: Vector2i, to: Vector2i, blocked: Dictionary) -> bool:
	var line := line_fields(from, to)
	for i in range(1, line.size() - 1):
		if blocked.has(line[i]):
			return false
	return true


## Umgebungsobjekt FIGHTOBJ `number` auf `field` setzen (Hexenknoten); die Kachel wird über ihre
## Custom Data „fightobj“ gefunden
func place_object(number: int, field: Vector2i) -> void:
	var source := %Objects.tile_set.get_source(0) as TileSetAtlasSource
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		if source.get_tile_data(coords, 0).get_custom_data("fightobj") == number:
			%Objects.set_cell(to_cell(field), 0, coords)
			return
	push_error("FIGHTOBJ %d fehlt" % number)


## Atlaskoordinate der Brett-Kachel mit Custom Data "marker" = `marker` (grid, path, out_of_reach …)
func marker_tile(marker: String) -> Vector2i:
	var source := %Path.tile_set.get_source(0) as TileSetAtlasSource
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		if source.get_tile_data(coords, 0).get_custom_data("marker") == marker:
			return coords
	push_error("Brett-Kachel '%s' fehlt" % marker)
	return Vector2i(-1, -1)
