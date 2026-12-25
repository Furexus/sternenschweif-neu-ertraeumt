class_name EventEngine
extends RefCounted
## Engine-Funktionen der Editor-Dateien (README „Engine-Funktionen (DSA)“): Routinen des Originals ohne
## eigenen Baustein, als Auswirkung `{"stat": "engine", "name", "args"}` bzw. als Bedingung
## `{"kind": "engine", "name", "args", "value"}`. Argumente, die wie eine Knotenkennung aussehen, meinen
## den Helden dieses Knotens (`hero_arg`); eine Auswirkung mit `target: ref` trifft dessen Helden.
##
## Umgesetzt: Türen (`door`, `door_is_open`), Truhen (`chest`: Feldobjekt `Chest` mit dieser Nummer, `ChestLock`), Beute (`stock_empty`, `stock_taken_any`), Wasser
## (`refill_water`, `use_water`, `water_available`, `water_refillable`), Pelz an den Händen (`fur_set`, `fur_progress`, `fur_heal`, `fur_state`,
## `fur_kind_is`), `party_income`, `cd_version`; Wirtsgespräche (`inn_lodging`, `inn_meal`, `tavern_meal`, `tavern_refresh`:
## die Routine des Icons im aktuellen Gebäude, `BuildingScreen.current`), Hausverbote `ban_from_temple`, `ban_from_smithy`; Reise (G10.5, `TravelPlaces`): `leave_town`
## (Wegweiser), `leave_town_tunnel`, `exit_dungeon`, `leave_place`, `route_ends_here`, `route_back`;
## G10.8: `forced_march_on`, `mark_section_known`, `mark_point_known`, `set_travel_landscape`, `set_route`,
## `boat_route`, `boat_end_at`, `travel_secure_ahead`, `travel_rope_up`; G10.8b: `mark_direction_known`
## (Kreuzung, Richtung), `mark_section_known` ohne Argument = Abschnitt der Gruppe (Wegwissen gilt auch im
## Lager), Lager: `camp_guard_awake`, `party_has_food`, `camp_guest_eats`; Dungeons (G5.3): Spinnennetze
## (`first_two_wield`, `web_cut_time`, `web_removed`), Geröll und verschüttete Gänge (`clear_rubble`); Gruppen (G5.6):
## `EventGroups` (Teilen, Vereinen, Gruppen versetzen, Hakenhalter); Stadtgarde (G5.8, `CityGuard`): `guard_escape`,
## `dungeon_jail`, Abfrage `escape_caught` (Nutzerentscheidung 03.11.2026: bleiben Engine-Funktionen); `shoe_wear` in
## `EventEngineItems`. Was
## sich mit Knoten ausdrücken ließ, steht seit 02.11.2026 als Knoten in den Ereignissen (`docs/regeln/ENGINE_FUNKTIONEN.md`).
## Die übrigen meldet der Lauf als Notiz.

const WATERSKIN := 30
## Vom brennenden Pelz genommene FF je Held (`Hero.event_states`), zurück beim Heilen
const FUR_FF_LOST := &"fur_ff_lost"
## Tabellen einzelner Orte des Originals (Gast, Pelz, Spinnennetze, Geröll): `EngineTablesDSA` (events/dsa/, G18.9)
## Meldung im Fenster des Ereignisses (ohne Antworten)
static func _say(runner: EventRunner) -> Callable:
	return func(text: String) -> void:
		await runner.ui.show_text("", text, {}, [], false)


## Rechte Hand (Waffe für `first_two_wield`)
const RIGHT_HAND := "03_HandRSlot"


