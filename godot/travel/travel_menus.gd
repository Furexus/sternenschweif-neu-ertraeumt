class_name TravelMenus
extends RefCounted
## Menüs der Reise (`docs/regeln/REISE.md` §6, Texte FEATURE.LTX): das Reisemenü (Rechtsklick oder
## Bild↑) mit Reiseoptionen, Helden anschauen und Reiseinformationen; die Reiseoptionen
## mit Umdrehen, Eilmarsch (Sperre und Warnung), geplanter Route abbrechen, im
## Bergtal „nach vorne sichern“ und im Gebirge „anseilen“; „Reise unterbrechen“ schlägt ein Lager auf (G10.7).

## FEATURE: Reisemenü
const TEXT_OPTIONS := 49
const TEXT_HEROES := 48
const TEXT_INFORMATION := 60
## FEATURE: „Information worüber?“ mit Wetter, Landschaft, Weg, Geschwindigkeit, Weiterreisen
const TEXT_INFO_QUESTION := 74
const TEXT_INFO_ENTRIES: Array[int] = [61, 62, 63, 64, 65]
const INFO_KINDS: Array[TravelBar.Info] = [TravelBar.Info.WEATHER, TravelBar.Info.LANDSCAPE,
	TravelBar.Info.ROAD, TravelBar.Info.SPEED]
## FEATURE: Reiseoptionen
const TEXT_INTERRUPT := 11
const TEXT_TURN_BACK := 10
const TEXT_FORCED_MARCH := 7
const TEXT_FORCED_MARCH_END := 8
const TEXT_CANCEL_PLAN := 12
const TEXT_SECURE := 18
const TEXT_SECURE_END := 19
const TEXT_ROPE := 20
const TEXT_ROPE_END := 21
const TEXT_CONTINUE := 51
## FEATURE: Eilmarsch nicht möglich (ein Held; mehrere: Anfang, Mitte, Ende) und Warnung (ein Held;
## mehrere: Anfang, Mitte, Ende) mit der Frage
const TEXT_BLOCKED_ONE := 40
const TEXT_BLOCKED_FIRST := 41
const TEXT_LIST_NEXT := 42
const TEXT_BLOCKED_LAST := 43
const TEXT_WEAK_ONE := 44
const TEXT_WEAK_FIRST := 45
const TEXT_WEAK_LAST := 46
const TEXT_FORCED_MARCH_QUESTION := 47

## Merker der Reiseoptionen „nach vorne sichern“ (`reise_scouting_ahead_in_valleys`) und „anseilen“ (`reise_roped_up_in_mountains`); die Ereignisse
## G-Sichern/G-Anseilen und die Engine-Funktionen `travel_secure_ahead`/`travel_rope_up` setzen sie auch
const SECURE_FLAG := &"reise_scouting_ahead_in_valleys"
const ROPE_FLAG := &"reise_roped_up_in_mountains"

enum Option { INTERRUPT, TURN_BACK, FORCED_MARCH, CANCEL_PLAN, SECURE, ROPE, CONTINUE }
## Schlafmerker (`game_sleep_quality_modifier`) nach dem Eilmarsch: −3, nach der Warnung vor Geschwächten 99
const SLEEP_FORCED_MARCH := -3
const SLEEP_WARNED := 99

var mode: TravelMode


func _init(travel_mode: TravelMode) -> void:
	mode = travel_mode


## Reisemenü (Rechtsklick, Bild↑)
func main_menu() -> void:
	var index := await Ui.choose("", [_text(TEXT_OPTIONS), _text(TEXT_HEROES), _text(TEXT_INFORMATION)])
	match index:
		0:
			await options_menu()
		1:
			mode.show_heroes()
		2:
			await information_menu()


## Reiseinformationen: Infotext zu Wetter, Landschaft, Weg oder Geschwindigkeit
func information_menu() -> void:
	var index := await Ui.choose(_text(TEXT_INFO_QUESTION), TEXT_INFO_ENTRIES.map(_text))
	if index >= 0 and index < INFO_KINDS.size():
		await mode.show_info(INFO_KINDS[index])


