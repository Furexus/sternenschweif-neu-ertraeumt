class_name DwellingVisit
extends RefCounted
## Wohnhäuser der Städte (W3, `docs/regeln/ORTE_UND_EREIGNISSE.md` §3): Will die Gruppe von
## vorn in ein Haus ohne eigenen Eingang (`BuildingEntrance`) gehen, läuft wie im Original eine der vier
## Abfuhr-Animationen GETOFF_1–4 (v = (x & 3) XOR (y & 3) der Gruppenposition) und dazu
## - ein Tipp, wenn die Gruppe auf dem Standfeld eines Tipp-Hauses steht: das
##   Ereignis, dessen Auslöser-Ebene (`EventTrigger`, „Schritt gegen“, Bezug Standfeld) dieses Feld malt
##   (z. B. `kvirasim.K6-0`);
## - sonst die Abfuhr GETOFF.LTX 4·v + W4 − 1 im Textfenster, das nach einem Klick oder nach 700 Takten
##   verschwindet (`REJECTION_SECONDS`).
## Finsterkoppen hat eigene Zwergenhäuser: dort läuft statt Abfuhr und Tipp das Ereignis FK3 (`OWN_HOUSES`), mit Hausverbot
## („Ingra zürnt“, Merker `finster_banned_dwarves_angry`) auch vor jedem anderen Gebäude außer dem Wegweiser (`redirect`).
##
## Vorn ist die Seite mit der Fläche des Objektcodes 1 im Modell (NLT_FORMATE_3D.md, Flag 0x40): bei allen
## Hausmodellen der Städte die Vorderseite (z−, wie bei den Gebäuden mit Eingang), bei NOBLE1 auch die Rückseite.

## Hausmodelle mit Front (Objektcode 1) und ihre Seiten relativ zur Kachelrichtung (0 = vorn, 2 = hinten);
## gelesen 28.10.2026 aus den .3D-Modellen (Flächen mit Flag 0x40 und Farbwert 1)
const FRONT_SIDES := {"STONEH1.3D": [0], "STONEH2.3D": [0], "STONEH3.3D": [0], "STONEH4.3D": [0], "WOODEN.3D": [0],
	"NOBLE1.3D": [0, 2], "NOBLE2.3D": [0], "GUARD.3D": [0], "ARMORY.3D": [0], "CASTLE2.3D": [0], "MILL.3D": [0],
	"INN.3D": [0], "TAVERN.3D": [0], "SHOP.3D": [0], "SMITH.3D": [0], "HEALER.3D": [0], "HERBIST.3D": [0],
	"TEMPLE.3D": [0], "BROTHEL.3D": [0]}
## Städte mit eigenen Häusern: Ereignis statt Abfuhr (Finsterkoppen: FK3)
## Haus der Schwester des Boten in Tiefhusen: nur mit A97 modern, sonst ein gewöhnliches Wohnhaus
const EXTRA_HOUSE := "tiefhusen.Alma"
const OWN_HOUSES := {"FINSTER": ["res://data/dsa/events/stadt_finsterkoppen.devt", "finster.FK3"]}
## Hausverbot der Stadt (FK3 vor jedem Gebäude außer dem Wegweiser)
const BAN_FLAGS := {"FINSTER": &"finster_banned_dwarves_angry"}
const TEXTS := "GETOFF"
const BOB := "GETOFF_%d"
## 700 Takte der Warteschleife (Vermutung: ein Takt je Bildwechsel bei 70 Hz)
const REJECTION_SECONDS := 10.0

## Ist `field` die Front eines Wohnhauses, in das man mit Blick `facing` hineingeht?
static func is_front(map: MapLoader, field: Vector2i, facing: int) -> bool:
	if map.walkable(field.x, field.y):
		return false
	var entrance := map.entrance_at(field)
	if entrance != null and entrance.building_type != BuildingEntrance.Type.HOUSE:
		return false
	var cell: Dictionary = map._cells.get(field, {})
	for side: int in FRONT_SIDES.get(String(cell.get("model", "")).to_upper(), []):
		if facing == (int(cell.rotation) + side + 2) % 4:
			return true
	return false


## Das Haus besuchen: Animation, dann Tipp oder Abfuhr (wartet, bis das Fenster zu ist)
static func visit(screen: BuildingScreen, map: MapLoader, standing: Vector2i, facing: int) -> void:
	var own: Array = OWN_HOUSES.get(MapLoader.place_of(map.map), [])
	if not own.is_empty():
		await _own_event(own)
		return
	var v := (standing.x & 3) ^ (standing.y & 3)
	screen.show_picture(BOB % (v + 1))
	var tip := tip_event(map, standing, facing)
	if not tip.is_empty():
		var heroes := GameState.active_heroes()
		await EventRunner.start(tip[0], tip[1], heroes[0] if not heroes.is_empty() else null)
	else:
		var roll := GameState.rules.dice.about(Dice.UNLOGGED).roll(4)
		await Ui.message(NltTexts.text(TEXTS, 4 * v + roll - 1), REJECTION_SECONDS)
	if is_instance_valid(screen):
		screen.hide_picture()


## Das Tipp-Ereignis für dieses Standfeld: [Ereignisdatei, Kennung], leer = keins (Auslöser „Schritt gegen“
## mit Bezug Standfeld in der Kartenszene)
static func tip_event(map: MapLoader, standing: Vector2i, facing: int) -> Array:
	var target := standing + Player.DIRECTION_VECTOR[facing]
	for trigger in map.event_triggers(EventTrigger.BUMP, target, facing, standing):
		if trigger.origin == EventTrigger.Origin.STANDING and not (Settings.rules.no_extra_probes and trigger.event_id == EXTRA_HOUSE):
			var path := EventCatalog.path_of(trigger.event_id)
			if not path.is_empty():
				var file := load(path) as EditorFile
				for flow_id: String in file.flows:
					if flow_id == trigger.event_id or flow_id.get_slice(".", 1) == trigger.event_id:
						return [path, flow_id]
	return []


## Gilt vor diesem Gebäude stattdessen das Hausereignis der Stadt (Hausverbot in Finsterkoppen, außer am Wegweiser)? Dann
## läuft es, und das Ergebnis ist true.
static func redirect(map: MapLoader, entrance: BuildingEntrance) -> bool:
	var place := MapLoader.place_of(map.map)
	if not BAN_FLAGS.has(place) or entrance.building_type == BuildingEntrance.Type.SIGNPOST \
			or GameState.world.flag(BAN_FLAGS[place]) == 0:
		return false
	await _own_event(OWN_HOUSES[place])
	return true


static func _own_event(own: Array) -> void:
	var heroes := GameState.active_heroes()
	await EventRunner.start(own[0], own[1], heroes[0] if not heroes.is_empty() else null)