## Auswirkung ausführen (`id` = Kennung des Knotens: `cast_spell` legt dort den Zaubernden und das Ergebnis ab)
static func effect(runner: EventRunner, node: Dictionary, id := "") -> void:
	var args: Array = node.get("args", [])
	var hero := runner.hero_of(node.get("ref")) if node.get("target") == "ref" else null
	if EventGroups.EFFECTS.has(node.get("name", "")):
		EventGroups.effect(runner, node.name, args, hero)
		return
	if EventEngineItems.EFFECTS.has(node.get("name", "")):
		await EventEngineItems.effect(runner, node.name, args, hero)
		return
	match node.get("name", ""):
		"guard_escape":
			runner.values["guard_escape"] = await CityGuard.escape(int(args[0]) if not args.is_empty() else 0,
				args.size() < 2 or bool(int(str(args[1]))), _say(runner))
		"dungeon_jail":
			await CityGuard.jail(int(args[0]) if not args.is_empty() else CityGuard.CAUGHT_DAYS, _say(runner))
		"inn_lodging", "inn_meal", "tavern_meal", "tavern_refresh":
			await _host_service(runner, node.get("name"))
		"ban_from_temple", "ban_from_smithy":
			_ban_here(runner, node.get("name"))
		"party_income":
			GameState.rules.trade.receive(GameState.active(), EventFormula.evaluate(runner, args[0] if not args.is_empty() else 0))
		"door":
			await _door(runner, int(args[0]) if not args.is_empty() else -1)
		"chest":
			var map := EventLocation.map()
			var chest := map.chest_numbered(int(args[0])) if map != null else null
			if chest == null:
				runner.note("Truhe %s nicht in der geladenen Karte (tools/truhen_godot.py)" % args[0])
			else:
				await ChestLock.open(chest, GameState.active().members)
		"sign_of_the_twelve":   # A97 (GK-2): zwölf Stunden MR +1 und Selbstbeherrschung um 3 leichter für jeden Helden
			for member in runner.available_heroes():
				for effect: Array in [[TimedEffect.Kind.MAGIC_RESISTANCE, "", 1], [TimedEffect.Kind.TALENT, MagicDSA2.ARCANO_SKILL, 3]]:
					var messages: Array[String] = []
					GameState.rules.conditions.add_effect(member, effect[0], effect[1], effect[2], 12 * Clock.HOUR_SECONDS, messages)
		"restful_night":   # A97 (EG-5, die Spieldose): die nächste Nacht erholt jeden Helden besonders gut
			for member in runner.available_heroes():
				member.restful_nights = maxi(member.restful_nights, 1)
		"refill_water":
			_fill_waterskins(runner, Food.Fill.FULL)
		"use_water":
			_use_water(runner, int(args[0]) if not args.is_empty() else 1)
		"advance_clock_to":
			_advance_clock_to(str(args[0]) if not args.is_empty() else "")
		"enter_building_at_front":
			if not await EventLocation.enter_front():
				runner.note("kein Gebäude vor der Gruppe")
		"leave_town":
			var junction := TravelPlaces.signpost_junction(GameState.active().map, TravelPlaces.signpost_here())
			if junction < 0:
				runner.note("leave_town: kein Wegweiser für %s" % GameState.active().map)
			else:
				TravelPlaces.leave_to(junction)
		"leave_town_tunnel":
			TravelPlaces.leave_to(TravelPlaces.TUNNEL_JUNCTION)
		"exit_dungeon":
			var exit := TravelPlaces.dungeon_exit(str(args[0]) if not args.is_empty() else "")
			if exit < 0:
				runner.note("exit_dungeon: Ausgang %s unbekannt" % [args])
			else:
				TravelPlaces.leave_to(exit)
		"leave_place":
			pass  # das Dorf verlassen: die Gruppe steht weiter an der Kreuzung (Reisezustand 6 setzt das Ereignis)
		"mark_section_known", "mark_point_known", "mark_direction_known":
			_route_knowledge(node.get("name"), args)
		"forced_march_on", "set_travel_landscape", "set_route", "boat_route", "boat_end_at":
			_travel_effect(runner, node.get("name"), args)
		"camp_guest_eats":
			_guest_eats()
		"travel_secure_ahead":
			GameState.world.set_flag(TravelMenus.SECURE_FLAG, 1)
		"travel_rope_up":
			GameState.world.set_flag(TravelMenus.ROPE_FLAG, 1)
		"route_ends_here", "route_back":
			var mode := SceneRouter.current as TravelMode
			if mode == null:
				runner.note("%s gilt nur auf der Reise" % node.get("name"))
			elif node.get("name") == "route_ends_here":
				mode.end_route()
			else:
				mode.route_back()
		"fur_set":
			if hero != null:
				hero.event_states[&"fur"] = int(args[0])
		"fur_heal":
			if hero != null:
				hero.event_states[&"fur"] = EventStatus.FUR_HEALED
				_fur_restore(hero)
		"fur_progress":
			if hero != null:
				_fur_progress(hero)
		"web_cut_time":
			var kk: int = _first_two(runner).reduce(func(total: int, member: Hero) -> int: return total + member.attribute("KK"), 0)
			World.clock.advance(maxi(0, EngineTablesDSA.WEB_MINUTES - (kk + 1)) * 60)
		"web_removed":
			var map := EventLocation.map()
			var field := _event_field(runner)
			if map != null:
				var intact := map.tile_index(field) == EngineTablesDSA.WEB_INTACT
				map.change_tile(field, EngineTablesDSA.WEB_TORN if intact else EngineTablesDSA.WEB_TORN_TURNED)
		"cast_spell":   # Port (D4): ein Held, der den Zauber kann, wirkt ihn wie aus dem Magie-Menü
			# Zaubernder und Ergebnis (`MagicRules.SUCCESS`, AE-Kosten, misslungen …) unter der Kennung des Knotens, für
			# Texte ({hero:<Knoten>}) und die Abfrage `spell_succeeded` (A97). args[1] (A97): feste Kosten der Wirkung, die
			# das Ereignis vorgibt (0 = die Wirkung des Spruchs), args[2]: Zuschlag der Probe. Ziel „ref“: nur dieser Held
			# zaubert (Sprüche, die nur auf den Zaubernden wirken, etwa die Tarnung)
			var number := int(args[0]) if not args.is_empty() else 0
			var cost := int(args[1]) if args.size() > 1 else 0
			var caster: Hero = null
			if node.get("target") == "ref":
				var own := runner.hero_of(node.get("ref"))
				caster = own if own != null and own in _casters(number, cost) else null
			else:
				caster = await _choose_caster(runner, number, cost)
			runner.values[id] = MagicRules.ABORTED
			if caster != null:
				runner.heroes[id] = caster
				runner.values[id] = await GameState.rules.magic.cast(caster, Database.spell_by_number(number), null, null,
					true, cost, int(args[2]) if args.size() > 2 else 0)
		"clear_rubble":
			var map := EventLocation.map()
			var field := _event_field(runner)
			if map != null:
				var rubble := map.model_at(field) == EngineTablesDSA.RUBBLE_MODEL
				var table: Dictionary = EngineTablesDSA.RUBBLE_TILES if rubble else EngineTablesDSA.BURIED_TILES
				map.change_tile(field, table.get(field, table[Vector2i(-1, -1)]))
		_:
			runner.note("Engine-Funktion %s ist unbekannt" % node.get("name"))   # Schutz für eigene Inhalte


