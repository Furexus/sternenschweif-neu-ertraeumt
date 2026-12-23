class_name FlagCatalog
extends RefCounted
## Merkerkatalog (G1.4): alle Merker und Zähler der Ereignisse und Gespräche mit Art, Bereich und Beschreibung.
## Quelle ist das Verzeichnis, das der Ereigniseditor beim Speichern schreibt (`data/dsa/events/flags.json`,
## `build_flag_index` in `tools/ereignis_editor/server.py`); Beschreibungen und Zeitgeber kommen dort aus
## `tools/daten/merker_namen.json`. Abfrage über `Database.flags()`, die Werte stehen in
## `GameState.world` (`WorldState`).
##
## Bereiche heißen wie die Datei, in der ein Merker vorkommt: `dungeon/binge3`, `stadt/kvirasim`,
## `reise/abschnitte`, `gespraech/lowangen`; `spiel/<Ort>` sind Merker, die nur die Spiellogik
## kennt. Ein Merker kann in mehreren Bereichen stehen. `tmp_…`-Hilfszähler fehlen, sie leben nur
## innerhalb eines Ereignisses.

const PATH := "res://data/dsa/events/flags.json"
## Oberbereiche in der Reihenfolge der Anzeige
const AREA_NAMES := {"dungeon": "Dungeon", "stadt": "Stadt", "reise": "Überland",
	"gespraech": "Gespräche", "spiel": "Spiellogik"}
## Anzeigenamen der Unterbereiche, wo der Dateiname nicht reicht
const SUB_AREA_NAMES := {"reise/abschnitte": "feste Ereignisse: Abschnitte",
	"reise/punkte": "feste Ereignisse: Punkte", "reise/zufall": "Zufallsereignisse"}


class Entry:
	var name: StringName
	## "flag" (Ja/Nein) oder "counter"
	var kind: String
	var areas: PackedStringArray
	## Zählt mit der Spielzeit herunter (Minuten) wie ein Zeitgeber
	var is_timer: bool
	var description: String
	## Ereignis-IDs, die den Merker setzen bzw. abfragen
	var set_in: PackedStringArray
	var read_in: PackedStringArray

	func is_counter() -> bool:
		return kind == "counter"


var _entries: Dictionary[StringName, Entry] = {}


static func load_file(path := PATH) -> FlagCatalog:
	var catalog := FlagCatalog.new()
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary:
		push_warning("FlagCatalog: %s fehlt oder ist kein JSON" % path)
		return catalog
	var flags: Dictionary = data.get("flags", {})
	for flag_name: String in flags:
		var raw: Dictionary = flags[flag_name]
		var new_entry := Entry.new()
		new_entry.name = flag_name
		new_entry.kind = raw.get("kind", "flag")
		new_entry.areas = PackedStringArray(raw.get("areas", []))
		new_entry.is_timer = raw.get("timer", false)
		new_entry.description = raw.get("description", "")
		new_entry.set_in = PackedStringArray(raw.get("set_in", []).map(func(use: Dictionary) -> String: return use.event))
		new_entry.read_in = PackedStringArray(raw.get("read_in", []).map(func(use: Dictionary) -> String: return use.event))
		catalog._entries[new_entry.name] = new_entry
	return catalog


func has(flag_name: StringName) -> bool:
	return _entries.has(flag_name)


func entry(flag_name: StringName) -> Entry:
	return _entries.get(flag_name)


## Alle Einträge, natürlich nach Namen sortiert (`reise_a2_…` vor `reise_a10_…`)
func entries() -> Array[Entry]:
	var result: Array[Entry] = []
	result.assign(_entries.values())
	result.sort_custom(func(a: Entry, b: Entry) -> bool:
		return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
	return result


func size() -> int:
	return _entries.size()


## Alle vorkommenden Bereiche (`dungeon/binge3` …), sortiert
func areas() -> PackedStringArray:
	var found := {}
	for item: Entry in _entries.values():
		for area in item.areas:
			found[area] = true
	var result := PackedStringArray(found.keys())
	result.sort()
	return result


## Anzeigename eines Bereichs: „Dungeon“ für `dungeon`, „binge3“ für `dungeon/binge3`
static func area_name(area: String) -> String:
	if AREA_NAMES.has(area):
		return AREA_NAMES[area]
	return SUB_AREA_NAMES.get(area, area.get_slice("/", 1))
