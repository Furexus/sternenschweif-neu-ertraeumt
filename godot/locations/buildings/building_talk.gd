class_name BuildingTalk
extends RefCounted
## „Unterhalten“ in den Gebäuden (Icon 21, G6.6): welches Gespräch zu welchem Haus gehört und was danach geschieht,
## nach den Gesprächsroutinen des Originals. Die Gesprächsnummer (XDIALOG2.DAT, in den .dtlk-Dateien als
## `dsa.number`) folgt aus der Nummer des Hauses in seiner DAT-Datei (`BuildingData.index`):
##
## - Tempel, Herberge, Schmiede, Heiler, Laden (Marktstand: nach Art
##   und Geschlecht MARKETxx), Lagerhaus (Haus 1–3), Wirt der Taverne.
##   Kam ein Gespräch zustande, vergehen 30 Minuten.
## - Taverne nach dem Sitzplatz: an der Theke der Wirt; am freien Tisch „Außer Euch sitzt niemand am Tisch!“;
##   am besetzten Tisch ein Gast – in Kvirasim (Taverne 2), Tiefhusen (19–22, solange der Säufer nicht dran war)
##   und Tjolmar (23, 24) ein fester, in Gashok (3–5) einer von drei und in Lowangen (9–18) einer von sieben,
##   jeweils nur, wenn sein Abklingzähler abgelaufen ist (danach W5 + 5 Stunden, `TalkSystem`); sonst „keine
##   Lust“. Nach einem Gespräch am Tisch vergeht eine Stunde. Ab vier bezahlten Runden lallen die Gäste nur
##   noch (TAVERN 105–124, 10 Minuten).
## Nicht übernommen: Tempel, Schmiede, Heiler und Läden schalten im Original für die Dauer des Gesprächs Themen
## frei (Gott, Waffen, Kräuter …) und danach wieder ab – das sind alles Themen 7–41, die das Fragemenü ohnehin nur
## zeigt, wenn das Gespräch sie hat.

const TAVERN_TEXTS := "TAVERN"
const TEXT_TABLE_EMPTY := 98
const TEXT_NO_PARTNER := 99
const TEXT_DRUNK_FIRST := 105
const TEXT_DRUNK_COUNT := 20
## Ab so vielen bezahlten Runden lallen die Gäste nur noch
const DRUNK_ROUNDS := 4
const MINUTES_AFTER_TALK := 30
const MINUTES_AFTER_DRUNK := 10
const HOURS_AFTER_TABLE := 1
## Merker „Pakt erzählt“ (`lowangen_letzte_stund_pact_told`), den der Wirt der „Letzten Stund“ (Taverne 16) vor dem Gespräch löscht
const LETZTE_STUND := 16
const LETZTE_STUND_FLAG := &"lowangen_letzte_stund_pact_told"
## Säufer von Tiefhusen (`tiefhusen_drunkard_state`): nur solange 0 sitzt Jandor am Tisch
const DRUNKARD_FLAG := &"tiefhusen_drunkard_state"

static var _by_number := {}


## Gesprächsnummer eines Hauses (−1 = keins); `number` nur für das Lagerhaus (1–3)
static func dialog_number(type: BuildingEntrance.Type, data: BuildingData, number := 0) -> int:
	var i := data.index if data != null else 0
	match type:
		BuildingEntrance.Type.TEMPLE:
			return _ranges(i, [[1, 1, 0], [2, 4, i + 5], [5, 5, 0x14], [6, 13, i + 0x17], [14, 19, i + 0x3D],
				[20, 23, i + 0x4A], [24, 24, 0x71], [25, 25, 0x73], [26, 26, 0x77], [27, 27, 0x7A], [28, 28, 0x7E]])
		BuildingEntrance.Type.INN:
			return _ranges(i, [[1, 1, 1], [2, 3, i + 8], [4, 12, i + 0x21], [13, 14, i + 0x45], [15, 16, i + 0x53],
				[17, 17, 0x6F], [18, 18, 0x70], [19, 19, 0x72], [20, 20, 0x74], [21, 21, 0x76], [22, 22, 0x78],
				[23, 23, 0x79], [24, 24, 0x7B], [25, 25, 0x7C], [26, 26, 0x7F]])
		BuildingEntrance.Type.SMITH:
			return _ranges(i, [[1, 1, 0x0F], [2, 4, i + 0x16], [5, 7, i + 0x33], [8, 8, 0x58], [9, 10, i + 0x5E],
				[11, 11, 0x7D]])
		BuildingEntrance.Type.HEALER:
			return _ranges(i, [[1, 1, 4], [2, 2, 0x10], [3, 3, 0x1B], [4, 6, i + 0x37], [7, 7, 0x59], [8, 8, 0x69]])
		BuildingEntrance.Type.SHOP, BuildingEntrance.Type.MARKET:
			if i == GameState.rules.trade.market_shop():
				return _market_stall(data as ShopData)
			return _ranges(i, [[1, 2, i + 4], [3, 5, i + 0x0E], [6, 6, 0xA4], [7, 7, 0x1C], [8, 16, i + 0x36],
				[17, 20, i + 0x49], [21, 23, i + 0x55]])
		BuildingEntrance.Type.DEPOT:
			return {1: 0x9D, 2: 0x9F, 3: 0x9E}.get(number, -1)
		BuildingEntrance.Type.TAVERN:
			return host_number(i)
	return -1


