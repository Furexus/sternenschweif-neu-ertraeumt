extends Node
## Sind alle Ereignisse der Editor-Dateien angeschlossen (Fahrplan G5.2)? Jedes Ereignis braucht
## - in Städten und Dungeons eine Auslöser-Ebene (`EventTrigger` unter `Events` einer Kartenszene),
## - auf der Reise einen Marker der Weltkarte (`TravelEventMarker`),
## - oder einen Code-Auslöser mit Begründung (`data/dsa/code_triggers.json`: Zeitgeber, Türen, Herbergen …)
## - oder einen Aufrufer (Knoten `jump` eines anderen Ereignisses)
## - oder einen Zeit-/Merkerauslöser am Startknoten (`clock`, `EventClockSystem`).
## Außerdem: jede Ebene nennt ein vorhandenes Ereignis und löst irgendwo aus, jeder Code-Auslöser nennt ein
## vorhandenes Ereignis, und ein Tipp-Haus (W3) findet sein Ereignis über die Ebene. Gespräche (.dtlk) folgen
## mit dem Gesprächsbildschirm. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckEventTriggers.tscn

const CODE_TRIGGERS := "res://data/dsa/code_triggers.json"
const WORLD_MAP := "res://assets/nlt/travel/world_map.tscn"
## So viele unverbundene Ereignisse nennt die Ausgabe einzeln
const LIST_LIMIT := 40

var _errors := 0


func _ready() -> void:
	var ids := {}
	var jumped := {}
	var clocked := {}
	for entry in EventCatalog.entries():
		ids[entry.id] = entry.path
	for file_name in DirAccess.get_files_at(GameContent.active().events_dir):
		if file_name.get_extension() != "devt":
			continue
		var file: EditorFile = load(GameContent.active().events_dir + file_name)
		for flow: EditorFlow in file.flows.values():
			if flow.start().get("clock") is Dictionary:
				clocked[flow.id] = true
			for node: Dictionary in flow.nodes.values():
				if node.get("type") == "jump" and String(node.get("event", "")) != "":
					jumped[node.event] = true
	var placed := _map_triggers(ids)
	var markers := _travel_markers()
	var code: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CODE_TRIGGERS))
	var unknown_code := code.keys().filter(func(id: String) -> bool: return not ids.has(id))
	_expect(unknown_code.is_empty(), "Code-Auslöser nennen vorhandene Ereignisse (unbekannt: %s)" % [unknown_code])
	var missing: Array[String] = []
	for id: String in ids:
		if not (placed.has(id) or markers.has(id) or code.has(id) or jumped.has(id) or clocked.has(id)):
			missing.append(id)
	_expect(missing.is_empty(), "alle %d Ereignisse angeschlossen (Ebene %d, Reisemarker %d, Code %d, Sprung %d, Zeit/Merker %d)%s"
		% [ids.size(), placed.size(), markers.size(), code.size(), jumped.size(), clocked.size(),
			"" if missing.is_empty() else "; ohne Auslöser %d: %s" % [missing.size(), ", ".join(missing.slice(0, LIST_LIMIT))]])
	_check_house_hint()
	_check_index()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Ereignis-ID → Karten mit einer Ebene dafür; prüft dabei jede Ebene
func _map_triggers(ids: Dictionary) -> Dictionary:
	var placed := {}
	var bad: Array[String] = []
	var too_wide: Array[String] = []
	var named := RegEx.create_from_string("Feldwechsel auf \\(\\d+,\\d+\\)")
	var maps := MapLoader.map_names()
	for map_name in maps:
		var layout := (load(MapLoader.layout_path(map_name)) as PackedScene).instantiate() as MapLayout
		var events := layout.get_node_or_null("Events")
		for child in events.get_children() if events != null else []:
			var trigger := child as EventTrigger
			if trigger == null:
				continue
			var empty := trigger.get_used_cells().is_empty() and not trigger.whole_map \
				and trigger.kinds & EventTrigger.ARRIVE == 0
			if not ids.has(trigger.event_id) or empty or trigger.kinds == 0:
				bad.append("%s/%s" % [map_name, trigger.name])
			# Nennt die Ortsangabe einzelne Felder, darf die Ebene nicht für die ganze Karte gelten (Wachposten der Blutzinnen)
			if trigger.whole_map and trigger.kinds & EventTrigger.ENTER and named.search(_where(ids, trigger.event_id)) != null:
				too_wide.append("%s/%s" % [map_name, trigger.name])
			placed[trigger.event_id] = placed.get(trigger.event_id, []) + [map_name]
		layout.free()
	_expect(bad.is_empty(), "Auslöser-Ebenen der %d Karten: Ereignis vorhanden, Art gesetzt, Felder gemalt (fehlerhaft: %s)"
		% [maps.size(), ", ".join(bad)])
	_expect(too_wide.is_empty(), "keine Ebene für die ganze Karte, deren Ereignis Felder nennt (%s)" % ", ".join(too_wide))
	return placed


