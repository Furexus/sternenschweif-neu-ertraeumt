class_name EventWorldNodes
extends RefCounted
## Welt- und Gruppenknoten des Ereignisläufers: `set_flag`, `counter`, `effect` (Auswirkungen auf
## Helden, Gruppe, Zeit und Götter), `receive_item`, `remove_item`, `has_item`, `learn_topic`.
## Meldungen der Regeln (Bewusstlosigkeit, Tod, Krankheit …) zeigt der Lauf als Fenster.

## Auswirkungen, die die Gruppe als Ganzes treffen (nicht je Held)
const PARTY_STATS: PackedStringArray = ["money", "minutes", "hours", "god_favor", "engine", "dialog_anger"]
## Bruchzähler einer Waffe: höchstens 20, −99 = unzerbrechlich (KAMPF.md 11.2)
const BREAK_LIMIT := 20
## Kampfknoten `enemies` = "pursuers": der Verfolgerkampf der Reise (A97, T-26, Ereignis `eigen.Verfolger`)
const PURSUER_FIGHT := "pursuers"
const BREAK_UNBREAKABLE := -99
## Zähler `tmp_fight_…` nach jedem Kampf (A128): heile und explodierte Pulverfässer, gefallene und angegriffene Verbündete
const FIGHT_COUNTERS: PackedStringArray = ["powder_left", "powder_burst", "ally_fallen", "ally_provoked"]
## A42: Fenster, wenn ein erhaltener Gegenstand nicht mehr ins Gepäck passt (eigene Texte)


func handlers() -> Dictionary:
	return {"set_flag": _set_flag, "counter": _counter, "effect": _effect, "receive_item": _receive_item,
		"remove_item": _remove_item, "has_item": _has_item, "learn_topic": _learn_topic, "combat": _combat,
		"timer": _timer, "item_effect": _use_item}


func _set_flag(runner: EventRunner, _id: String, node: Dictionary) -> String:
	runner.set_counter(node.get("flag", ""), 1 if node.get("value", true) else 0)
	return "out"


## Zeitgeber `timer` auf `minutes` (Formel) setzen; 0 löscht ihn (Bedingung `timer`)
func _timer(runner: EventRunner, _id: String, node: Dictionary) -> String:
	World.timers.start_timer(StringName(str(node.get("timer", ""))),
		Clock.ticks(EventFormula.evaluate(runner, node.get("minutes", 0)) * 60))
	return "out"


## Der erste verfügbare Held mit dem Gegenstand `item` benutzt ihn (wie im Inventar); „not_found“ ohne
func _use_item(runner: EventRunner, id: String, node: Dictionary) -> String:
	for hero in runner.available_heroes():
		var slot := hero.slot_of(int(node.get("item", -1)))
		if not slot.is_empty():
			runner.heroes[id] = hero
			await GameState.rules.items.use(hero, slot)
			return "out"
	return "not_found"