## Wirtsgespräche (Antwort „Zimmer“, „Essen“ …): dieselbe Routine wie das Icon des Gebäudes, in dem die Gruppe ist –
## Zimmer, Essen (Herberge), Essen und Trinken, verdünnter Wein (Taverne). Das Gespräch endet
## danach; zurück in die Gebäudeansicht schaltet der Gesprächsläufer (G6.6).
## Helden der Gruppe, die den Zauber wirken können (handlungsfähig, Zauberwert, genug AE für die Tabellenkosten)
static func _casters(number: int, least := 0) -> Array[Hero]:
	var spell := Database.spell_by_number(number)
	var result: Array[Hero] = []
	if spell == null:
		return result
	for hero in GameState.active_heroes():
		if hero.is_spellcaster() and hero.can_act() and hero.spell_value(spell.spell_name) >= MagicDSA2.MIN_SPELL_VALUE \
				and hero.astral_energy >= maxi(maxi(spell.cost(), 1), least):
			result.append(hero)
	return result


## Helden der Gruppe, die den Zauber `number` mit mindestens `least` AE wirken können (für Feldobjekte, A97)
static func spell_casters(number: int, least := 0) -> Array[Hero]:
	return _casters(number, least)


## Wer zaubert? Einer allein ohne Frage, sonst Auswahl; null = keiner oder Abbruch
static func _choose_caster(runner: EventRunner, number: int, least := 0) -> Hero:
	var casters := _casters(number, least)
	if casters.size() <= 1:
		return casters[0] if not casters.is_empty() else null
	var chosen: Array[Hero] = await runner.ui.choose_heroes(TranslationServer.translate(I18n.t(TEXT_WHO_CASTS)), casters, 1)
	return chosen[0] if not chosen.is_empty() else null


