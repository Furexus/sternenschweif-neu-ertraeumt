class_name CityGuard
extends RefCounted
## Stadtgarde (G5.8, `docs/regeln/ORTE_UND_EREIGNISSE.md` §3): die Flucht vor den Gardisten und der Kerker
##, als Engine-Funktionen `guard_escape(Modus)` und `dungeon_jail(Tage)` mit der Abfrage `escape_caught`
## (`EventEngine`). Die Hafttage zählen um 8 Uhr herunter (`JailSystem`); wer frei kommt, steht vor
## dem Kerker. Alle Aufrufer liegen in Lowangen, die Felder sind die seines Kerkers.
##
## Flucht, Modus 0: W10 (allein und über 2: gefasst), Modus 1 = 2, Modus 2 = 5, Modus 3 stellt die Gruppe nur still
## woanders hin. Bis 2 entkommen alle: jeder verfügbare Held eine eigene Gruppe, jede an einer anderen Stelle der Stadt
## (GL413). 3–5: einige entkommen (GL414), der Rest geht für 2 Tage in den Kerker. Darüber: alle gefasst (GL415), der
## Aufrufer entscheidet (`escape_caught`).
##
## Kerker: Die Gruppe steht auf (13,28), jeder Held sitzt `days` Tage; jeder nicht persönliche Gegenstand im Rucksack
## geht mit 20 % verloren (je ein Stück, GL412). Danach übernimmt die erste Gruppe mit einem freien Helden; gibt es
## keine, vergeht die Zeit bis zur Freilassung (`after_event`, nach dem Ereignis).

const GLOBL := "GLOBLTXT"
const TEXT_RELEASED := 411
const TEXT_CONFISCATED := 412
const TEXT_ALL_ESCAPED := 413
const TEXT_SOME_ESCAPED := 414
const TEXT_ALL_CAUGHT := 415
## Zelle und der Platz vor dem Kerker Lowangens (Blick nach Osten)
const CELL := Vector2i(13, 28)
const RELEASE_FIELD := Vector2i(12, 28)
const RELEASE_FACING := 1
## Wer entkommt, nur gefasst wird
const CAUGHT_DAYS := 2
## Chance in Prozent, dass ein Gegenstand konfisziert wird (W100 < 21)
const CONFISCATE_PERCENT := 20
## Neuer Platz nach der Flucht: Breitensuche über begehbare Felder bis 8 Schritte, Ziel eines der letzten 10
## neu erreichten Felder; Nachbarn in der Reihenfolge Ost, Nord, West, Süd
const HIDE_STEPS := 8
const HIDE_CHOICES := 10
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]

## Ausgang einer Flucht (Rückgabe von `escape`): 0 gefasst (Aufrufer entscheidet), 1 einige gefasst, 2 entkommen bzw.
## still versetzt. Im Ereignis merkt ihn der Lauf (`EventRunner.values["guard_escape"]`, Engine `escape_caught`); ob nach
## dem Kerker umzuschalten ist, steht im Weltzustand (`WorldState.jail_switch_pending`; G18.4: kein statischer Zustand)
const ESCAPED := 2