func _counter(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var counter_name: String = node.get("counter", "")
	# `hero_ref`: Heldenwerte (`le`, `rs` …) der Formel sind die dieses Helden
	var value := EventFormula.evaluate(runner, node.get("value", 0), runner.hero_of(node.get("hero_ref")))
	if node.get("op", "set") == "add":
		value += runner.counter(counter_name)
	if node.get("min") != null:
		value = maxi(value, EventFormula.evaluate(runner, node.min))
	if node.get("max") != null:
		value = mini(value, EventFormula.evaluate(runner, node.max))
	runner.set_counter(counter_name, value)
	return "out"


func _effect(runner: EventRunner, id: String, node: Dictionary) -> String:
	var stat: String = node.get("stat", "")
	var messages: Array[String] = []
	if stat in PARTY_STATS:
		await _party_effect(runner, id, node, stat)
	else:
		var total := 0
		for hero in await _targets(runner, id, node):
			total += _hero_effect(runner, hero, node, stat, messages)
		runner.values[id] = total
	for message in messages:
		await runner.ui.show_text("", message, {}, [], false)
	return "out"


## Wen die Auswirkung trifft: Gruppe, früherer Held, Zufall, Wahl des Spielers, Begleiter
func _targets(runner: EventRunner, id: String, node: Dictionary) -> Array[Hero]:
	var targets: Array[Hero] = []
	match node.get("target", "party"):
		"party":
			targets = runner.available_heroes()
		"ref":
			var hero := runner.hero_of(node.get("ref"))
			if hero != null:
				targets.append(hero)
		"random_one":
			if not runner.available_heroes().is_empty():
				targets.append(GameState.rules.dice.about(I18n.t("Ereignis %s: gewählter Held") % RollLog.event_name(runner.flow)).pick(runner.available_heroes()))
				runner.heroes[id] = targets[0]
		"choose":
			targets = await runner.ui.choose_heroes(I18n.t(EventHeroNodes.TEXT_WHICH_HERO), runner.available_heroes(),
				maxi(int(node.get("choose_max", 1)), 1))
			if not targets.is_empty():
				runner.heroes[id] = targets[0]
				runner.hero_lists[id] = targets
		"companion":
			var hero := EventHeroes.companion(node.get("companion", ""))
			if hero != null:
				targets.append(hero)
	return targets


## Auswirkung auf einen Helden; liefert die tatsächliche Änderung (für `{value:knoten}`)
func _hero_effect(runner: EventRunner, hero: Hero, node: Dictionary, stat: String, messages: Array[String]) -> int:
	var conditions := GameState.rules.conditions
	var amount: Variant = node.get("amount", 0)
	match stat:
		"le":
			var target := EventFormula.apply(runner, amount, hero.life, hero)
			# `limit`: so viele LE bleiben mindestens (BZ2-19, Tierangriff); wer schon darunter ist, verliert nichts
			if node.get("limit") != null and target < hero.life:
				target = maxi(target, mini(int(node.limit), hero.life))
			var change := target - hero.life
			if change < 0:
				conditions.damage(hero, -change, messages)
			elif change > 0:
				conditions.heal(hero, change)
			return absi(change)
		"ae":
			var before := hero.astral_energy
			var change := EventFormula.apply(runner, amount, before, hero) - before
			if node.get("spell_cost", false) and change < 0:
				# wie Zauberkosten: nur Zauberkundige, Magier mit Stab ab Stufe 4 zahlen 2 weniger
				GameState.rules.magic.spend_astral(hero, -change)
				return before - hero.astral_energy
			hero.change_astral(change)
			return absi(hero.astral_energy - before)
		"ap":
			var change := EventFormula.delta(runner, amount, hero)
			if node.get("split") is String and node.split == "up":
				# Kampf-AP: die Summe wird auf ein Vielfaches der Heldenzahl aufgerundet
				var share := float(change) / float(maxi(runner.available_heroes().size(), 1))
				change = ceili(share)
			elif node.get("split", false):
				@warning_ignore("integer_division")
				change /= maxi(runner.available_heroes().size(), 1)
			hero.adventure_points = maxi(hero.adventure_points + change, 0)
			return absi(change)
		"hunger", "thirst":
			var before: int = hero.get(stat)
			hero.set(stat, clampi(EventFormula.apply(runner, amount, before, hero), 0, 100))
			return absi(hero.get(stat) - before)
		"value":
			return _value_effect(runner, hero, node, messages)
		"weapon_break":
			return _weapon_break(runner, hero, node)
		"item_destroy":
			return _item_destroy(hero, node)
		"status_add", "status_remove":
			var chance: Variant = node.get("chance")
			var percent: int = EventFormula.evaluate(runner, chance, hero) if chance != null else 100
			if chance != null and GameState.rules.dice.about(I18n.t("Ereignis %s, %s") % [RollLog.event_name(runner.flow), hero.character_name], percent).between(1, 100) > percent:
				return 0
			if stat == "status_add":
				EventStatus.add(runner, hero, node.get("status", ""))
			else:
				EventStatus.remove(runner, hero, node.get("status", ""))
			return 1
	runner.note("Auswirkung %s hat keinen Handler" % stat)
	return 0


## Gegenstände gehen verloren (G18.4: bis dahin ohne Handler, also ohne Wirkung): `slot` = `left_hand` bzw.
## `right_hand` (der ganze Stapel in der Hand), `backpack` (alle Rucksackplätze, G-Sumpf) oder `random_backpack`
## (ein zufälliger belegter Rucksackplatz, Fähre A10); `chance` = Wahrscheinlichkeit in Prozent (SU-2: 20); erhalten
## bleiben mit `keep_personal` persönliche Gegenstände, mit `keep_quest` questrelevante (A97; beide wählt `random_backpack`
## mit `keep_quest` gar nicht erst) und die Nummern in `keep_items` (SU-2). Liefert die Zahl
## der verlorenen Stücke.
func _item_destroy(hero: Hero, node: Dictionary) -> int:
	var dice := GameState.rules.dice
	if node.get("chance") != null and dice.about(I18n.t("%s verliert einen Gegenstand") % hero.character_name, int(node.chance)).between(1, 100) > int(node.chance):
		return 0
	var slots: Array[String] = []
	match str(node.get("slot", "")):
		"right_hand":
			slots.append(Hero.HANDS[0])
		"left_hand":
			slots.append(Hero.HANDS[1])
		"backpack":
			slots.assign(Hero.BACKPACK_SLOTS)
		"random_backpack":
			var filled: Array = Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool:
				var item := hero.item_at(slot)
				return item != null and not (node.get("keep_quest", false) and (item.personal or LeftItems.is_quest_item(item))))
			if not filled.is_empty():
				slots.append(dice.about(I18n.t("%s: betroffener Rucksackplatz") % hero.character_name).pick(filled))
	var keep: Array = node.get("keep_items", []).map(func(v: Variant) -> int: return int(v))
	var lost := 0
	for slot in slots:
		var item := hero.item_at(slot)
		if item == null or node.get("keep_personal", false) and item.personal or item.item_index in keep:
			continue
		lost += hero.count_at(slot) if item.stackable else 1
		hero.set_slot(slot, null)
	if lost > 0:
		EventBus.inventory_changed.emit(hero)
	return lost