const TEXT_WHO_CASTS := "Wer soll den Zauber sprechen?"


static func _host_service(runner: EventRunner, name: String) -> void:
	var screen := BuildingScreen.current
	var service: BuildingService = screen.service if screen != null else null
	if name.begins_with("inn_") and service is InnService:
		if name == "inn_lodging":
			await (service as InnService).room()
		else:
			await (service as InnService).eat()
	elif name.begins_with("tavern_") and service is TavernService:
		if name == "tavern_meal":
			await (service as TavernService).drink_menu()
		else:
			await (service as TavernService).siege_wine()
	else:
		runner.note("%s: die Gruppe ist in keiner passenden Herberge bzw. Taverne" % name)


## Hausverbot aus dem Gespräch mit dem Betreiber (Tempel, Schmiede):
## in die Liste des Gebäudes (`WorldState.banned_temples` bzw. `banned_smiths`, die prüft das Gebäude beim Betreten) und
## hinaus (Vermutung: Ende des Besuchs)
static func _ban_here(runner: EventRunner, name: String) -> void:
	var screen := BuildingScreen.current
	var service: BuildingService = screen.service if screen != null else null
	if name == "ban_from_temple" and service is TempleService:
		GameState.world.banned_temples[service.data.index] = true
	elif name == "ban_from_smithy" and service is SmithService:
		GameState.rules.smith.ban(service.data as SmithData)
	else:
		runner.note("%s: die Gruppe ist in keinem passenden Gebäude" % name)
		return
	service.wants_leave = true


## Wegwissen (auch außerhalb der Reise, z. B. im Lager): Abschnitte (ohne Argument der Abschnitt der Gruppe),
## Kreuzungen mit allen Richtungen, eine Richtung an einer Kreuzung (`mark_direction_known` Kreuzung, 0 = N … 7 = NW)
static func _route_knowledge(name: String, args: Array) -> void:
	var world_map := TravelMode.active.world_map if TravelMode.active != null else WorldMap.shared()
	if world_map == null:
		return
	var numbers := PackedInt32Array(args.map(func(arg: Variant) -> int: return int(str(arg))))
	match name:
		"mark_section_known":
			if numbers.is_empty() and GameState.active().travel != null:
				numbers.append(GameState.active().travel.section)
			for section in numbers:
				if world_map.route(section) != null:
					world_map.mark_known(world_map.route(section))
		"mark_point_known":
			for junction in numbers:
				world_map.reach_junction(junction)
		"mark_direction_known":
			if numbers.size() >= 2:
				world_map.mark_directions_known(numbers[0], 1 << numbers[1])


## Der späte Gast isst vom ersten Essbaren der Gruppe (Lakritze 5, Bonbons 10, sonst 1 Stück)
static func _guest_eats() -> void:
	var found := _first_food()
	if found.is_empty():
		return
	var hero: Hero = found[0]
	var slot: String = found[1]
	for i in EngineTablesDSA.GUEST_PORTIONS.get(hero.item_at(slot).item_index, 1):
		if hero.item_at(slot) == null:
			break
		hero.remove_one(slot)