## Flucht vor der Stadtgarde; `with_text`: GL413–415 zeigen, über `say` (Text → await; Vorgabe `Ui.message`,
## Ereignisse: ihr Fenster)
static func escape(mode: int, with_text := true, say := Callable()) -> int:
	if not say.is_valid():
		say = Ui.message
	var party := GameState.active()
	var dice := GameState.rules.dice
	# A97 (Z-18): getarnte Helden (Visibili, Harmlose Gestalt, Adler/Wolf) entkommen immer – jeder allein
	if mode != 3 and not Settings.rules.no_extra_probes:
		if await _disguised_escape(party, say):
			return ESCAPED
	var value := dice.about(I18n.t("Flucht vor der Garde (alle bis 2, einige bis 5)")).roll(10)
	var outcome := ESCAPED
	var with_guest := GameState.guest != null and GameState.guest.group == GameState.active_group + 1
	# Gruppengröße mit dem Gast
	var size := party.members.size() + (1 if with_guest else 0)
	if mode == 0 and value > 2 and size == 1:
		value = 10
	if mode == 1:
		value = 2
	elif mode == 2:
		value = 5
	if mode == 3:
		hide_group(GameState.active_group)
	elif value <= 2:
		# Jeder verfügbare Held außer dem ersten geht allein (vom letzten an); jede Gruppe sucht sich ein Versteck
		var heroes := party.members.duplicate()
		for i in range(heroes.size() - 1, 0, -1):
			if (heroes[i] as Hero).is_available():
				GameState.split_off([heroes[i]])
		var groups: Array[int] = []
		for hero: Hero in heroes:
			if hero.group >= 1 and not (hero.group - 1) in groups:
				groups.append(hero.group - 1)
		for index in groups:
			hide_group(index)
		if with_text:
			await say.call(_text(TEXT_ALL_ESCAPED))
	elif value <= 5:
		# W(Helden − 1) (ohne den Gast, mindestens 1) = k. A110 (DSA2): der zweite bis k-te Held entkommen je allein, der
		# erste und die übrigen bleiben gefasst (das Original liest dabei über seine Liste hinaus, der k-te bleibt mit ihm).
		# Modern: k Helden entkommen, der zweite bis (k+1)-te
		var k := dice.about(I18n.t("Flucht vor der Garde: so viele entkommen")).roll(maxi(size - 1, 1))
		if with_guest:
			k -= 1
		k = maxi(k, 1)
		var last := k - 1 if Settings.rules.guard_escape_one_too_few else k
		var escaped: Array[int] = []
		for i in range(last, 0, -1):
			var hero: Hero = party.members[i] if i < party.members.size() else null
			if hero != null and hero.is_available():
				var index := GameState.split_off([hero])
				if index >= 0:
					escaped.append(index)
		for index in escaped:
			hide_group(index)
		if with_text:
			await say.call(_text(TEXT_SOME_ESCAPED))
		outcome = 1
		await jail(CAUGHT_DAYS, say)
	else:
		if with_text:
			await say.call(_text(TEXT_ALL_CAUGHT))
		outcome = 0
	return outcome


## A97 (Z-18): Getarnte entkommen der Garde immer, jeder als eigene Gruppe an einer anderen Stelle; einmalig 40 AP für
## jeden, der so entkam (`lowangen_guard_disguise_ap`). Sind alle getarnt, entkommt die ganze Gruppe (true).
static func _disguised_escape(party: Party, say: Callable) -> bool:
	var hidden: Array[Hero] = []
	for hero: Hero in party.members:
		if hero.is_available() and EventStatus.disguised(hero):
			hidden.append(hero)
	if hidden.is_empty():
		return false
	var names := ", ".join(hidden.map(func(hero: Hero) -> String: return hero.character_name))
	await say.call(TranslationServer.translate(I18n.t(TEXT_DISGUISED_ESCAPE)) % names)
	if GameState.world.flag(DISGUISE_AP_FLAG) == 0:
		GameState.world.set_flag(DISGUISE_AP_FLAG, 1)
		for hero in hidden:
			hero.adventure_points += DISGUISE_AP
	if hidden.size() == party.members.size():
		hide_group(GameState.active_group)
		return true
	for hero in hidden:
		var index := GameState.split_off([hero])
		if index >= 0:
			hide_group(index)
	return false


const DISGUISE_AP := 40
const DISGUISE_AP_FLAG := &"lowangen_guard_disguise_ap"
const TEXT_DISGUISED_ESCAPE := "Die Gardisten stürmen heran – doch %s beachten sie nicht. Getarnt durch Zauberei schlüpft, wer nicht erkannt wird, mitten durch die Reihen der Garde davon."


