class_name GroupChoices
extends RefCounted
## Gruppen teilen, vereinen und wechseln (G5.6; Dialoge). Aufgerufen aus den
## Stadt- und Dungeon-Optionen (`LocationMenu`) und den Gruppen-Optionen des Lagers (`CampMode`).
##
## Wie im Original: Jede Gruppe hat ihren eigenen Ort (Karte, Feld, Blick, Gebäude, Lage auf der Reise) und ihre
## eigene Kasse; die Zeit ist für alle dieselbe. Inaktive Gruppen tun nichts, aber Hunger, Durst, Zeiteffekte und
## Regeneration laufen für alle sieben Helden weiter, jeder mit der Lage und den Vorräten seiner Gruppe
## (`NeedsSystem`). Ereignisse lösen nur für die aktive Gruppe aus.

## GLOBLTXT: Teilen geht nicht, „Wer soll in die neue Gruppe?“, „Da ist keine Gruppe …“, Kerker-Frage, niemand
## handlungsfähig, Auswahl „Auf welche Gruppe umschalten“ mit „Gruppe %d: “, „, “, „ “, „und“, „.“
const TEXT_NO_SPLIT := 25
const TEXT_WHO_SPLITS := 26
const TEXT_NO_MERGE := 27
const TEXT_JAIL := 40
const TEXT_NOBODY_ABLE := 41
const TEXT_WHICH_GROUP := 424
const TEXT_GROUP_LABEL := 419
const TEXT_COMMA := 420
const TEXT_SPACE := 421
const TEXT_AND := 422
const TEXT_STOP := 423
## Warten bis zur Freilassung: je Schritt 43200 Takte = 8 Stunden
const JAIL_WAIT_SECONDS := 8 * 3600
## Reichweite, in der sich zwei Gruppen im selben Reiseabschnitt treffen (Wegeinheiten)
const SAME_PLACE_RANGE := 300
## Sicherung, solange die Haft noch nicht abläuft (G5.8): höchstens so viele Schritte
const JAIL_WAIT_LIMIT := 100


## Gruppe aufteilen: nacheinander Helden in die neue Gruppe wählen, bis nur noch einer bleibt oder der
## Spieler abbricht. Der Gast bleibt immer, und der letzte verfügbare Held (der Gast zählt nicht) kann nicht gehen.
## Liefert true, wenn eine neue Gruppe entstanden ist.
static func split(ui: Object = null) -> bool:
	ui = ui if ui != null else Ui
	var party := GameState.active()
	if party.members.size() <= 1 or GameState.free_group() < 0:
		await ui.message(_text(TEXT_NO_SPLIT))
		return false
	var moved: Array[Hero] = []
	while party.members.size() - moved.size() > 1:
		var candidates: Array[Hero] = []
		candidates.assign(party.members.filter(func(member: Hero) -> bool: return not member in moved))
		var index: int = await ui.choose(_text(TEXT_WHO_SPLITS),
			candidates.map(func(member: Hero) -> String: return member.character_name))
		if index < 0:
			break
		var hero := candidates[index]
		if hero.is_available() and candidates.filter(func(other: Hero) -> bool: return other.is_available()).size() == 1:
			continue
		moved.append(hero)
	return not moved.is_empty() and GameState.split_off(moved) >= 0


## Gruppen vereinen: alle Gruppen am selben Ort schließen sich der aktiven an
static func merge(ui: Object = null) -> bool:
	ui = ui if ui != null else Ui
	if merge_here():
		return true
	await ui.message(_text(TEXT_NO_MERGE))
	return false