## Ortsangabe am Startknoten eines Ereignisses
func _where(ids: Dictionary, id: String) -> String:
	return str((load(ids[id]) as EditorFile).flow(id).start().get("where", "")) if ids.has(id) else ""


## Ereignis-IDs der Marker auf der Weltkarte der Reise
func _travel_markers() -> Dictionary:
	var found := {}
	if not ResourceLoader.exists(WORLD_MAP):
		_expect(false, "Weltkarte %s vorhanden" % WORLD_MAP)
		return found
	var world := (load(WORLD_MAP) as PackedScene).instantiate()
	for marker in world.find_children("*", "TravelEventMarker", true, false):
		found[(marker as TravelEventMarker).event_id] = true
	world.free()
	return found


## Tipp-Haus 0 in Kvirasim: von (15,14) mit Blick auf die Hausfront kommt `kvirasim.K6-0`
func _check_house_hint() -> void:
	var map := MapLoader.new()
	map.map = "KVIRASIM"
	add_child(map)
	var tip: Array = []
	for facing in 4:
		if DwellingVisit.is_front(map, Vector2i(15, 14) + Player.DIRECTION_VECTOR[facing], facing):
			tip = DwellingVisit.tip_event(map, Vector2i(15, 14), facing)
	_expect(tip.size() == 2 and tip[1] == "kvirasim.K6-0", "Tipp-Haus über die Ebene: %s" % [tip])
	map.queue_free()


## Der Index des MapLoaders: Blick auf das Skelett (12,7) in BINGE2 (B2-5), die Treppe (9,0) ist ein Feldobjekt
## (`Stairs` nach FINSTER), Betreten von BINGE7 (B7-2-Ankunft), B2-3 nur mit Blick nach Süden
func _check_index() -> void:
	var map := MapLoader.new()
	map.map = "BINGE2"
	add_child(map)
	var skeleton := map.event_triggers(EventTrigger.LOOK, Vector2i(12, 7), 0).map(func(t: EventTrigger) -> String: return t.event_id)
	var stairs := map.objects_at(Vector2i(9, 0)).filter(func(o: FieldObject) -> bool: return o is Stairs)
	var portal_south := map.event_triggers(EventTrigger.LOOK, Vector2i(12, 4), 2).size()
	var portal_north := map.event_triggers(EventTrigger.LOOK, Vector2i(12, 4), 0).size()
	_expect(skeleton == ["binge2.B2-5"] and portal_south == 1 and portal_north == 0,
		"BINGE2: Blick auf (12,7) %s, B2-3 nur mit Blick nach Süden (%d/%d)" % [skeleton, portal_south, portal_north])
	_expect(stairs.size() == 1 and (stairs[0] as Stairs).target_map == "FINSTER"
			and map.event_triggers(EventTrigger.LOOK, Vector2i(9, 0), 0).is_empty(),
		"BINGE2: Treppe (9,0) ist ein Feldobjekt nach FINSTER, kein Ereignis")
	map.queue_free()
	var binge7 := MapLoader.new()
	binge7.map = "BINGE7"
	add_child(binge7)
	var arrive := binge7.event_triggers(EventTrigger.ARRIVE, Vector2i.ZERO, 0).map(func(t: EventTrigger) -> String: return t.event_id)
	_expect("binge7.B7-2-Ankunft" in arrive, "BINGE7: Betreten der Karte %s" % [arrive])
	binge7.queue_free()


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