## DSA: Bruchzähler der Waffen eines Helden ändern (`slots`: `all` = auch im Rucksack, `body` = nur am Körper), zwischen 0
## und 20; unzerbrechliche (−99) bleiben (Kobold B3-12: +1). Liefert die Zahl der geänderten Waffen.
func _weapon_break(runner: EventRunner, hero: Hero, node: Dictionary) -> int:
	var change := EventFormula.delta(runner, node.get("amount", 0), hero)
	var slots: Array[String] = Hero.ENGINE_BODY_SLOTS.duplicate()
	if node.get("slots", "all") != "body":
		slots.append_array(Hero.BACKPACK_SLOTS)
	var changed := 0
	for slot in slots:
		var weapon := hero.item_at(slot) as Weapon
		if weapon == null or weapon.break_counter == BREAK_UNBREAKABLE:
			continue
		var own := GameState.rules.items.own(hero, slot) as Weapon
		var before := own.break_counter
		own.break_counter = clampi(before + change, 0, BREAK_LIMIT)
		changed += 1 if own.break_counter != before else 0
	return changed


## Heldenwert ändern: Eigenschaften mit `duration_hours` als Zeitwirkung, sonst dauerhaft
func _value_effect(runner: EventRunner, hero: Hero, node: Dictionary, messages: Array[String]) -> int:
	var value: Dictionary = node.get("value", {})
	var key := str(value.get("id", ""))
	var change := EventFormula.delta(runner, node.get("amount", 0), hero)
	var conditions := GameState.rules.conditions
	if value.get("kind") in ["attribute", "negative"] and EventFormula.ATTRIBUTES.has(key):
		var abbr: String = EventFormula.ATTRIBUTES[key]
		if node.get("duration_hours") != null:
			conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, abbr, change,
				int(node.duration_hours) * Clock.HOUR_SECONDS, messages)
		else:
			conditions.change_attribute_permanent(hero, abbr, change, messages)
		return absi(change)
	if key == "le_max" and change < 0:
		conditions.reduce_max_life(hero, -change)
		return -change
	if key == "ae_max":
		# dauerhaft, die AE folgen nach unten
		hero.max_astral = maxi(hero.max_astral + change, 0)
		hero.astral_energy = mini(hero.astral_energy, hero.max_astral)
		return absi(change)
	if value.get("kind") == "spell":
		var spell := Database.spell_by_number(int(key))
		if spell != null:
			var before := hero.spell_value(spell.spell_name)
			hero.spells[spell.spell_name] = EventFormula.apply(runner, node.get("amount", 0), before, hero)
			return absi(hero.spells[spell.spell_name] - before)
	runner.note("Heldenwert %s ist nicht bekannt" % value)
	return 0


