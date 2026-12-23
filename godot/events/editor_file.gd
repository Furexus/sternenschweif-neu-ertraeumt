@tool
class_name EditorFile
extends Resource
## Eine Datei des Ereigniseditors (G6.1, Format in `tools/ereignis_editor/README.md`): Ereignisse (`.devt`
## DSA, `.evt` anderes Projekt) oder Gespräche (`.dtlk` DSA, `.tlk` anderes Projekt). `load("res://data/dsa/events/….devt")`
## liefert sie über `EditorFileLoader`. Jeder Eintrag ist ein `EditorFlow` (ein Ereignis bzw. ein Gespräch);
## seine Knoten bleiben, wie der Editor sie schreibt, ausgeführt werden sie vom Ereignisläufer (G6.2).

enum Kind { EVENTS, DIALOGS }

## Dateiendung → Art
const EXTENSIONS := {"devt": Kind.EVENTS, "evt": Kind.EVENTS, "dtlk": Kind.DIALOGS, "tlk": Kind.DIALOGS}
## Liste der Einträge je Art im JSON
const LIST_KEYS := {Kind.EVENTS: "events", Kind.DIALOGS: "dialogs"}

@export var kind := Kind.EVENTS
## Formatkennung des Editors, z. B. „nlt.events“, „nlt.dialogs“
@export var format := ""
@export var version := 0
## Ereigniskategorie der Datei (nur Ereignisse), z. B. „city_random“
@export var category := ""
## Ereignisse bzw. Gespräche nach Kennung, in der Reihenfolge der Datei
@export var flows: Dictionary[String, EditorFlow] = {}


static func from_json(data: Dictionary, file_kind: Kind) -> EditorFile:
	var file := EditorFile.new()
	file.kind = file_kind
	file.format = data.get("format", "")
	file.version = data.get("version", 0)
	file.category = data.get("category", "")
	for entry: Dictionary in data.get(LIST_KEYS[file_kind], []):
		var loaded := EditorFlow.from_json(entry)
		file.flows[loaded.id] = loaded
	return file


func flow(id: String) -> EditorFlow:
	return flows.get(id)


## Aufbaufehler aller Einträge (leer = in Ordnung), siehe `EditorFlow.problems`
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if format.is_empty():
		found.append("keine Formatkennung")
	for flow_id in flows:
		for problem in flows[flow_id].problems():
			found.append("%s: %s" % [flow_id, problem])
	return found