## Reiseoptionen (Wanderer-Knopf)
func options_menu() -> void:
	var controller := mode.controller
	var here := controller.position()
	var route := mode.shown_route()
	var options: Array[Option] = [Option.INTERRUPT]
	if controller.current_route() != null:
		options.append(Option.TURN_BACK)
	options.append(Option.FORCED_MARCH)
	if not here.plan.is_empty():
		options.append(Option.CANCEL_PLAN)
	if route != null and route.landscape == TravelRoute.Landscape.MOUNTAIN_VALLEY:
		options.append(Option.SECURE)
	if route != null and route.landscape == TravelRoute.Landscape.MOUNTAINS:
		options.append(Option.ROPE)
	options.append(Option.CONTINUE)
	var labels := {Option.INTERRUPT: _text(TEXT_INTERRUPT), Option.TURN_BACK: _text(TEXT_TURN_BACK),
		Option.FORCED_MARCH: _text(TEXT_FORCED_MARCH_END if here.forced_march else TEXT_FORCED_MARCH),
		Option.CANCEL_PLAN: _text(TEXT_CANCEL_PLAN), Option.SECURE: _text(TEXT_SECURE_END if _on(SECURE_FLAG) else TEXT_SECURE),
		Option.ROPE: _text(TEXT_ROPE_END if _on(ROPE_FLAG) else TEXT_ROPE), Option.CONTINUE: _text(TEXT_CONTINUE)}
	var index := await Ui.choose("", options.map(func(option: Option) -> String: return labels[option]))
	if index < 0:
		return
	match options[index]:
		Option.INTERRUPT:
			mode.start_camp()
		Option.TURN_BACK:
			controller.turn_back()
		Option.FORCED_MARCH:
			if here.forced_march:
				controller.set_forced_march(false)
			elif await offer_forced_march():
				controller.set_forced_march(true)
		Option.CANCEL_PLAN:
			here.plan = PackedInt32Array()
		Option.SECURE:
			GameState.world.set_flag(SECURE_FLAG, 0 if _on(SECURE_FLAG) else 1)
		Option.ROPE:
			GameState.world.set_flag(ROPE_FLAG, 0 if _on(ROPE_FLAG) else 1)


## Eilmarsch anbieten: unmöglich, wenn jemand nicht selbst laufen kann; Warnung vor
## geschwächten Helden mit Rückfrage. Liefert true, wenn die Gruppe ihn beginnt.
func offer_forced_march() -> bool:
	var heroes := mode.controller.party.members
	var rules := GameState.rules.travel
	var blockers := rules.forced_march_blockers(heroes)
	var world := GameState.world
	if not blockers.is_empty():
		await Ui.message(_list(blockers, TEXT_BLOCKED_ONE, TEXT_BLOCKED_FIRST, TEXT_BLOCKED_LAST))
		# wie im Original: auch der unmögliche Eilmarsch verdirbt die nächste Lagernacht (99); A32
		if Settings.rules.impossible_march_spoils_night:
			world.set_flag(CampMode.SLEEP_FLAG, SLEEP_WARNED)
		return false
	var weak := rules.forced_march_weak(heroes)
	if not weak.is_empty():
		var warning := _list(weak, TEXT_WEAK_ONE, TEXT_WEAK_FIRST, TEXT_WEAK_LAST)
		if not await Ui.confirm(warning + " " + _text(TEXT_FORCED_MARCH_QUESTION)):
			return false
		# erst nach „Ja“
		world.set_flag(CampMode.SLEEP_FLAG, SLEEP_WARNED)
	if world.flag(CampMode.SLEEP_FLAG) != SLEEP_WARNED:
		world.set_flag(CampMode.SLEEP_FLAG, SLEEP_FORCED_MARCH)
	return true


## Heldennamen in die Textbausteine: ein Held `one`, sonst `first` + „, %s“ … + `last`
func _list(heroes: Array[Hero], one: int, first: int, last: int) -> String:
	if heroes.size() == 1:
		return NltTexts.format(_text(one), [heroes[0].character_name])
	var text := NltTexts.format(_text(first), [heroes[0].character_name])
	for i in range(1, heroes.size() - 1):
		text += NltTexts.format(_text(TEXT_LIST_NEXT), [heroes[i].character_name])
	return text + NltTexts.format(_text(last), [heroes[-1].character_name])


static func _on(flag: StringName) -> bool:
	return GameState.world.flag(flag) != 0


static func _text(index: int) -> String:
	return NltTexts.text("FEATURE", index).replace("@", "")