func _party_effect(runner: EventRunner, id: String, node: Dictionary, stat: String) -> void:
	var party := GameState.active()
	match stat:
		"money":
			var after := maxi(EventFormula.apply(runner, node.get("amount", 0), party.money_heller), 0)
			runner.values[id] = absi(after - party.money_heller)
			party.money_heller = after
		"minutes", "hours":
			var units := EventFormula.delta(runner, node.get("amount", 0))
			runner.values[id] = maxi(units, 0)
			var seconds := units * (60 if stat == "minutes" else Clock.HOUR_SECONDS)
			if seconds > 0:
				World.clock.advance(seconds)
		"god_favor":
			var change := EventFormula.delta(runner, node.get("amount", 0))
			var gods: Array = range(1, WorldState.GOD_COUNT + 1) if node.get("god") is String and node.god == "all" else [node.get("god")]
			if node.get("god") is String and node.god == "birth":
				gods = runner.available_heroes().map(func(hero: Hero) -> int: return int(hero.deity))
			for god: Variant in gods:
				if int(god) >= 1 and int(god) <= WorldState.GOD_COUNT:
					GameState.world.change_favour(int(god), change)
		"dialog_anger":
			# Ärger eines Gesprächs (`dialog` = Gesprächs-ID der .dtlk), z. B. „=0“ zurücksetzen
			var key := StringName(str(node.get("dialog", "")))
			var before: int = GameState.world.dialog_anger.get(key, 0)
			var after := maxi(EventFormula.apply(runner, node.get("amount", 0), before), 0)
			if after == 0:
				GameState.world.dialog_anger.erase(key)
			else:
				GameState.world.dialog_anger[key] = after
			runner.values[id] = absi(after - before)
		"engine":
			await EventEngine.effect(runner, node, id)


func _receive_item(runner: EventRunner, id: String, node: Dictionary) -> String:
	var item := Database.item(int(node.get("item", 0)))
	var count := maxi(EventFormula.evaluate(runner, node.get("count", 1)), 1)
	runner.items[id] = item
	runner.counts[id] = count
	if item == null:
		runner.note("Gegenstand %s gibt es nicht" % node.get("item"))
		return "out"
	var receivers: Array[Hero] = runner.available_heroes()
	var slot := str(node.get("slot", ""))
	if node.get("each", false) or not slot.is_empty():
		# jeder verfügbare Held bekommt ihn (auf `slot` angelegt bzw. in den Rucksack); `sex`: nur Helden/Heldinnen
		var first_receiver: Hero = null
		for hero in receivers:
			# divers zählt als Mann und als Frau (G13.1b)
			if node.get("sex", "any") != "any" and not (hero.is_female() if node.sex == "female" else hero.is_male()):
				continue
			if slot.is_empty():
				hero.add_to_backpack(item, count)
			else:
				hero.set_slot(slot, item, count)
			if first_receiver == null:
				first_receiver = hero
		EventBus.item_received.emit(first_receiver, item.item_index)
		return "out"
	var first := runner.hero_of(node.get("hero_ref"))
	if first != null:
		receivers.erase(first)
		receivers.push_front(first)
	# A42 (Forum B-35): Im Original verfällt ohne Meldung, was keiner mehr tragen kann – auch Schlüssel und Dokumente.
	# Modern: ein Fenster zeigt den Rest; die Gruppe kann etwas wegwerfen, Platz schaffen und es nehmen oder es liegen
	# lassen. Questrelevantes bleibt in beiden Fällen am Ort liegen (`LeftItems`)
	var left := await LeftItems.give(runner.ui, receivers, item, count, not Settings.rules.event_items_lost_when_full)
	runner.counts[id] = count - left
	if left > 0:
		# „partial“: nicht alles hatte Platz (unverbunden wie „out“)
		runner.note("%d × %s passen nicht mehr ins Gepäck" % [left, item.item_name])
		return "partial"
	return "out"


