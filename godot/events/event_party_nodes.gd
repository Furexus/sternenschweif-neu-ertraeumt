class_name EventPartyNodes
extends RefCounted
## Gruppen- und Gebäudeknoten des Ereignisläufers (G6.3): `item_handover` (ein Held gibt einen Gegenstand
## her), `party` (ein Held verlässt die Gruppe, ein NPC-Begleiter tritt bei oder geht: `join`, `leave`), `shop`
## (Laden betreten, das Ereignis wartet, bis die Gruppe wieder draußen ist), `hero_screen` (Heldenansicht öffnen, mit
## Rückfrage, ob alles erledigt ist).

const TEXT_WHICH_ITEM := "Welchen Gegenstand?"
## Art eines eigenen Ladens (Knoten `shop` mit `custom`)
const SHOP_KINDS := {"weapons": ShopData.Kind.WEAPONS, "herbs": ShopData.Kind.HERBS, "general": ShopData.Kind.GENERAL}
const CUSTOM_SHOP_BASE := 900
const FENCES := {"goods": ShopData.Fence.GOODS, "weapons": ShopData.Fence.WEAPONS, "food": ShopData.Fence.FOOD}
## Rückfrage nach der Heldenansicht (eigener Text, Vorgabe des Knotens)
const TEXT_HERO_SCREEN_DONE := "Habt Ihr alles erledigt? Danach geht es weiter."
const TEXT_HERO_SCREEN_YES := "Ja, weiter"
const TEXT_HERO_SCREEN_NO := "Nein, zurück zur Heldenansicht"


func handlers() -> Dictionary:
	return {"item_handover": _give_item, "party": _party, "shop": _shop, "hero_screen": _hero_screen,
		"identify_item": _identify_item}