## Auf eine andere Gruppe umschalten: Auswahl aus allen Gruppen, die aktive zuletzt. Eine Gruppe ohne
## handlungsfähigen Helden (der Gast allein zählt nicht) geht nicht; mit Gefangenen im Kerker erst nach der
## Freilassung (Frage, dann vergehen je 8 Stunden). `automatic` (die aktive Gruppe kann nichts mehr tun,
## nach der Prüfung des Gruppenzustands): ohne Meldungen, kein Abbruch. Liefert den Index der gewählten Gruppe, −1 =
## keine andere (abgebrochen, nur eine Gruppe). Den Ort betritt danach `enter`.
static func switch(ui: Object = null, automatic := false) -> int:
	ui = ui if ui != null else Ui
	if GameState.used_groups().size() <= 1:
		return -1
	while true:
		var order: Array[int] = []
		order.assign(GameState.used_groups().filter(func(i: int) -> bool: return i != GameState.active_group))
		# Eine leer gewordene aktive Gruppe (`leave_empty_group`) steht nicht zur Wahl
		if GameState.active().has_members():
			order.append(GameState.active_group)
		var labels: Array[String] = []
		for i in order.size():
			labels.append(label(order[i], i + 1))
		var index: int = await ui.choose(_text(TEXT_WHICH_GROUP), labels)
		if index < 0:
			if automatic:
				continue
			return -1
		var target := order[index]
		if not _can_lead(target):
			if not automatic:
				await ui.message(_text(TEXT_NOBODY_ABLE))
			continue
		if _jailed(target):
			if automatic or not await ui.confirm(_text(TEXT_JAIL)):
				continue
			for step in JAIL_WAIT_LIMIT:
				if not _jailed(target):
					break
				World.clock.advance(JAIL_WAIT_SECONDS)
		return -1 if target == GameState.active_group else target
	return -1


## Die Gruppe `index` übernehmen und ihren Ort betreten (Karte, Reise oder Lager), wie nach dem Laden
static func enter(index: int) -> void:
	GameState.switch_group(index)
	SaveSerializer.enter_world()


## Muss umgeschaltet werden? Die aktive Gruppe kann nichts mehr tun, aber ein Held
## einer anderen Gruppe (nicht nur der Gast): dann `switch(ui, true)`. Kann niemand mehr handeln, ist das Spielende
## Sache des Aufrufers (false).
static func must_switch() -> bool:
	if _can_lead(GameState.active_group):
		return false
	return GameState.used_groups().any(func(i: int) -> bool: return _can_lead(i))


## `GameOver.Reason.DEAD` (als Zahl: ein Verweis auf `GameOver` schlösse hier einen Ladezyklus)
const REASON_DEAD := 1


## Ist die aktive Gruppe leer geworden (Geldscheißer, B-69: der Brauer läuft allein davon)? Dann springt das Spiel zur
## nächsten Gruppe – bei mehreren mit handlungsfähigen Helden zur Auswahl wie nach einem Ereignis – und betritt deren Ort;
## ohne Helden ist das Spiel zu Ende. Das Original bleibt hier mit der leeren Gruppe hängen (Forum B-69). true =
## umgeschaltet bzw. Spielende, der Aufrufer kehrt dann sofort zurück.
static func leave_empty_group() -> bool:
	if GameState.active().has_members():
		return false
	var others := GameState.used_groups().filter(func(i: int) -> bool: return i != GameState.active_group)
	if others.is_empty():
		EventBus.game_over.emit(REASON_DEAD)
		return true
	var able := others.filter(func(i: int) -> bool: return _can_lead(i))
	var target: int = able[0] if able.size() == 1 else (others[0] if able.is_empty() else await switch(null, true))
	enter(target)
	return true


## Stehen zwei Gruppen am selben Ort? Auf der Reise: derselbe Abschnitt und höchstens 300 Wegeinheiten
## auseinander, auch in Gegenrichtung (oder dieselbe Kreuzung); sonst Karte, Feld und Gebäude
static func same_place(a: Party, b: Party) -> bool:
	if a.map != b.map:
		return false
	if a.map == TravelMode.MAP_NAME and a.travel != null and b.travel != null:
		var here := a.travel
		var there := b.travel
		if here.is_at_junction() or there.is_at_junction():
			return here.is_at_junction() and there.is_at_junction() and here.junction == there.junction
		if here.section != there.section:
			return false
		var other := there.progress
		if here.backwards != there.backwards:
			var world_map := WorldMap.shared()
			var route := world_map.route(here.section) if world_map != null else null
			other = (route.length * TravelRules.LENGTH_UNIT if route != null else 0) - there.progress
		return absi(here.progress - other) < SAME_PLACE_RANGE
	return a.field == b.field and a.building == b.building