func _remove_item(runner: EventRunner, id: String, node: Dictionary) -> String:
	var carriers: Array[Hero] = runner.available_heroes()
	var holder := runner.hero_of(node.get("hero_ref"))
	if holder != null:
		carriers = [holder]
	var to := str(node.get("to", "destroy"))
	var to_id := str(node.get("to_id", ""))
	if node.get("source") == "filter":
		# alles, was auf den Filter passt (`EventItems`), bei allen Helden der Gruppe bzw. beim Helden
		if holder == null and node.get("all_heroes", false):
			carriers.assign(GameState.active().members)
		var totals := {}
		var removed_all := EventItems.remove_filtered(carriers, node.get("filter", {}), to, to_id, totals)
		runner.counts[id] = removed_all
		runner.values[id] = totals.get("value", 0)
		return "out" if removed_all > 0 else "not_found"
	var query: Dictionary = node.get("query", {})
	var wanted: Variant = node.get("count", 1)
	var removed := 0
	for term: Dictionary in query.get("terms", []):
		if not term.has("item"):
			runner.note("Gegenstandsgruppe %s gibt es hier nicht" % term)
			continue
		var limit := 1 << 30 if wanted is String and wanted == "all" else EventFormula.evaluate(runner, wanted, holder)
		for hero in carriers:
			while removed < limit:
				var slot := hero.slot_of(int(term.item))
				if slot.is_empty():
					break
				runner.items[id] = hero.remove_one(slot)
				runner.heroes[id] = hero
				removed += 1
				if to != "destroy":
					EventItems.put(to, to_id, hero, runner.items[id], 1)
		if removed > 0 and query.get("op", "any") == "any":
			break
	runner.counts[id] = removed
	return "out" if removed > 0 else "not_found"


func _has_item(runner: EventRunner, id: String, node: Dictionary) -> String:
	var query: Dictionary = node.get("query", {})
	for term: Dictionary in query.get("terms", []):
		for hero in runner.available_heroes():
			var slot := _slot_matching(hero, term)
			if not slot.is_empty():
				runner.items[id] = hero.item_at(slot)
				runner.heroes[id] = hero
				break
	var carriers := runner.available_heroes()
	var all: bool = query.get("op", "any") == "all"
	for term: Dictionary in query.get("terms", []):
		var found := EventConditions.count_items(carriers, term) >= int(term.get("count", 1))
		if found != all:
			return "true" if found else "false"
	return "true" if all else "false"


## Erster Platz von `hero` mit einem Gegenstand, der zum Abfrageteil passt ("" = keiner)
func _slot_matching(hero: Hero, term: Dictionary) -> String:
	for slot: String in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot)
		if item != null and EventConditions.item_matches(item, term):
			return slot
	return ""