## Kerker: die aktive Gruppe in die Zelle, `days` Tage Haft, Gegenstände konfisziert
static func jail(days: int, say := Callable()) -> void:
	if not say.is_valid():
		say = Ui.message
	var party := GameState.active()
	var dice := GameState.rules.dice
	var confiscated := false
	for hero in GroupChoices.members_of(GameState.active_group):
		hero.jail_days = days
		for slot in Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot)
			if item != null and not item.personal and dice.about(I18n.t("%s: Garde nimmt etwas ab") % hero.character_name, CONFISCATE_PERCENT).roll(100) <= CONFISCATE_PERCENT:
				hero.remove_one(slot)
				confiscated = true
	_place(GameState.active_group, CELL, party.facing)
	if confiscated:
		await say.call(_text(TEXT_CONFISCATED))
	GameState.world.jail_switch_pending = true


## Nach einem Ereignis (`LocationEvents`): Saß die Gruppe ein, übernimmt die erste Gruppe mit einem freien Helden; sind
## alle in Haft, vergeht die Zeit von 8 Uhr zu 8 Uhr bis zur Freilassung (GL411 meldet `JailSystem`). Liefert
## die Gruppe, die nun spielt (−1 = nichts zu tun).
static func after_event() -> int:
	if not GameState.world.jail_switch_pending:
		return -1
	GameState.world.jail_switch_pending = false
	for day in 400:
		var free := first_free_group()
		if free >= 0:
			return free
		var to_release := posmod(JailSystem.RELEASE_HOUR * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS)
		World.clock.advance(to_release if to_release > 0 else Clock.DAY_SECONDS)
	return GameState.active_group


## Erste Gruppe (in der Reihenfolge des Originals), in der ein Held nicht in Haft ist; −1 = keine
static func first_free_group() -> int:
	for i in GameState.used_groups():
		if GroupChoices.members_of(i).any(func(hero: Hero) -> bool: return hero.jail_days == 0):
			return i
	return -1


## Um 8 Uhr: Hafttage herunter; wer frei ist, steht mit seiner Gruppe vor dem Kerker. Liefert, ob
## jemand frei kam.
static func daily() -> bool:
	var released := false
	for i in GameState.used_groups():
		var group_released := false
		for hero in GroupChoices.members_of(i):
			if hero.jail_days > 0:
				hero.jail_days -= 1
				group_released = group_released or hero.jail_days == 0
		if group_released:
			_place(i, RELEASE_FIELD, RELEASE_FACING)
			released = true
	return released


static func released_text() -> String:
	return _text(TEXT_RELEASED)


## Gruppe `index` auf ein Versteck in der Nähe
static func hide_group(index: int) -> void:
	var group := GameState.groups[index]
	var map := EventLocation.map()
	if map == null:
		return
	var reached := {group.field: 0}
	var last: Array[Vector2i] = []
	var frontier: Array[Vector2i] = [group.field]
	for step in HIDE_STEPS:
		var next: Array[Vector2i] = []
		for field in frontier:
			for offset in NEIGHBOURS:
				var target := field + offset
				if reached.has(target) or not map.walkable(target.x, target.y):
					continue
				reached[target] = step + 1
				next.append(target)
				last.append(target)
				if last.size() > HIDE_CHOICES:
					last.pop_front()
		if next.is_empty():
			break
		# Das Original geht jede Stufe zeilenweise durch die Karte
		next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or a.y == b.y and a.x < b.x)
		frontier = next
	if not last.is_empty():
		_place(index, last[GameState.rules.dice.about(I18n.t("Versteck nach der Flucht")).roll(last.size()) - 1], group.facing)


## Gruppe `index` auf `field` derselben Karte; die aktive wechselt das Feld in der 3D-Ansicht
static func _place(index: int, field: Vector2i, facing: int) -> void:
	var group := GameState.groups[index]
	group.building = 0
	if index == GameState.active_group and EventLocation.map() != null:
		EventLocation.travel("", field, facing)
	else:
		group.field = field
		group.facing = facing


static func _text(index: int) -> String:
	return NltTexts.text(GLOBL, index)
