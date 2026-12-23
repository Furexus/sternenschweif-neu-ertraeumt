@tool
class_name EditorFlow
extends Resource
## Ein Ereignis oder Gespräch einer Editor-Datei (`EditorFile`): Knoten nach Kennung, Einstieg ist der
## Knoten `start`. Ein Knoten ist ein Dictionary mit `type`, seinen Feldern (`tools/ereignis_editor/
## README.md`, „Knotentypen“) und den Ausgängen `next` (Ausgang → Knotenkennung, leer = Ende); Auswahl-
## und Themenknoten tragen weitere `next` in ihren Einträgen.

const START := "start"

@export var id := ""
@export var title := ""
## Notiz des Autors (Belege, TODO)
@export_multiline var notes := ""
@export var nodes: Dictionary[String, Dictionary] = {}


static func from_json(data: Dictionary) -> EditorFlow:
	var flow := EditorFlow.new()
	flow.id = data.get("id", "")
	flow.title = data.get("title", "")
	flow.notes = data.get("notes", "")
	var raw: Dictionary = data.get("nodes", {})
	for node_id: String in raw:
		flow.nodes[node_id] = raw[node_id]
	return flow


func start() -> Dictionary:
	return nodes.get(START, {})


func node(node_id: String) -> Dictionary:
	return nodes.get(node_id, {})


## Alle Ziele der Ausgänge eines Knotens, auch die in Einträgen (Auswahl, Themen); ohne leere
static func targets(of: Variant) -> PackedStringArray:
	var found := PackedStringArray()
	if of is Dictionary:
		for key: String in of:
			var value: Variant = of[key]
			if key == "next" and value is Dictionary:
				for port: String in value:
					if value[port] is String and not (value[port] as String).is_empty():
						found.append(value[port])
			else:
				found.append_array(targets(value))
	elif of is Array:
		for value: Variant in of:
			found.append_array(targets(value))
	return found


## Aufbaufehler: fehlende Kennung oder Einstieg, Knoten ohne Typ, Ausgänge ins Leere (leer = in Ordnung)
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id.is_empty():
		found.append("keine Kennung")
	if not nodes.has(START):
		found.append("kein Knoten „start“")
	for node_id in nodes:
		if not nodes[node_id].get("type") is String:
			found.append("%s: kein Knotentyp" % node_id)
		for target in targets(nodes[node_id]):
			if not nodes.has(target):
				found.append("%s: Ausgang zu unbekanntem Knoten %s" % [node_id, target])
	return found
