@tool
class_name Lever
extends FieldObject
## Hebel als Feldobjekt (G5.3): Schaut die Gruppe darauf, schaltet er um (`on`), setzt den Merker `flag`
## entsprechend und stellt die Grafik um. Im Original (z. B. B3-3) dreht der Hebel
## sein Modell: K3LEVER zeigt auf der Nordseite „Hebel oben“, auf der Ostseite „Hebel unten“, Drehung 0 bzw. 3
## zeigt dem Betrachter die eine oder die andere (`rotation_off`, `rotation_on`). Alternativ lässt sich je
## Stellung eine andere Kachel setzen (`tile_on`, `tile_off`). Was der Merker bewirkt (Falle scharf, Tür, Wand),
## regeln die Objekte bzw. Ereignisse, die ihn lesen.

const PERSISTENT: PackedStringArray = ["on", "motoricus_ap_given"]
## A97 (Z-01): Motoricus legt den Hebel aus der Entfernung um (4 AE), einmalig 5 AP für den Zaubernden
const MOTORICUS := 29
const MOTORICUS_COST := 4
const MOTORICUS_AP := 5
const BY_HAND := "hand"
const BY_SPELL := "spell"
const TEXT_QUESTION := "Wie wollt Ihr den Hebel umlegen?"
const TEXT_HAND := "Den Hebel von Hand umlegen"
const TEXT_SPELL := "Mit Motoricus aus der Entfernung umlegen"
const TEXT_TOO_LITTLE := "Für Motoricus braucht es hier 4 AE – so viel Kraft hat niemand mehr, der den Zauber beherrscht."
const TEXT_PULLED := "{hero:cast} streckt die Hand nach dem Hebel aus, ohne ihn zu berühren. Wie von unsichtbarer Hand gepackt, ruckt er herum und rastet mit einem dumpfen Klacken ein."

@export var flag: StringName = &""
@export var on := false:
	set(value):
		on = value
		queue_redraw()
## Drehung des Feldmodells je Stellung (0 N, 1 O, 2 S, 3 W; −1 = nicht drehen)
@export_range(-1, 3) var rotation_on := -1
@export_range(-1, 3) var rotation_off := -1
## Kachelnummer der Karte je Stellung (−1 = Kachel nicht ändern)
@export var tile_on := -1
@export var tile_off := -1


## Schon AP für Motoricus an diesem Hebel vergeben
var motoricus_ap_given := false


## A97 (Z-01): Kann jemand Motoricus, fragt das Spiel, wie der Hebel umgelegt wird. Liefert true, wenn er umgelegt
## wurde (von Hand oder per Zauber); ohne Motoricus in der Gruppe sofort true wie im Original
## (Ereignisklassen erst hier geladen, sonst Ladezyklus über die Feldobjekte)
func pull() -> bool:
	if Settings.rules.no_extra_probes or load("res://events/event_engine.gd").spell_casters(MOTORICUS).is_empty():
		return true
	var file: Resource = load("res://events/editor_file.gd").new()
	var lever_flow: Resource = motoricus_flow()
	file.flows[lever_flow.id] = lever_flow
	var runner: RefCounted = load("res://events/event_runner.gd").new(file, lever_flow.id)
	var result: String = await runner.run()
	if result == BY_SPELL and not motoricus_ap_given:
		var caster: Hero = runner.heroes.get("cast")
		if caster != null:
			caster.adventure_points += MOTORICUS_AP
			motoricus_ap_given = true
	return result == BY_HAND or result == BY_SPELL


## Die Frage als kleiner Ablauf für den Ereignisläufer: von Hand → Ende „hand“; Motoricus → genug AE? → Zauber →
## gelungen → Text, Ende „spell“; zu wenig AE bzw. misslungen → zurück zur Frage
func motoricus_flow() -> Resource:
	var t := func(text: String) -> String: return TranslationServer.translate(I18n.t(text))
	var nodes := {
		"start": {"type": "start", "repeat": "always", "next": {"out": "question"}},
		"question": {"type": "text", "text": t.call(TEXT_QUESTION), "next": {"out": "choice"}},
		"choice": {"type": "mc", "options": [
			{"id": "o1", "text": t.call(TEXT_HAND), "requires": null, "unavailable": "hide"},
			{"id": "o2", "text": t.call(TEXT_SPELL), "requires": null, "unavailable": "hide"}],
			"next": {"o1": "by_hand", "o2": "enough"}},
		"enough": {"type": "if", "combine": "and", "conditions": [{"kind": "engine", "name": "spell_castable",
			"args": [str(MOTORICUS), str(MOTORICUS_COST)], "value": true}], "next": {"true": "cast", "false": "too_little"}},
		"too_little": {"type": "text", "text": t.call(TEXT_TOO_LITTLE), "next": {"out": "question"}},
		"cast": {"type": "effect", "target": "party", "ref": null, "stat": "engine", "name": "cast_spell",
			"args": [str(MOTORICUS), str(MOTORICUS_COST)], "next": {"out": "succeeded"}},
		"succeeded": {"type": "if", "combine": "and", "conditions": [{"kind": "engine", "name": "spell_succeeded",
			"args": ["cast"], "value": true}], "next": {"true": "pulled", "false": "question"}},
		"pulled": {"type": "text", "text": t.call(TEXT_PULLED), "next": {"out": "by_spell"}},
		"by_hand": {"type": "end", "result": BY_HAND, "next": {}},
		"by_spell": {"type": "end", "result": BY_SPELL, "next": {}},
	}
	var result: Resource = load("res://events/editor_flow.gd").new()
	result.id = "lever_%d_%d" % [cell.x, cell.y]
	result.title = "Hebel %s" % cell  # NO_TRANSLATE (Editor-Titel)
	for key: String in nodes:
		result.nodes[key] = nodes[key]
	return result


## Grafik der aktuellen Stellung auf der Karte zeigen
func show_state(map: MapLoader) -> void:
	var tile := tile_on if on else tile_off
	if tile >= 0:
		map.change_tile(cell, tile)
	var turn := rotation_on if on else rotation_off
	if turn >= 0:
		map.set_cell_rotation(cell, turn)


func _draw_marker() -> void:
	_draw_letter("H", Color(0.3, 0.9, 0.3) if on else Color(0.9, 0.6, 0.2))