## Die anderen Gruppen am Ort der aktiven
static func groups_here() -> Array[int]:
	var result: Array[int] = []
	for i in GameState.used_groups():
		if i != GameState.active_group and same_place(GameState.active(), GameState.groups[i]):
			result.append(i)
	return result


## Alle Gruppen am Ort der aktiven schließen sich ihr an und mit ihnen der Gast; die Kasse wandert mit den
## Helden (jeder nimmt seinen Anteil mit, der letzte den Rest). False, wenn keine da ist
static func merge_here() -> bool:
	var others := groups_here()
	for i in others:
		for hero in GameState.groups[i].members.duplicate():
			GameState.add_hero(hero, GameState.active_group)
		if GameState.guest != null and GameState.guest.group == i + 1:
			GameState.guest.group = GameState.active_group + 1
	if not others.is_empty():
		GameState.groups_changed.emit()
	return not others.is_empty()


## Treffen auf der Reise (nach jedem Takt): Gruppen, die ebenfalls auf der Reise sind und im selben Abschnitt
## stehen (gleiche oder Gegenrichtung), der Reihe nach je [Index, in Reichweite]. In Reichweite: der Fortschritt der
## aktiven Gruppe liegt echt innerhalb ± `speed` / 2 um die Stelle der anderen (in Laufrichtung der aktiven gemessen).
static func travel_meetings(speed: int) -> Array:
	var result := []
	var here := GameState.active().travel
	if GameState.active().map != TravelMode.MAP_NAME or here == null or here.is_at_junction():
		return result
	@warning_ignore("integer_division")
	var half := speed / 2
	for i in GameState.used_groups():
		var other := GameState.groups[i]
		var there := other.travel
		if i == GameState.active_group or other.map != TravelMode.MAP_NAME or there == null \
				or there.is_at_junction() or there.section != here.section:
			continue
		var place := there.progress
		if there.backwards != here.backwards:
			var world_map := WorldMap.shared()
			var route := world_map.route(here.section) if world_map != null else null
			place = (route.length * TravelRules.LENGTH_UNIT if route != null else 0) - there.progress
		result.append([i, place - half < here.progress and here.progress < place + half])
	return result


## Kann eine Gruppe noch handeln (ihr Lagerfeuer brennt: FEATURE 36, sonst 80)?
static func can_lead(index: int) -> bool:
	return _members(index).any(func(hero: Hero) -> bool: return hero.can_act())


## „Gruppe 2: Durin, Tjalf und Melina.“ (die Nummer ist der Platz in der Liste)
static func label(index: int, number: int) -> String:
	var names: Array[String] = []
	for hero in _members(index):
		names.append(hero.character_name)
	var text := NltTexts.format(_text(TEXT_GROUP_LABEL), [number])
	if names.size() > 1:
		text += _text(TEXT_COMMA).join(names.slice(0, names.size() - 1)) + _text(TEXT_SPACE) + _text(TEXT_AND) \
			+ _text(TEXT_SPACE)
	return text + names[-1] + _text(TEXT_STOP) if not names.is_empty() else text


## Mitglieder der Gruppe `index` mit ihrem Gast (der siebte Platz des Originals)
static func members_of(index: int) -> Array[Hero]:
	return _members(index)


static func _members(index: int) -> Array[Hero]:
	var result: Array[Hero] = []
	result.assign(GameState.groups[index].members.filter(func(hero: Hero) -> bool: return hero != null))
	if GameState.guest != null and GameState.guest.group == index + 1:
		result.append(GameState.guest)
	return result


## Kann die Gruppe geführt werden? Mindestens ein handlungsfähiger Held, der Gast allein reicht nicht
static func _can_lead(index: int) -> bool:
	return _members(index).any(func(hero: Hero) -> bool: return hero.can_act() and hero.npc_id == 0)


static func _jailed(index: int) -> bool:
	return _members(index).any(func(hero: Hero) -> bool: return hero.jail_days > 0)


static func _text(index: int) -> String:
	return NltTexts.text("GLOBLTXT", index)
