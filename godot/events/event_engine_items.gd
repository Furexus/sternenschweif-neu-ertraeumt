class_name EventEngineItems
extends RefCounted
## Engine-Funktion rund um Gegenstände (G6.3, über `EventEngine`; `docs/regeln/ENGINE_FUNKTIONEN.md`): `shoe_wear` (ein
## Verschleißwurf der Schuhe nach der Reiseregel, A77). Bleibt nach Nutzerentscheidung (03.11.2026) eine Engine-Funktion,
## weil sie nur die Reiseregel aufruft.

const EFFECTS: PackedStringArray = ["shoe_wear", "confiscate_gear"]
## `confiscate_gear`: Plätze, auf denen Kleidung bleiben darf, und der höchste Rüstungsschutz, der noch als Kleidung gilt
## (Hemd, Robe, Mantel 0–1; Hose 0; Schuhe und Stiefel 0)
const CLOTHING_SLOTS := {"09_TorsoSlot": 1, "05_LegsSlot": 0, "13_FootSlot": 0}
const QUERIES: PackedStringArray = []


static func effect(runner: EventRunner, name: String, args: Array, _hero: Hero) -> void:
	match name:
		"shoe_wear":
			# A77: ein Verschleißwurf der Schuhe, ohne Barfußschaden
			var messages: Array[String] = []
			var barefoot := not args.is_empty() and str(args[0]).is_valid_int() and int(str(args[0])) != 0
			GameState.rules.travel.footwear(GameState.active().members, barefoot, messages)
			for text in messages:
				await runner.ui.show_text("", text, {}, [], false)
		"confiscate_gear":
			# Eolan nach dem Verrat (A37 modern, eigener Inhalt): jeder Held der Gruppe verliert alles außer seiner Kleidung
			for hero in GameState.active_heroes():
				strip(hero)


static func query(_runner: EventRunner, _name: String, _args: Array) -> bool:
	return false


## Alles Gepäck und alle angelegten Gegenstände weg, nur die Kleidung bleibt (`CLOTHING_SLOTS`)
static func strip(hero: Hero) -> void:
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) != null:
			hero.set_slot(slot_name, null)
	for slot_name in Hero.BODY_SLOTS:
		var item := hero.item_at(slot_name)
		if item != null and not is_clothing(slot_name, item):
			hero.set_slot(slot_name, null)


static func is_clothing(slot_name: String, item: Item) -> bool:
	return slot_name in CLOTHING_SLOTS and item is Armour and (item as Armour).protection <= int(CLOTHING_SLOTS[slot_name])