## Gegenstände untersuchen lassen (Akademie Lowangen LOW49): `mode` choose (der Spieler wählt Held und
## Gegenstand), ref (Gegenstand aus Knoten `ref`, z. B. „Item geben“), hero (alles des Helden aus `ref`), party (alles
## aller verfügbaren Helden). Wie ein sicher gelungener Analüs; Magisches gilt danach als erkannt. Der Befund steht im
## Platzhalter {identify_result}. Ausgänge „out“, „cancelled“ (nichts gewählt).
func _identify_item(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var found: Array = []   # [Held, Platz]
	match node.get("mode", "choose"):
		"ref":
			var hero := runner.hero_of(node.get("ref"))
			var item: Item = runner.items.get(node.get("ref"))
			if hero != null and item != null:
				var slot := hero.slot_of(item.item_index)
				found.append([hero, slot])
		"hero", "party":
			var heroes: Array[Hero] = runner.available_heroes()
			if node.get("mode") == "hero":
				heroes = [runner.hero_of(node.get("ref"))] if runner.hero_of(node.get("ref")) != null else []
			for hero in heroes:
				for slot: String in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
					if hero.item_at(slot) != null:
						found.append([hero, slot])
		_:
			var chosen := await runner.ui.choose_heroes(I18n.t(EventHeroNodes.TEXT_WHICH_HERO), runner.available_heroes(), 1)
			if chosen.is_empty():
				return "cancelled"
			var slots: Array = (Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS).filter(func(slot: String) -> bool:
				return chosen[0].item_at(slot) != null)
			if slots.is_empty():
				return "cancelled"
			var index: int = await runner.ui.show_text(I18n.t(TEXT_WHICH_ITEM), "", {}, slots.map(func(slot: String) -> Dictionary:
				return {"text": chosen[0].item_at(slot).item_name}), true)
			if index < 0:
				return "cancelled"
			found.append([chosen[0], slots[index]])
	if found.is_empty():
		return "cancelled"
	var lines := PackedStringArray()
	for entry: Array in found:
		var hero: Hero = entry[0]
		var item := hero.item_at(entry[1])
		if item == null:
			continue
		if item.magic and not item.magic_known:
			GameState.rules.items.own(hero, entry[1]).magic_known = true
		if MagicDSA2.reveals_effect(item, MagicDSA2.IDENTIFY_POINTS):
			GameState.rules.items.own(hero, entry[1]).effect_known = true
		var finding := GameState.rules.magic.identify(item)
		lines.append(finding if found.size() == 1 else "%s: %s" % [item.item_name, finding])
	runner.identify_result = "\n".join(lines)
	return "out"


## Heldenansicht öffnen (Held aus `ref`, sonst der erste verfügbare) und warten, bis sie zu ist; mit `confirm` (Vorgabe)
## danach die Rückfrage „alles erledigt?“, bei Nein wieder die Heldenansicht (A78 Riesenbremsen, LOW48 Geiseln)
func _hero_screen(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var hero := runner.hero_of(node.get("ref"))
	if hero == null:
		var heroes := runner.available_heroes()
		if heroes.is_empty():
			return "out"
		hero = heroes[0]
	while true:
		await runner.ui.hero_screen(hero)
		if not node.get("confirm", true):
			break
		var text: String = node.get("confirm_text", "") if node.get("confirm_text") is String else ""
		var answer := await runner.ui.show_text("", text if not text.is_empty() else I18n.t(TEXT_HERO_SCREEN_DONE), {},
			[{"text": I18n.t(TEXT_HERO_SCREEN_YES)}, {"text": I18n.t(TEXT_HERO_SCREEN_NO)}], false)
		if answer != 1:
			break
	return "out"


## Held (fest oder gewählt) und Gegenstand wählen; passt er auf `accept` (null = jeder), „accepted“,
## sonst „rejected“; `consume` bzw. `consume_rejected` nehmen ihn weg. Liefert Held und Gegenstand.
func _give_item(runner: EventRunner, id: String, node: Dictionary) -> String:
	var hero := runner.hero_of(node.get("hero_ref"))
	if hero == null:
		var chosen := await runner.ui.choose_heroes(I18n.t(EventHeroNodes.TEXT_WHICH_HERO), runner.available_heroes(), 1)
		if chosen.is_empty():
			return "cancelled"
		hero = chosen[0]
	var slots: Array[String] = []
	for slot: String in hero.body.keys() + hero.backpack.keys():
		if hero.item_at(slot) != null:
			slots.append(slot)
	if slots.is_empty():
		return "cancelled"
	var options: Array = slots.map(func(slot_name: String) -> Dictionary: return {"text": hero.item_at(slot_name).item_name})
	var index: int = await runner.ui.show_text(I18n.t(TEXT_WHICH_ITEM), "", {}, options, true)
	if index < 0:
		return "cancelled"
	var slot := slots[index]
	var item := hero.item_at(slot)
	runner.heroes[id] = hero
	runner.items[id] = item
	runner.last_given = item
	var accepted := true
	var accept: Variant = node.get("accept")
	if accept is Dictionary:
		accepted = (accept as Dictionary).get("terms", []).any(func(term: Dictionary) -> bool:
			return term.get("item", -1) == item.item_index)
	if node.get("consume" if accepted else "consume_rejected", false):
		hero.remove_one(slot)
	return "accepted" if accepted else "rejected"


func _party(runner: EventRunner, _id: String, node: Dictionary) -> String:
	match node.get("action", ""):
		"mark":
			# Merkmal der aktiven Gruppe setzen bzw. löschen (`key`, `value`)
			var key := StringName(str(node.get("key", "")))
			if node.get("value", true):
				GameState.active().marks[key] = true
			else:
				GameState.active().marks.erase(key)
		"hero_leave":
			var hero := runner.hero_of(node.get("ref"))
			if hero != null:
				var party := GameState.active()
				if node.get("take_money", false) and party.members.size() > 1:
					# nimmt seinen Anteil der Gruppenkasse mit
					@warning_ignore("integer_division")
					party.money_heller -= party.money_heller / party.members.size()
				if hero == GameState.guest:
					GameState.leave_npc()
				else:
					GameState.remove_hero(hero)
		"hero_away":
			# vorübergehend weg: in den Heldenpool an Platz 99, der Name bleibt für Texte und die Rückkehr
			var hero := runner.hero_of(node.get("ref"))
			var key := StringName(str(node.get("key", "")))
			if hero != null and hero != GameState.guest:
				GameState.dismiss_hero(hero, GameState.AWAY_PLACE)
				GameState.world.away_heroes[key] = hero.character_name
		"hero_return":
			_return_heroes(runner, str(node.get("key", "")))
		"join":
			var npc_id := EventHeroes.COMPANIONS.find(str(node.get("npc", "")))
			if npc_id <= 0 or await EventHeroes.join_companion(npc_id, runner.ui) == null:
				runner.note("NPC %s nicht aufgenommen (nicht exportiert oder der bisherige Begleiter blieb)" % node.get("npc"))
		"leave":
			# `npc: any`: der Begleiter, wer es auch ist, außer denen in `except`
			var leaving := GameState.guest if node.get("npc") == "any" else EventHeroes.companion(str(node.get("npc", "")))
			if leaving != null and leaving == GameState.guest and leaving.group == GameState.active_group + 1 \
					and not EventHeroes.companion_id(leaving) in node.get("except", []):
				GameState.leave_npc()
		_:
			runner.note("Gruppenaktion %s (%s) ist nicht bekannt" % [node.get("action"), node.get("npc")])
	return "out"


## Vorübergehend fortgegangene Helden zurück: je Kennung (leer = alle) den Helden dieses Namens aus dem Heldenpool
## in die aktive Gruppe, sofern dort Platz ist (sonst bleibt er weg); der Name wird danach gelöscht
func _return_heroes(runner: EventRunner, key: String) -> void:
	var away := GameState.world.away_heroes
	for name: StringName in away.keys():
		if not key.is_empty() and name != StringName(key):
			continue
		var waiting := GameState.pool_heroes(GameState.AWAY_PLACE).filter(func(hero: Hero) -> bool:
			return hero.character_name == away[name])
		if waiting.is_empty() or not GameState.admit_hero(waiting[0], GameState.active_group):
			runner.note("%s kommt nicht zurück (nicht im Heldenpool oder Gruppe voll)" % away[name])
		away.erase(name)


## Laden betreten und warten, bis die Gruppe wieder draußen ist: `shop` = „SHOPn“ (SHOP.DAT) oder „custom“ (eigener Laden:
## `kind` weapons/herbs/general, `threshold` Sortimentsschwelle, `markup`/`food_markup` Aufschlag in Prozent, `number`, `limit`
## Höchstzahl Rucksackplätze je Besuch; die
## Sonderläden in Lowangen, LW20) oder „market:<Stadt>:<Stand>“ (Marktstand). Ausgang „bought“, wenn die Gruppe dort Geld ausgegeben hat (Rückfall „out“); die
## Ausgabe in Heller ist der Wert des Knotens.
## Laden mit Vorzügen aus dem Ereignis (A97, Gerlanje): `extra_items` zusätzliche Waren (Nummern), `discount` Nachlass in
## Prozent, `prices` feste Preise in Heller je Nummer. Eine Kopie, die Ladendaten bleiben unverändert.
static func _shop_bonus(data: ShopData, node: Dictionary) -> ShopData:
	if data == null:
		return null
	var bonus: ShopData = data.duplicate()
	bonus.extra_items = data.extra_items.duplicate()
	# was `duplicate` nicht mitnimmt (keine Exporte): Sonderladen, Grenze, Hehler
	bonus.special = data.special
	bonus.basket_limit = data.basket_limit
	bonus.fence = data.fence
	bonus.fence_food_price = data.fence_food_price
	for number: Variant in node.get("extra_items", []):
		var item := Database.item(int(number))
		if item != null and item not in bonus.extra_items:
			bonus.extra_items.append(item)
	bonus.discount_percent = int(node.get("discount", 0))
	var prices: Dictionary = node.get("prices", {})
	for number: Variant in prices:
		bonus.fixed_prices[int(number)] = int(prices[number])
	return bonus


func _shop(runner: EventRunner, id: String, node: Dictionary) -> String:
	var shop := str(node.get("shop", ""))
	var screen := EventLocation.building_screen()
	var data: BuildingData = null
	if shop == "custom":
		var custom := ShopData.new()
		custom.kind = SHOP_KINDS.get(str(node.get("kind", "general")), ShopData.Kind.GENERAL)
		custom.assortment_threshold = int(node.get("threshold", 0))
		custom.markup_percent = int(node.get("markup", 0))
		custom.food_markup_percent = int(node.get("food_markup", 0))
		custom.special = true
		custom.basket_limit = int(node.get("limit", 0))
		# A97 (T-08): Hehler „goods“/„weapons“/„food“ (`ShopData.Fence`), der Essenshändler mit `food_price` (Heller)
		custom.fence = FENCES.get(str(node.get("fence", "")), ShopData.Fence.NONE)
		custom.fence_food_price = int(node.get("food_price", 0))
		# eigene Nummer (Hausverbot, Händlerärger je Laden); die Sonderläden 1–3 von Lowangen als 901–903
		custom.index = CUSTOM_SHOP_BASE + int(node.get("number", 0))
		data = custom
	elif shop.begins_with("SHOP") and shop.substr(4).is_valid_int():
		data = Database.building("shop", shop.substr(4).to_int())
	elif shop.begins_with("market:") and shop.get_slice_count(":") == 3:
		# Marktstand wie `BuildingEntrance.building_data`: Stadt (KVIRASIM/GASHOK bzw. 1/2), Stand 1–3 = Waffen, Kräuter, Gemischtes
		var town := shop.get_slice(":", 1).to_upper()
		var market: int = BuildingEntrance.Market.get(town, town.to_int())
		var stand := clampi(shop.get_slice(":", 2).to_int(), 1, 3)
		data = GameState.rules.trade.market_stall(market, stand - 1, stand as ShopData.Kind)
	else:
		runner.note("Laden %s unbekannt (SHOPn, custom oder market:<Stadt>:<Stand>)" % shop)
		return "out"
	if screen == null or data == null:
		runner.note("Laden %s: kein Gebäudebildschirm bzw. keine Daten" % shop)
		return "out"
	if node.has("extra_items") or node.has("discount") or node.has("prices"):
		data = _shop_bonus(data as ShopData, node)
	var money := GameState.active().money_heller
	if await screen.enter(BuildingEntrance.Type.SHOP, data) and screen.visible:
		await screen.left
	var spent := maxi(money - GameState.active().money_heller, 0)
	runner.values[id] = spent
	return "bought" if spent > 0 else "out"
