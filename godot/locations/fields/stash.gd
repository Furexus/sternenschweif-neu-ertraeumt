@tool
class_name Stash
extends FieldObject
## Behälter als Feldobjekt (G5.3): Regal, Schrank, Leiche, Truhe mit Beutesatz (Original SPOIL.DAT). Der Inhalt
## steht im Inspector (`contents`). Meist öffnet ihn ein Ereignis mit Fragen oder Proben: dessen Knoten `loot`
## nennt den Vorrat (`stock`) und nimmt den Inhalt von hier. Ohne solches Ereignis (`trigger_only` aus) öffnet ihn
## der Blick darauf. Rest und Zustand hält der Ortszustand (`PERSISTENT`). Die Originalbehälter schreibt
## `tools/feldobjekte_godot.py` in die Kartenszenen.

const PERSISTENT: PackedStringArray = ["contents", "taken"]

## Name des Vorrats (Knoten `loot` der Ereignisse, z. B. „spoil_36“)
@export var stock := ""
@export var contents: Array[ItemStack] = []:
	set(value):
		contents = value
		queue_redraw()
## Nur ein Ereignis öffnet den Behälter (Knoten `loot`), nicht der Blick allein
@export var trigger_only := true

## Etwas wurde schon herausgenommen (`stock_taken_any`)
var taken := false


func _draw_marker() -> void:
	_draw_letter("B", Color(0.85, 0.6, 0.3) if not contents.is_empty() else Color(0.5, 0.5, 0.5))


## Der Gegenstand eines Vorratseintrags (`WorldState.stocks`) mit seinem gespeicherten Zustand (`state`, F94)
static func stock_item(entry: Dictionary) -> Item:
	var item := Database.item(int(entry.item))
	if item == null or not entry.has("state"):
		return item
	var copy := item.duplicate(true) as Item
	SaveCodec.decode_into(copy, entry.state)
	return copy


## Vorratseinträge, die ein Ereignis auf einer anderen Karte für diesen Behälter abgelegt hat (Gefangennahme in den
## Blutzinnen: Ebene 2 legt die übrige Ausrüstung in die Truhe auf Ebene 3), in den Behälter übernehmen (F94)
func take_pending() -> void:
	var key := StringName(stock)
	var stocks := GameState.world.stocks
	if key.is_empty() or not stocks.has(key) or (stocks[key].get("items", []) as Array).is_empty():
		return
	var merged_contents: Array[ItemStack] = contents.duplicate()
	for entry: Dictionary in stocks[key].items:
		var item := stock_item(entry)
		if item == null:
			continue
		var merged := false
		for stack in merged_contents:
			if item.stackable and not entry.has("state") and stack != null and stack.item != null \
					and stack.item.item_index == item.item_index:
				stack.count += int(entry.count)
				merged = true
				break
		if not merged:
			merged_contents.append(ItemStack.of(item, int(entry.count)))
	contents = merged_contents
	stocks.erase(key)