## Kampf des Originals (`enemies` = Nummer in FIGHT.LST, Sonderkämpfe 1171/1173 mit ihrer Szene) mit seiner Kampfszene; weiter über „won“,
## „fled“ oder „lost“. Ohne Szene (Pipeline, Prüflauf ohne Hauptszene) gilt er als gewonnen. Flucht
## verbieten (`can_flee`) und Initiative (`fight_param`) gibt der Knoten weiter. Kampf 171 ist der dynamische Kampf
## (`DynamicFight`: Brett aus der Dungeonkarte, Gegner aus `groups`); kommt keine Gruppe zustande, Ausgang „none“ (kein
## Kampf). Die Sonderkämpfe 1171 (Drache) und 1173 (Feuerdämon) haben eigene Szenen (G11.10, `FightScene.special`).
func _combat(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var number := int(node.get("enemies", -1))
	# A97 (T-26): der Verfolgerkampf, den die Reise für diese Begegnung ausgewürfelt hat
	if str(node.get("enemies", "")) == PURSUER_FIGHT:
		number = GameState.world.flag(TravelUnderway.PURSUER_FIGHT_FLAG)
	if GameContent.active().special_fights.has(number) and SceneRouter.fight_scene(number).is_empty():
		runner.note("Sonderkampf %d ohne Kampfszene (tools/BuildFightAssets.tscn), gilt als gewonnen" % number)
		return "won"
	var extra := {"fight_param": int(node.get("fight_param", 0)), "can_flee": node.get("can_flee", true),
		"tactics": node.get("tactics", false)}
	# Beute und Geld aus dem Ereignis (Kampf 171), zusätzlich zu dem der Kampfszene
	if node.get("loot"):
		extra["loot"] = node.loot
	if node.get("money"):
		extra["money"] = int(node.money)
	# Gegner der Szene austauschen (A97, Vampir Praiodan): MONSTER-Nummern, die übrigen Gegner fallen weg
	if node.get("replace_enemies"):
		extra["replace_enemies"] = node.replace_enemies
	# Verbündete, die an der Seite der Helden kämpfen (A121, die Krieger aus Ansvell): MONSTER-Nummern
	if node.get("allies"):
		extra["allies"] = node.allies
		# angekettet (A128): sie stehen am Rand und tun nichts, bis ein Held sie angreift
		extra["allies_chained"] = node.get("allies_chained", false)
	# Feste Dekoration des Ereignisses (A128): [[Name, x, y], …], z. B. Pulverfässer; nur mit „Neue Dekorationen“
	if node.get("decor_place"):
		extra["decor_place"] = node.decor_place
	# Dynamischer Kampf (171): Gruppen mit Chance würfeln (einzeln, gleiche Wurfkennung = ein Wurf); keine = kein Kampf
	if number == EventCatalog.RANDOM_FIGHT:
		var groups := DynamicFight.roll_groups(node.get("groups", []),
			func(count: Variant) -> int: return EventFormula.evaluate(runner, count), GameState.rules.dice)
		if groups.is_empty():
			return "none"
		extra["groups"] = groups
		# A97 (Vampir Praiodan): außerhalb eines Dungeons auf dem Brett des Kampfs `outside_fight`, dessen Gegner durch
		# die der Gruppen ersetzt werden
		if node.get("outside_fight") and not DynamicFight.available_here():
			number = int(node.outside_fight)
			var monsters: Array[int] = []
			for group: Dictionary in groups:
				for i in int(group.count):
					monsters.append(int(group.monster))
			extra.erase("groups")
			extra["replace_enemies"] = monsters
	# Gegnerzahl (Formel `enemy_count`): nur die ersten so vielen Gegner der Liste; leer = alle
	var limit := EventFormula.evaluate(runner, node.get("enemy_count")) if node.get("enemy_count") else 0
	# `solo_ref`: nur dieser Held kämpft (Waldschrat, Baron), die übrigen stehen abseits
	if node.get("solo_ref") != null:
		runner.ui.solo = runner.hero_of(node.solo_ref)
	# Speichern im Kampf (29.11.2026): wo das Ereignis danach weiterläuft; nicht fortsetzbar = im Kampf nicht speichern
	var continuation := runner.continuation(_id)
	extra["continuation"] = continuation
	extra["saveable"] = not continuation.is_empty()
	# Initiative der ersten Runde (`fight_param`: 1 Gegner, 2 Helden zuerst, 3 dazu Gegner AT −2, 4 Hinterhalt der Helden mit AT +2,
	# 5 gereizte Gegner mit AT +2), Flucht verboten (`can_flee`), Aufstellung mit Kriegskunst (`tactics`)
	FightScreen.outcome = {}
	var port: String = await runner.ui.fight(number, limit, extra)
	store_outcome(runner)
	# Die Kampfart (`game_next_fight_mode`) gilt nur für diesen Kampf – auch ohne Kampfszene zurücksetzen
	if GameState.world.flag(&"game_next_fight_mode") != 0:
		GameState.world.set_flag(&"game_next_fight_mode", 0)
	if port.is_empty():
		runner.note("Kampf %d ohne Kampfszene, gilt als gewonnen" % number)
		return "won"
	# Unbemerkt (Visibili): Ausgang `unseen`, sonst `fled` (`EventRunner.FALLBACK`)
	return port


## Was der Kampf hinterlassen hat, als Zähler `tmp_fight_…` für die folgenden Knoten (`FightScreen.outcome`); auch nach einem
## geladenen Kampf (`EventRunner.resume`)
static func store_outcome(runner: EventRunner) -> void:
	for key: String in FIGHT_COUNTERS:
		runner.set_counter("tmp_fight_" + key, int(FightScreen.outcome.get(key, 0)))


func _learn_topic(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	var topic := StringName(node.get("topic", ""))
	if node.get("value", true):
		GameState.world.known_topics[topic] = true
	else:
		GameState.world.known_topics.erase(topic)
	return "out"
