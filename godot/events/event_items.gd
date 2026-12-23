class_name EventItems
extends RefCounted
## Gegenstände im Ereignisläufer: Inhalt von Truhen und Vorräten (`Chest`, `Stash` bzw. `WorldState.stocks`) und das
## Abnehmen nach Filter (`remove_item` mit `source: filter`, README „Item entfernen“) samt Ziel: vernichten, in den
## Rucksack, in einen Vorrat oder eine Truhe.
##
## Filter `{magic: any|magic|nonmagic, kinds: [food, armour, weapon, consumable, other], slots: all|body|backpack|hands,
## keep_slots: [Platz], keep_slots_female: [Platz], except_items: [Nummer], keep_first_weapon: bool, keep_personal: bool,
## chance_after_first: Prozent}`; leere Angaben schränken nicht ein. `keep_first_weapon`: jeder Held behält seine erste Waffe
## und die passende Munition (Magistrat: Pfeile zum Bogen, Bolzen zur Armbrust). `keep_personal`: persönliche
## Gegenstände bleiben. `chance_after_first` > 0: das erste passende Stück der ganzen Gruppe geht immer, jedes weitere nur mit
## W100 ≤ Prozent, je Platz ein Stück (Waffenabnahme der Lowanger Garde).

const KINDS: PackedStringArray = ["food", "armour", "weapon", "consumable", "other"]
## Was die Orks vor Lowangen nehmen (P7/P9, `G-Orks`): alles Nichtmagische außer Hose und Schuhen, Heldinnen auch das Hemd
const ORC_LOOT := {"magic": "nonmagic", "keep_slots": ["05_LegsSlot", "13_FootSlot"], "keep_slots_female": ["09_TorsoSlot"]}
## Munition, die zur behaltenen Waffe gehört: Pfeile (10) zu den Bögen, Bolzen (13) zu den Armbrüsten
const AMMUNITION := {10: [9, 19, 256, 317], 13: [12, 257]}


## Je Held eine Zeile „Name: Gegenstand, Gegenstand …“ mit allem, was `filter` träfe (Warnung vor dem Orklager, A77);
## Helden ohne solche Gegenstände fehlen, "" = niemand
static func matching_list(heroes: Array[Hero], filter: Dictionary) -> String:
	var lines: PackedStringArray = []
	for hero in heroes:
		var names: PackedStringArray = []
		for slot in _slots(filter.get("slots", "all")):
			var item := hero.item_at(slot)
			if item != null and matches(hero, slot, item, filter):
				var count := hero.count_at(slot)
				names.append(item.item_name if count <= 1 else "%d × %s" % [count, item.item_name])
		if not names.is_empty():
			lines.append("%s: %s" % [hero.character_name, ", ".join(names)])
	return "\n".join(lines)


## Liegt der Gegenstand in der Truhe (`kind: chest`, `id` = Nummer) bzw. im Vorrat (`stock`, `id` = Vorrat)?
static func container_has(kind: String, id: String, item_index: int) -> bool:
	var contents: Variant = _contents(kind, id)
	if contents != null:
		return (contents as Array).any(func(stack: ItemStack) -> bool:
			return stack != null and stack.item != null and stack.item.item_index == item_index and stack.count > 0)
	var entry: Dictionary = GameState.world.stocks.get(StringName(id), {})
	return (entry.get("items", []) as Array).any(func(item: Dictionary) -> bool: return int(item.item) == item_index)


## `count` Stück ablegen: `to` destroy (weg), backpack (in den Rucksack von `hero`; false, wenn kein Platz), stock bzw.
## chest (`id`)
static func put(to: String, id: String, hero: Hero, item: Item, count: int) -> bool:
	match to:
		"backpack":
			return hero != null and hero.add_to_backpack(item, count)
		"stock", "chest":
			var holder := _holder(to, id)
			if holder != null:
				var contents: Array[ItemStack] = holder.contents.duplicate()
				for stack in contents:
					if stack != null and stack.item != null and stack.item.item_index == item.item_index and item.stackable:
						stack.count += count
						holder.contents = contents
						return true
				var stack := ItemStack.new()
				stack.item = item
				stack.count = count
				contents.append(stack)
				holder.contents = contents
				return true
			if to == "chest":
				return false
			var stocks := GameState.world.stocks
			var key := StringName(id)
			if not stocks.has(key):
				stocks[key] = {"items": [], "taken": false}
			var entry := {"item": item.item_index, "count": count}
			# Zustand des Stücks (zerbrochen, Ladungen …) mitnehmen, falls der Behälter auf einer anderen Karte liegt (F94)
			var state := SaveCodec.encode_object(item)
			if not state.is_empty():
				entry["state"] = state
			(stocks[key].items as Array).append(entry)
	return true