## Der Wirt einer Taverne (Sitzplatz Theke)
static func host_number(tavern: int) -> int:
	return _ranges(tavern, [[1, 2, tavern + 1], [3, 5, tavern + 9], [6, 8, tavern + 0x0F], [9, 18, tavern + 0x25],
		[19, 22, tavern + 0x41], [23, 25, tavern + 0x4D]])


## Marktstand (Laden 24): Waffen 0x97/0x98, Kräuter 0x9B/0x9C, sonst 0x99/0x9A – je Händler bzw. Händlerin
static func _market_stall(shop: ShopData) -> int:
	var female := 1 if shop != null and shop.owner_gender == BuildingData.OwnerGender.FEMALE else 0
	match shop.kind if shop != null else ShopData.Kind.GENERAL:
		ShopData.Kind.WEAPONS:
			return 0x97 + female
		ShopData.Kind.HERBS:
			return 0x9B + female
	return 0x99 + female


static func _ranges(value: int, table: Array) -> int:
	for entry: Array in table:
		if value >= entry[0] and value <= entry[1]:
			return entry[2]
	return -1


## Kennung des Gesprächs mit dieser Nummer („kvirasim.KVIR01“), "" wenn es keins gibt
static func dialog_id(number: int) -> String:
	if _by_number.is_empty():
		var loaded := EventCatalog.files()
		for path: String in loaded:
			if path.ends_with(".dtlk"):
				for flow: EditorFlow in (loaded[path] as EditorFile).flows.values():
					var dsa: Variant = flow.start().get("dsa")
					if dsa is Dictionary and dsa.get("number") != null:
						_by_number[int(dsa.number)] = flow.id
	return _by_number.get(number, "")


## Das Gespräch mit Nummer `number` führen; true, wenn die Person geredet hat (nicht abgewiesen). `prepare` und
## `apply` (func(runner)) bekommen den Lauf vorher und nachher (Taverne: bezahlte Runden, Zeche, Besuchsende).
static func talk(number: int, prepare := Callable(), apply := Callable(), after := {"kind": "talk"}) -> bool:
	var id := dialog_id(number)
	if id.is_empty():
		return false
	var runner := DialogRunner.new(DialogRunner.find_file(id), id)
	runner.after = after   # was nach einem geladenen Gespräch geschieht (`BuildingScreen.after_resumed`)
	if prepare.is_valid():
		prepare.call(runner)
	await runner.run()
	if apply.is_valid():
		apply.call(runner)
	return runner.talked()


## Unterhalten in Tempel, Herberge, Schmiede, Heiler, Laden, Marktstand und Lagerhaus (nicht Taverne): das
## Gespräch des Hauses, danach 30 Minuten
static func talk_in(type: BuildingEntrance.Type, data: BuildingData, number := 0) -> void:
	var dialog := dialog_number(type, data, number)
	var role := role_of(type, data)
	var god := (data as TempleData).god if type == BuildingEntrance.Type.TEMPLE and data is TempleData else 0
	var prepare := func(runner: DialogRunner) -> void:
		runner.role = role
		runner.temple_god = god
	if dialog >= 0 and await talk(dialog, prepare):
		World.clock.advance(MINUTES_AFTER_TALK * 60)


