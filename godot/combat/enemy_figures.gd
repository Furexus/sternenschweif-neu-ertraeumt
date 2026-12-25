@tool
class_name EnemyFigures
extends RefCounted
## Neue Kampffiguren in bestehenden Kämpfen (A133, Nutzerwunsch 25.12.2026): Das Original zeigt viele Gegner mit derselben
## Figur (Druiden als Priester, die Hexe im Moor als Kampfmagier, 20 gleiche Elfen). Welche Figur wohin passt, steht in
## `combat/enemies/modern_figures.json`: je Gegnerart eine Liste, reihum verteilt, dazu Ausnahmen je Kampf. Beim Bau der
## Kampfszenen kommt sie in `FightEnemy.modern_figure` neben `dsa2_figure`; welche der beiden zu sehen ist, sagt der
## Schalter `RuleOptions.old_enemy_figures`. Werden die Felder im Editor geändert, schreibt das Speichern der Szene die
## Ausnahme hierher zurück (`record`), damit sie den nächsten Bau der Szenen übersteht.

const TABLE := "res://combat/enemies/modern_figures.json"
const PATHS: Array[String] = ["res://assets/eigen/fight/iso_chars/%s/%s.tres", "res://assets/nlt/fight/iso_chars/%s/%s.tres"]

static var _table := {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


static func load_figure(figure_name: String) -> IsoFigure:
	var path := path_of(figure_name)
	if path.is_empty():
		push_error("Kampffigur %s fehlt" % figure_name)
		return null
	return load(path) as IsoFigure


static func path_of(figure_name: String) -> String:
	for pattern in PATHS:
		var path := pattern % [figure_name, figure_name]
		if ResourceLoader.exists(path):
			return path
	return ""


## Alle Figuren der Tabelle, jede einmal
static func all_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for list: Array in table().types.values():
		for figure_name: String in list:
			if not figure_name.is_empty() and not names.has(figure_name):
				names.append(figure_name)
	return names


static func name_of(figure: IsoFigure) -> String:
	return figure.resource_path.get_file().get_basename() if figure != null else ""


## Neue Figuren der Gegnerart ("" = Figur des Originals); leer = die Art bleibt, wie sie ist
static func choices(monster: int) -> Array:
	return table().types.get(str(monster), [])


## Vorschlag für den `index`-ten Gegner (ab 0) dieser Art im Kampf `fight`; "" = Figur des Originals
static func suggestion(monster: int, index: int, fight: int) -> String:
	var names := choices(monster)
	return names[posmod(index + fight, names.size())] if not names.is_empty() else ""


## Beide Figuren aller Gegner eines frisch gebauten Kampfs
static func assign(enemies: Array[Node], fight: int) -> void:
	var exceptions: Dictionary = table().fights.get(str(fight), {})
	for node in enemies:
		var enemy := node as FightEnemy
		if enemy == null or enemy.enemy == null:
			continue
		dress(enemy, enemies, fight)
		var own: Dictionary = exceptions.get(_key(enemy), {})
		if not String(own.get("dsa2", "")).is_empty():
			enemy.dsa2_figure = load_figure(own.dsa2)
		if own.has("modern"):
			enemy.modern_figure = load_figure(own.modern) if not String(own.modern).is_empty() else enemy.enemy.figure


## Kampfszenen aus einer älteren Einrichtung der Originaldaten (`nlt.pck` bleibt bei einem Update liegen) kennen die Figuren
## noch nicht: beim Kampfbeginn nachtragen
static func assign_missing(enemies: Array[Node], fight: int) -> void:
	if enemies.any(func(node: Node) -> bool: return node is FightEnemy and (node as FightEnemy).modern_figure != null):
		return
	assign(enemies, fight)


## Beide Figuren nach der Gegnerart (auch für ausgetauschte und dazu gekommene Gegner)
static func dress(enemy: FightEnemy, siblings: Array[Node], fight := 0) -> void:
	if enemy.enemy == null or enemy.enemy.figure == null:
		return
	var wanted := suggestion(enemy.enemy.monster_id, _index(enemy, siblings), fight)
	enemy.dsa2_figure = enemy.enemy.figure
	enemy.modern_figure = load_figure(wanted) if not wanted.is_empty() else enemy.enemy.figure


## Trägt ein Held genau die Figur eines Gegners, nimmt der Gegner eine andere seiner Art: Sonst wären sie nicht zu
## unterscheiden
static func avoid(enemies: Array[Node], heroes: Array[Hero]) -> void:
	var taken := heroes.map(func(hero: Hero) -> String: return name_of(FigureCatalog.figure_of(hero)))
	for node in enemies:
		var enemy := node as FightEnemy
		if enemy == null or enemy.enemy == null or not name_of(enemy.modern_figure) in taken:
			continue
		var free := choices(enemy.enemy.monster_id).filter(func(text: String) -> bool: return not text in taken)
		if not free.is_empty():
			var wanted: String = free[_index(enemy, enemies) % free.size()]
			enemy.modern_figure = load_figure(wanted) if not wanted.is_empty() else enemy.enemy.figure


## Im Editor beim Speichern einer Kampfszene: Abweichungen vom Vorschlag in die Tabelle schreiben
static func record(enemies: Array[Node], scene_path: String, target := TABLE) -> void:
	if not scene_path.get_file().begins_with("fight_"):
		return
	_table = {}   # die Datei kann sich inzwischen geändert haben
	var fight := scene_path.get_file().get_slice("_", 1).to_int()
	var entry := {}
	for node in enemies:
		var enemy := node as FightEnemy
		if enemy == null or enemy.enemy == null or enemy.enemy.figure == null or _key(enemy).is_empty():
			continue
		var original := name_of(enemy.enemy.figure)
		var own := {}
		var modern := name_of(enemy.modern_figure)
		if modern == original:
			modern = ""
		if modern != suggestion(enemy.enemy.monster_id, _index(enemy, enemies), fight):
			own["modern"] = modern
		if enemy.dsa2_figure != null and name_of(enemy.dsa2_figure) != original:
			own["dsa2"] = name_of(enemy.dsa2_figure)
		if not own.is_empty():
			entry[_key(enemy)] = own
	var fights: Dictionary = table().fights
	if fights.get(str(fight), {}) == entry:
		return
	if entry.is_empty():
		fights.erase(str(fight))
	else:
		fights[str(fight)] = entry
	var file := FileAccess.open(target, FileAccess.WRITE)
	file.store_string(to_text(table()))


## Die Tabelle als Text, eine Zeile je Gegnerart bzw. Kampf
static func to_text(data: Dictionary) -> String:
	var parts: PackedStringArray = ["\"_note\": " + JSON.stringify(data._note)]
	for key: String in ["types", "fights"]:
		var section: Dictionary = data[key]
		var numbers := section.keys()
		numbers.sort_custom(func(a: String, b: String) -> bool: return a.to_int() < b.to_int())
		var lines := numbers.map(func(number: String) -> String:
			return "\"%s\": %s" % [number, JSON.stringify(section[number]).replace("\":", "\": ").replace(",", ", ")])
		parts.append("\"%s\": {\n%s%s}" % [key, ",\n".join(lines), "\n" if not lines.is_empty() else ""])
	return "{\n%s\n}\n" % ",\n".join(parts)


## Nummer des Gegners im Kampf am Anfang des Knotennamens („03_rogue“); "" bei selbst angelegten Knoten
static func _key(enemy: FightEnemy) -> String:
	var number := String(enemy.name).get_slice("_", 0)
	return number if number.is_valid_int() else ""


## Der wievielte Gegner seiner Art (ab 0)
static func _index(enemy: FightEnemy, siblings: Array[Node]) -> int:
	var count := 0
	for node in siblings:
		if node == enemy:
			break
		var other := node as FightEnemy
		if other != null and other.enemy != null and other.enemy.monster_id == enemy.enemy.monster_id:
			count += 1
	return count