## Erstes Essbares der Gruppe (`[Held, Platz]`, leer = nichts): ein Nahrungsmittel gegen Hunger (Vermutung:
## dieselbe Auswahl wie beim Essen)
static func _first_food() -> Array:
	for hero in GameState.active().members:
		if hero == null:
			continue
		for slot in Hero.BACKPACK_SLOTS:
			var food := hero.item_at(slot) as Food
			if food != null and food.satiates == Food.Satiation.HUNGER and food.fill != Food.Fill.EMPTY:
				return [hero, slot]
	return []


## Engine-Funktionen der Reise (G10.8): Eilmarsch an, Landschaft der Reiselage (Fähre 7), Route für die
## Umkehr bzw. die Bootsfahrt (Kreuzungen), Ende der Bootsfahrt
static func _travel_effect(runner: EventRunner, name: String, args: Array) -> void:
	var mode := TravelMode.active
	var numbers := PackedInt32Array(args.map(func(arg: Variant) -> int: return int(str(arg))))
	if mode == null:
		if name == "set_travel_landscape" and GameState.active().travel != null and not numbers.is_empty():
			GameState.active().travel.landscape = numbers[0]
		else:
			runner.note("%s gilt nur auf der Reise" % name)
		return
	match name:
		"forced_march_on":
			mode.controller.set_forced_march(true)
		"set_travel_landscape":
			if not numbers.is_empty():
				mode.controller.position().landscape = numbers[0]
		"set_route":
			mode.set_route(numbers)
		"boat_route":
			mode.pending_boat = numbers
		"boat_end_at":
			if not numbers.is_empty():
				mode.boat_end_at(numbers[0])