## Rolle des Gesprächspartners im Haus (`DialogRunner.role`, eigene Stichwörter `OwnTopics`)
static func role_of(type: BuildingEntrance.Type, data: BuildingData) -> StringName:
	match type:
		BuildingEntrance.Type.TEMPLE:
			return &"priest"
		BuildingEntrance.Type.INN:
			return &"innkeeper"
		BuildingEntrance.Type.SMITH:
			return &"smith"
		BuildingEntrance.Type.HEALER:
			return &"healer"
		BuildingEntrance.Type.DEPOT:
			return &"depot"
		BuildingEntrance.Type.BROTHEL:
			return &"brothel"
		BuildingEntrance.Type.SHOP, BuildingEntrance.Type.MARKET:
			var shop := data as ShopData
			var kind := shop.kind if shop != null else ShopData.Kind.GENERAL
			if shop != null and shop.index == GameState.rules.trade.market_shop():
				return &"market_general" if kind == ShopData.Kind.GENERAL else &"market_other"
			return {ShopData.Kind.WEAPONS: &"shop_weapons", ShopData.Kind.HERBS: &"shop_herbs"}.get(kind, &"shop")
	return &""


## Gast am besetzten Tisch (Sitzplatz 3): Gesprächsnummer, −1 = keiner mag; der gewählte bekommt seinen
## Abklingzähler (W5 + 5). Ohne Würfel des Regelwerks `dice`.
static func table_guest(tavern: int, world: WorldState, dice: Dice) -> int:
	var fixed := -1
	if tavern == 2:
		fixed = 0x93
	elif tavern >= 19 and tavern <= 22 and world.flag(DRUNKARD_FLAG) == 0:
		fixed = 0x94
	elif tavern == 23:
		fixed = 0x95
	elif tavern == 24:
		fixed = 0x96
	if fixed >= 0:
		return fixed if _take(fixed, world, dice) else -1
	var first := -1
	var count := 0
	if tavern >= 9 and tavern <= 18:
		first = 0x8C
		count = 7
	elif tavern >= 3 and tavern <= 5:
		first = 0xA0
		count = 3
	if count == 0 or not range(count).any(func(i: int) -> bool: return _free(first + i, world)):
		return -1
	# Zufällig, bis einer frei ist (vorher ist geprüft, dass es einen gibt)
	while true:
		var guest := first + dice.about(I18n.t("Taverne: welcher Gast am Tisch sitzt")).roll(count) - 1
		if _take(guest, world, dice):
			return guest
	return -1


static func _free(number: int, world: WorldState) -> bool:
	return not world.talk_cooldowns.has(StringName(dialog_id(number)))


static func _take(number: int, world: WorldState, dice: Dice) -> bool:
	if not _free(number, world):
		return false
	world.talk_cooldowns[StringName(dialog_id(number))] = dice.about(I18n.t("Taverne: Stunden, bis der Gast wiederkommt")).sum(1, 5, 5)
	return true


static func _in_tavern(service: TavernService, role: StringName) -> Callable:
	return func(runner: DialogRunner) -> void:
		runner.role = role
		service.prepare_event(runner)


## Unterhalten in der Taverne nach dem Sitzplatz; `service` liefert Besuch, bezahlte Runden und die
## Rückmeldungen der Wirtsgespräche (`prepare_event`/`apply_event`)
static func talk_in_tavern(service: TavernService) -> void:
	var visit := service.visit
	var tavern := visit.tavern.index
	match visit.seat:
		TavernRules.Seat.COUNTER:
			if tavern == LETZTE_STUND:
				GameState.world.set_flag(LETZTE_STUND_FLAG, 0)
			var host := host_number(tavern)
			if host >= 0 and await talk(host, _in_tavern(service, &"tavern_host"), service.apply_event,
					{"kind": "tavern_chat", "seconds": MINUTES_AFTER_TALK * 60}):
				World.clock.advance(MINUTES_AFTER_TALK * 60)
		TavernRules.Seat.FREE_TABLE:
			await Ui.message(NltTexts.text(TAVERN_TEXTS, TEXT_TABLE_EMPTY))
		TavernRules.Seat.OCCUPIED_TABLE:
			var dice := GameState.rules.dice
			if visit.rounds_paid >= DRUNK_ROUNDS:
				await Ui.message(NltTexts.text(TAVERN_TEXTS, TEXT_DRUNK_FIRST + dice.about(Dice.UNLOGGED).roll(TEXT_DRUNK_COUNT) - 1))
				World.clock.advance(MINUTES_AFTER_DRUNK * 60)
				return
			var guest := table_guest(tavern, GameState.world, dice)
			if guest < 0:
				await Ui.message(NltTexts.text(TAVERN_TEXTS, TEXT_NO_PARTNER))
			elif await talk(guest, _in_tavern(service, &"guest"), service.apply_event,
					{"kind": "tavern_chat", "seconds": HOURS_AFTER_TABLE * Clock.HOUR_SECONDS}):
				World.clock.advance(HOURS_AFTER_TABLE * Clock.HOUR_SECONDS)
