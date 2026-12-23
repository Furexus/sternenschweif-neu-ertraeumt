class_name DialogTopicsDSA2
extends DialogRules
## Themenfreischaltung zu Gesprächsbeginn nach DSA2 (`docs/formate/TLK_SKRIPTE.md` 2):
## Der Status der Themen 7–20 und 42–71 wird bei jedem Gesprächsbeginn auf 0 gesetzt und neu bestimmt – je Ort feste
## Themen, Themen nach Merkern und „Ort bekannt“-Merker (`game_kvirasim_hint`–2578); danach überall `kvirasim_intro_flag_1` → Thema 43, `game_first_inn_dream_seen` →
## Thema 45. Ein gelerntes Thema dieser Bereiche zählt also nur, wo es das Original anbietet.
##
## Seit 20.11.2026 (Nutzerwunsch) stehen die Regeln als bearbeitbare Listen (`DialogTopicList`) am Ort:
## - Stadt bzw. jede Karte: `MapLoader.topics` der Ortsszene (in Dungeons gilt die Vorgabe, wie im Original),
## - Dorf (die Gruppe steht auf der Reise an seiner Kreuzung): `GameContent.village_topics[Name]`,
## - sonst (Dungeons, Reise, Karten ohne Liste): `GameContent.default_topics`,
## - zuletzt überall `GameContent.common_topics`.
## Eine Liste ohne `replaces_default` ergänzt die Vorgabe nur. Erzeugt aus dem Original von
## `tools/gespraechsthemen_godot.py` (mit Gegenprobe gegen `dialog_topics.json`).

## Themenbereiche, die bei jedem Gesprächsbeginn neu bestimmt werden
const RECOMPUTED: Array[Vector2i] = [Vector2i(7, 20), Vector2i(42, 71)]


func recomputed(number: int) -> bool:
	for span in RECOMPUTED:
		if number >= span.x and number <= span.y:
			return true
	return false


## Status der Themen zu Gesprächsbeginn: Nummer → true (angeboten) bzw. false (hier verboten); setzt die Merker der
## Regeln
func topics_at_start(map: String) -> Dictionary:
	var status := {}
	var content := GameContent.active()
	var world := GameState.world
	var own := place_topics(map)
	if (own == null or not own.replaces_default) and content.default_topics != null:
		content.default_topics.apply(world, status)
	if own != null:
		own.apply(world, status)
	if content.common_topics != null:
		content.common_topics.apply(world, status)
	return status


## Die eigene Liste des Orts (null = nur die Vorgabe): Karte mit Liste, außer in Dungeons; auf der Reise das Dorf an
## der Kreuzung der Gruppe
static func place_topics(map: String) -> DialogTopicList:
	var info := MapLoader.info(map) if not map.is_empty() else {"exists": false}
	if info.exists:
		return info.get("topics") as DialogTopicList if int(info.get("dungeon_number", 0)) == 0 else null
	var village := village_here()
	return GameContent.active().village_topics.get(village) as DialogTopicList if not village.is_empty() else null


## Name des Dorfs, an dessen Kreuzung die Gruppe auf der Reise steht ("" = keins). Ohne Bezug auf die Klassen der Reise
## (`WorldMap`, `TravelPlace`): das gäbe eine Abhängigkeitsschleife beim Kompilieren der Autoloads
static func village_here() -> String:
	var travel := GameState.active().travel
	if travel == null or not travel.is_at_junction():
		return ""
	if _world_map == null and ResourceLoader.exists(WORLD_MAP):
		_world_map = (load(WORLD_MAP) as PackedScene).instantiate()
	if _world_map == null:
		return ""
	var place: Object = _world_map.call("place_at", travel.junction)
	return str(place.get("display_name")) if place != null and int(place.get("kind")) == VILLAGE_KIND else ""


## Weltkarte (`TravelMode.WORLD_MAP`) und Ortsart Dorf (`TravelPlace.Kind.VILLAGE`)
const WORLD_MAP := "res://assets/nlt/travel/world_map.tscn"
const VILLAGE_KIND := 1
static var _world_map: Node