## Abfrage auswerten
static func query(runner: EventRunner, condition: Dictionary) -> bool:
	var args: Array = condition.get("args", [])
	if EventGroups.QUERIES.has(condition.get("name", "")):
		return EventGroups.query(runner, condition.name, args)
	if EventEngineItems.QUERIES.has(condition.get("name", "")):
		return EventEngineItems.query(runner, condition.name, args)
	match condition.get("name", ""):
		"escape_caught":   # Ausgang der Flucht in diesem Ereignis (`guard_escape`)
			return runner != null and int(runner.values.get("guard_escape", CityGuard.ESCAPED)) == 0
		"cd_version":
			return true
		"camp_guard_awake":   # vom Lager mitgegeben (`CampMode._night_event`)
			return runner != null and bool(runner.extra_values.get("camp_guard_awake", false))
		"party_has_food":
			return not _first_food().is_empty()
		"spell_castable":   # Port (D4): kann jemand in der Gruppe diesen Zauber jetzt wirken?
			return not _casters(int(args[0]) if not args.is_empty() else 0, int(args[1]) if args.size() > 1 else 0).is_empty()
		"spell_succeeded":   # A97: ist der Zauber des Knotens `cast_spell` (args[0]) gelungen, mit mindestens args[1] AE?
			var result := int(runner.values.get(str(args[0]), MagicRules.ABORTED)) if runner != null and not args.is_empty() \
				else MagicRules.ABORTED
			var least := int(args[1]) if args.size() > 1 else 0
			return result == MagicRules.SUCCESS and least <= 0 or result > 0 and result >= least
		"spell_failed":   # A97: ist der Zauber des Knotens args[0] gesprochen worden und misslungen (nicht abgebrochen)?
			return runner != null and not args.is_empty() \
				and int(runner.values.get(str(args[0]), MagicRules.ABORTED)) == MagicRules.FAILED
		"trackless":   # A97 (Z-11): wirkt Spurlos (drei Tage)?
			return MagicDSA2.trackless()
		"spell_known":   # A97: kann der Held des Knotens args[2] (sonst jemand) den Zauber args[0] mit args[1] AE wirken?
			var number := int(args[0]) if not args.is_empty() else 0
			var astral := int(args[1]) if args.size() > 1 else 1
			var spell := Database.spell_by_number(number)
			var heroes: Array[Hero] = []
			if args.size() > 2:
				var hero := hero_arg(runner, str(args[2]))
				if hero != null:
					heroes.append(hero)
			else:
				heroes = GameState.active_heroes()
			return spell != null and heroes.any(func(hero: Hero) -> bool:
				return hero.is_spellcaster() and hero.can_act() and hero.astral_energy >= astral \
					and hero.spell_value(spell.spell_name) >= MagicDSA2.MIN_SPELL_VALUE)
		"same_hero":   # bezeichnen die Knoten args[0] und args[1] denselben Helden?
			return args.size() > 1 and hero_arg(runner, str(args[0])) != null \
				and hero_arg(runner, str(args[0])) == hero_arg(runner, str(args[1]))
		"door_is_open":
			var door := _find_door(int(args[0]) if not args.is_empty() else -1)
			return door != null and door.is_open()
		"stock_empty":
			var stash := _stash(str(args[0]))
			if stash != null:
				return stash.contents.all(func(stack: ItemStack) -> bool: return stack == null or stack.count <= 0)
			var stock: Dictionary = GameState.world.stocks.get(StringName(str(args[0])), {})
			return not stock.is_empty() and stock.items.is_empty()
		"stock_taken_any":
			var stash := _stash(str(args[0]))
			if stash != null:
				return stash.taken
			return GameState.world.stocks.get(StringName(str(args[0])), {}).get("taken", false)
		"water_available":
			return _waterskins(runner).any(func(entry: Array) -> bool: return (entry[2] as Food).fill != Food.Fill.EMPTY)
		"water_refillable":
			return _waterskins(runner).any(func(entry: Array) -> bool: return (entry[2] as Food).fill != Food.Fill.FULL)
		"item_with_other_group":
			# Trägt ein Held einer anderen (nicht aktiven) Gruppe Gegenstand `args[0]`? (Forum Teil F: Lowangen mit
			# geteilter Gruppe verlassen, während der Salamanderstein bei den Zurückgebliebenen bleibt)
			var index := int(str(args[0]))
			for i in GameState.used_groups():
				if i != GameState.active_group and GameState.groups[i].members.any(func(member: Hero) -> bool:
						return member != null and GameState.rules.items.carries(member, index)):
					return true
			return false
		"fur_state":
			var hero := hero_arg(runner, args[0])
			return hero != null and hero.event_states.get(&"fur", 0) == int(args[1])
		"fur_kind_is":
			var hero := hero_arg(runner, args[0])
			var fur: int = hero.event_states.get(&"fur", 0) if hero != null else 0
			return fur >= 1 and fur <= EngineTablesDSA.FUR_LAST if args[1] == "burning" else fur == EventStatus.FUR_HARMLESS
		"first_two_wield":
			var skills := args.map(func(arg: Variant) -> int: return int(str(arg)))
			var first_two := _first_two(runner)
			return first_two.size() == 2 and first_two.all(func(hero: Hero) -> bool:
				var weapon := hero.body.get(RIGHT_HAND) as Weapon
				return weapon != null and int(weapon.weapon_skill) in skills)
	runner.note("Engine-Abfrage %s ist unbekannt" % condition.get("name"))
	return false


## Behälter mit diesem Vorrat auf der geladenen Karte (null = keiner, dann gilt `WorldState.stocks`)
static func _stash(stock: String) -> Stash:
	var map := EventLocation.map()
	return map.stash_named(stock) if map != null else null


## Die ersten zwei marschfähigen Helden
static func _first_two(runner: EventRunner) -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in runner.available_heroes():
		if hero.can_act() and result.size() < 2:
			result.append(hero)
	return result


## Das Feld, das das Ereignis ausgelöst hat (`LocationEvents`: `tmp_field_x`/`tmp_field_y`)
static func _event_field(runner: EventRunner) -> Vector2i:
	return Vector2i(runner.counter("tmp_field_x"), runner.counter("tmp_field_y"))


## Uhr bis zur nächsten Uhrzeit „hh:mm“ vorstellen (K1: bis zum nächsten 20:00); ist sie genau jetzt, ein Tag
static func _advance_clock_to(time: String) -> void:
	var parts := time.split(":")
	var target := int(parts[0]) * Clock.HOUR_SECONDS + (int(parts[1]) * 60 if parts.size() > 1 else 0)
	var clock: Clock = World.clock
	var seconds := posmod(target - clock.time_seconds, Clock.DAY_SECONDS)
	clock.advance(seconds if seconds > 0 else Clock.DAY_SECONDS)