## Alles, was auf `filter` passt, den `heroes` abnehmen und nach `to`/`id` legen; liefert die Zahl der Stücke. In
## `totals["value"]` steht danach der Wert in Hellern (Preis je Stück; der Ereignisknoten liefert ihn weiter)
static func remove_filtered(heroes: Array[Hero], filter: Dictionary, to: String, id: String, totals := {}) -> int:
	var removed := 0
	var value := 0
	var chance := int(filter.get("chance_after_first", 0))
	var first_taken := false
	for hero in heroes:
		var kept := _kept_weapon(hero) if filter.get("keep_first_weapon", false) else ""
		for slot in _slots(filter.get("slots", "all")):
			var item := hero.item_at(slot)
			if item == null or not matches(hero, slot, item, filter) or slot == kept or _ammunition_for(hero, kept, item):
				continue
			var count := hero.count_at(slot) if item.stackable else 1
			if chance > 0:
				# W100 wird für jedes Stück gewürfelt; das erste geht immer, und zwar je Platz eines
				if GameState.rules.dice.about(I18n.t("%s verliert %s") % [hero.character_name, item.item_name], chance).roll(100) > chance and first_taken:
					continue
				first_taken = true
				count = 1
			value += item.price * int(item.price_unit) * maxi(count, 1)
			if to == "backpack":
				if slot in Hero.BACKPACK_SLOTS or not hero.add_to_backpack(item, maxi(count, 1)):
					continue
				hero.set_slot(slot, null)
			else:
				hero.set_slot(slot, null)
				put(to, id, hero, item, maxi(count, 1))
			removed += maxi(count, 1)
	totals["value"] = value
	return removed


## Platz der ersten Waffe (keine Munition) des Helden, "" = keine
static func _kept_weapon(hero: Hero) -> String:
	for slot in _slots("all"):
		var item := hero.item_at(slot)
		if item is Weapon and not AMMUNITION.has(item.item_index):
			return slot
	return ""


## Ist `item` die Munition zur behaltenen Waffe auf `kept`?
static func _ammunition_for(hero: Hero, kept: String, item: Item) -> bool:
	return not kept.is_empty() and AMMUNITION.has(item.item_index) \
		and hero.item_at(kept).item_index in AMMUNITION[item.item_index]


## Passt der Gegenstand auf `slot` von `hero` zum Filter?
static func matches(hero: Hero, slot: String, item: Item, filter: Dictionary) -> bool:
	match filter.get("magic", "any"):
		"magic":
			if not item.magic:
				return false
		"nonmagic":
			if item.magic:
				return false
	var kinds: Array = filter.get("kinds", [])
	if not kinds.is_empty() and not kind_of(item) in kinds:
		return false
	if item.personal and filter.get("keep_personal", false):
		return false
	if slot in filter.get("keep_slots", []):
		return false
	if hero.is_female() and slot in filter.get("keep_slots_female", []):
		return false
	return not item.item_index in filter.get("except_items", []).map(func(v: Variant) -> int: return int(v))


## Art eines Gegenstands für den Filter: Nahrung, Rüstung, Waffe, Gift/Kraut/Trank (auch Magisches zählt nicht dazu)
static func kind_of(item: Item) -> String:
	if item is Food:
		return "food"
	if item is Armour:
		return "armour"
	if item is Weapon:
		return "weapon"
	if item is Consumable:
		return "consumable"
	return "other"


static func _slots(which: String) -> Array[String]:
	match which:
		"body":
			return Hero.ENGINE_BODY_SLOTS.duplicate()
		"backpack":
			return Hero.BACKPACK_SLOTS.duplicate()
		"hands":
			return Hero.HANDS.duplicate()
	var all: Array[String] = Hero.ENGINE_BODY_SLOTS.duplicate()
	all.append_array(Hero.BACKPACK_SLOTS)
	return all


## Truhe bzw. Behälter auf der geladenen Karte (null = keiner)
static func _holder(kind: String, id: String) -> Node:
	var map := EventLocation.map()
	if map == null:
		return null
	if kind == "chest":
		return map.chest_numbered(int(id))
	return map.stash_named(id)


static func _contents(kind: String, id: String) -> Variant:
	var holder := _holder(kind, id)
	return holder.contents if holder != null else null