## Held eines Arguments, das eine Knotenkennung ist (null = keins)
static func hero_arg(runner: EventRunner, arg: Variant) -> Hero:
	return runner.hero_of(arg)


## Tür mit dieser Nummer (DOOR.DAT) in der geladenen Karte öffnen lassen (`DoorLock`, wie davorstehen)
static func _door(runner: EventRunner, number: int) -> void:
	var door := _find_door(number)
	if door == null:
		runner.note("Tür %d nicht in der geladenen Karte" % number)
		return
	if door.is_open():
		return
	if await DoorLock.try_open(door, GameState.active().members):
		await EventLocation.map().open_door(door)


static func _find_door(number: int) -> Door:
	var map := EventLocation.map()
	if map == null:
		return null
	for door: Door in map.doors():
		if door.door_number == number:
			return door
	return null


## Wasserschläuche der Gruppe: [Held, Platz, Gegenstand]
static func _waterskins(runner: EventRunner) -> Array:
	var found: Array = []
	for hero in runner.available_heroes():
		for slot: String in hero.body.keys() + hero.backpack.keys():
			var item := hero.item_at(slot)
			if item is Food and item.item_index == WATERSKIN:
				found.append([hero, slot, item])
	return found


static func _fill_waterskins(runner: EventRunner, fill: Food.Fill) -> void:
	for entry: Array in _waterskins(runner):
		var skin := (entry[2] as Food).duplicate() as Food
		skin.fill = fill
		(entry[0] as Hero).set_slot(entry[1], skin, (entry[0] as Hero).count_at(entry[1]))


## `amount` Füllungen aus den Wasserschläuchen nehmen (voll → halb → leer)
static func _use_water(runner: EventRunner, amount: int) -> void:
	for entry: Array in _waterskins(runner):
		var skin := entry[2] as Food
		while amount > 0 and skin.fill != Food.Fill.EMPTY:
			skin = skin.duplicate() as Food
			skin.fill = Food.Fill.HALF if skin.fill == Food.Fill.FULL else Food.Fill.EMPTY
			amount -= 1
		(entry[0] as Hero).set_slot(entry[1], skin, (entry[0] as Hero).count_at(entry[1]))


## Geheilt bekommt der Held genau die FF zurück, die ihm der Pelz genommen hat (`fur_ff_lost`). Port (Forum Teil F,
## Feuer- und Efferdschwamm): Das Original gibt bis zum Grundwert zurück und verrechnet so auch andere, später von
## selbst zurückkehrende FF-Verluste doppelt (FF 14 → 28); hier gilt nur der eigene Verlust, und zwar sofort
static func _fur_restore(hero: Hero) -> void:
	var lost: int = hero.event_states.get(FUR_FF_LOST, 0)
	hero.event_states.erase(FUR_FF_LOST)
	if lost > 0:
		var messages: Array[String] = []
		GameState.rules.conditions.change_attribute(hero, "FF", lost, messages)


## Eine Stunde brennender Pelz: Stufe 1–4 FF −1 und 1 LE, dann Stufe +1 (auf 5 erst bei FF 0); Stufe 5 1 LE
static func _fur_progress(hero: Hero) -> void:
	var fur: int = hero.event_states.get(&"fur", 0)
	if fur < 1 or fur > EngineTablesDSA.FUR_LAST:
		return
	var messages: Array[String] = []
	GameState.rules.conditions.damage(hero, 1, messages)
	if fur < EngineTablesDSA.FUR_LAST:
		GameState.rules.conditions.change_attribute(hero, "FF", -1, messages)
		hero.event_states[FUR_FF_LOST] = hero.event_states.get(FUR_FF_LOST, 0) + 1
		if fur < EngineTablesDSA.FUR_LAST - 1 or hero.attribute("FF") <= 0:
			hero.event_states[&"fur"] = fur + 1
