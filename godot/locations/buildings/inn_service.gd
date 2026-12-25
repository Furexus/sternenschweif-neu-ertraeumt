class_name InnService
extends BuildingService
## Die Dienste in der Herberge (Fahrplan G7.4, `docs/regeln/GEBAEUDE.md` 5):
## Essen und Trinken, Zimmer mieten, und mit Zimmer in dieser Herberge Talent anwenden, Magie
## anwenden und Schlafen. Regeln und Preise: `GameState.rules.inn`.
##
## - Hinauswurf: Wer hier Hausverbot hat (`WorldState.banned_inns`), hört nur INN 53.
## - Schlafen: Rückfrage INN 28, bei mehreren gebuchten Tagen die Zahl der
##   Nächte (INN 72); je Nacht bis nach Mitternacht und weiter bis 8 Uhr, mit Rastbremse
##   (`NeedsSystem.slowdown`), dann schläft jeder (`InnRules.night`). In der ersten Herbergsnacht
##   kommt um Mitternacht der Traum (W4, `ORTE_UND_EREIGNISSE.md`): die Botschaft des Phex-Jüngers
##   als Untertitel, ein Tagebucheintrag, −2 auf den Schlaf dieser Nacht.
## - In den belagerten Herbergen von Lowangen nur Wein, der Schlafsaal für eine Nacht und Diebe.
##
## Unterhalten führt das Gespräch des Wirts (`BuildingScreen` → `BuildingTalk`, G6.6).
## Noch nicht: die Zwischensequenz des Traums (bisher nur Untertitel), die
## Ereignisse beim Mieten und Schlafen in Gashok (Ritual, Überfall G16/G17) und Tiefhusen (TH12).
## Schlafen unterbrechen per Taste, INN 73, steht in `_sleep_until`; die belagerten Herbergen schlafen weiter ohne Unterbrechung.

const INN := "INN"
## Merker: Stunde, zu der die Nachtruhe begann (für Ereignisse beim Schlafen, z. B. G16)
const REST_START_FLAG := &"rest_start_hour"
## Icons (ICONS.NVF): Essen, Zimmer, Talent, Magie, Schlafen
const ICON_EAT := 13
const ICON_ROOM := 19
const ICON_SKILL := 25
const ICON_MAGIC := 11
const ICON_SLEEP := 17
## Menü ohne bzw. mit Zimmer in dieser Herberge
const ICONS_NO_ROOM: Array[int] = [21, 13, 19, 8]
const ICONS_WITH_ROOM: Array[int] = [21, 13, 19, 25, 11, 17, 8]
## INN.LTX
const TEXT_WHICH_SKILL_HERO := 8
const TEXT_OTHER_ROOM := 9
const TEXT_WHICH_ROOM := 10
const TEXT_ROOM_OPTIONS := 11
const TEXT_MEAL_OFFER := 19
const TEXT_GOOD_NIGHT := 24
const TEXT_WHICH_MAGIC_HERO := 25
const TEXT_MAGIC_SPENT := 26
const TEXT_GIFTED_ONLY := 27
const TEXT_REALLY_SLEEP := 28
const TEXT_INTERRUPT := 73
## Schritt der Schlafzeit je Bild (Sekunden Spielzeit)
const SLEEP_STEP_SECONDS := 900
const TEXT_WINE_OFFER := 46
const TEXT_PROVISIONAL_BEDS := 48
const TEXT_NO_BEDS := 49
const TEXT_THROWN_OUT := 53
const TEXT_HOST_MALE := 54
const TEXT_HOST_FEMALE := 55
const TEXT_SIEGE_ONE_NIGHT := 56
const TEXT_HOW_MANY_DAYS := 57
const TEXT_HOW_MANY_NIGHTS := 72
const TEXT_ALREADY_BOOKED := 74
## GLOBLTXT 4: zu wenig Geld
const GLOBL_NO_MONEY := 4
## Traum der ersten Herbergsnacht (ADEPT.LTX 0–17, Tagebuch 19); −2 auf den Schlaf dieser Nacht
const DREAM_TEXTS := "ADEPT"
const DREAM_LINES := 18
## Sprache zum Untertitel (SPEECH.DAT): ADEPT01–06 sind die Einträge 18–23, ADEPT07–18 die Einträge 228–239
const DREAM_VOICE_FIRST := 18
const DREAM_VOICE_SECOND := 228
const DREAM_DIARY := 19
## Zwischensequenz des Traums (CutscenePlayer, tools/zwischensequenzen_godot.py); ohne Export laufen nur die Texte
const DREAM_CUTSCENE := "first_inn_dream"
const DREAM_SLEEP_MALUS := -2
const DREAM_SEEN := &"game_first_inn_dream_seen"
const DREAM_SEEN_2 := &"game_first_inn_dream_seen_2"
## Geschlafen wird bis 8 Uhr; Talent anwenden 10, Magie mit Stabzauber 30 Minuten
const WAKE_HOUR := 8

## Ereignisse der Herbergen (G6.3, `docs/regeln/ENGINE_FUNKTIONEN.md` Zeitauslöser): die beiden Gashoker Herbergen „Dach und Fach“
## und „Alle Wege“ (2–3) – Lynchmob G17 und Mitternachtsritual G16; Tiefhusen (Stadt 5) – Verhaftung TH12
## (beim Betreten mit Zimmer bzw. gleich nach dem Mieten)
const GASHOK_INNS: Array[int] = [2, 3]
const GASHOK_EVENTS := "res://data/dsa/events/stadt_gashok.devt"
const LOWANGEN_EVENTS := "res://data/dsa/events/stadt_lowangen.devt"
## A97 (LE-2): das Gästeblatt beim ersten Zimmer in Lowangen
const GUEST_FORM_EVENT := "lowangen.LW-Gaesteblatt"
const GUEST_FORM_FLAG := &"lowangen_guest_form_signed"
const TIEFHUSEN_EVENTS := "res://data/dsa/events/stadt_tiefhusen.devt"
const TIEFHUSEN := "TIEFHUSEN"
const ARRESTED := &"game_arrested_by_patrol"           # `game_arrested_by_patrol`
const MURDER_PURSUIT := &"game_murder_pursuit_days"     # `game_murder_pursuit_days`
const RITUAL := &"gashok_ritual_state"                  # `gashok_ritual_state`
const ASHES_SEEN := &"gashok_ashes_seen"                # `gashok_ashes_seen`
const DEREGORN := &"gashok_deregorn_state"              # `gashok_deregorn_state`
const HENSGER_HOSTILE := &"tiefhusen_hensger_hostile"   # `tiefhusen_hensger_hostile`
## Lynchmob in dieser Nacht fällig (beim Betreten gesetzt)
var _lynch_pending := false
const SKILL_SECONDS := 10 * 60
const MAGIC_SECONDS := 30 * 60

var inn: InnData:
	get:
		return data as InnData


func save_state() -> Dictionary:
	return {"lynch_pending": _lynch_pending}


func restore(state: Dictionary) -> void:
	_lynch_pending = bool(state.get("lynch_pending", false))


## Nach dem Laden: das Ereignis um Mitternacht lief zu Ende – der Rest der Nacht und die übrigen Nächte (wie
## `_sleep_nights`); nach TH12 geht die Gruppe
func after_resumed(tag: Dictionary, runner: EventRunner) -> void:
	if str(tag.get("kind", "")) != "inn_night":
		await super(tag, runner)
		return
	if str(tag.get("event", "")) == "gashok.G17":
		_lynch_pending = false
		wants_leave = true
		return
	var rules := _rules()
	var party := GameState.active()
	World.needs.slowdown = 1
	if not await _sleep_until(false):
		await _sleep_messages(func(messages: Array[String]) -> void: rules.night(party, inn, 0, messages))
		await _sleep_nights(int(tag.get("nights_left", 0)))
	World.needs.slowdown = 0


func may_enter() -> bool:
	if inn != null and GameState.world.banned_inns.has(inn.index):
		await Ui.message(NltTexts.text(INN, TEXT_THROWN_OUT) % _host())
		return false
	return true


## Musik der Herberge (INN)
const INN_MUSIC := 3


## Gleich nach dem Betreten: in Gashok merkt sich die Herberge den Lynchmob (`game_arrested_by_patrol` oder `game_murder_pursuit_days` = 1); ist die Gruppe
## verhaftet (`game_arrested_by_patrol`), muss sie sofort eine Nacht im Schlafsaal bleiben und geht danach. In Tiefhusen mit gemietetem Zimmer und
## feindlichem Hensger (`tiefhusen_hensger_hostile`) kommt TH12.
func entered() -> void:
	var world := GameState.world
	_lynch_pending = inn != null and inn.index in GASHOK_INNS and (world.is_set(ARRESTED) or world.flag(MURDER_PURSUIT) == 1)
	if _lynch_pending and world.is_set(ARRESTED):
		Music.play_id(INN_MUSIC)   # Musik 3 (Musik, kein Geräusch); läuft meist schon
		world.inn_lodging = InnRules.Room.DORMITORY
		world.inn_days = 1
		world.inn_index = inn.index
		world.inn_map = GameState.active().map
		await _sleep_nights(1)
		_lynch_pending = false
		wants_leave = true
		return
	if await _tiefhusen_arrest():
		wants_leave = true


func icons() -> Array[int]:
	var result: Array[int] = []
	result.assign(ICONS_WITH_ROOM if GameState.rules.inn.booked_here(inn) else ICONS_NO_ROOM)
	return result


func on_icon(icon: int) -> bool:
	match icon:
		ICON_EAT:
			await eat()
		ICON_ROOM:
			await room()
		ICON_SKILL:
			await skill_action()
		ICON_MAGIC:
			await spell_action()
		ICON_SLEEP:
			await sleep()
		_:
			return false
	return true


func eat() -> void:
	var rules := _rules()
	var party := GameState.active()
	var price := rules.meal_price(party, inn)
	@warning_ignore("integer_division")
	var question := _text(TEXT_WINE_OFFER) if rules.is_siege_inn(inn) else _text(TEXT_MEAL_OFFER) % (price / 10)
	if not await Ui.confirm(question):
		return
	if price > party.money_heller:
		await Ui.message(NltTexts.text("GLOBLTXT", GLOBL_NO_MONEY))
		return
	await Ui.message(rules.eat(party, inn))


func room() -> void:
	var rules := _rules()
	var party := GameState.active()
	var world := GameState.world
	if rules.is_siege_inn(inn):
		if world.inn_lodging != InnRules.Room.NONE:
			await Ui.message(_text(TEXT_ALREADY_BOOKED))
		elif not rules.has_beds(inn):
			await Ui.message(_text(TEXT_NO_BEDS))
		elif await Ui.confirm(_text(TEXT_PROVISIONAL_BEDS)):
			if not rules.book(party, inn, InnRules.Room.DORMITORY, 1):
				await Ui.message(NltTexts.text("GLOBLTXT", GLOBL_NO_MONEY))
				return
			await Ui.message(_text(TEXT_SIEGE_ONE_NIGHT) % _host())
			await _guest_form()
			await Ui.message(_text(TEXT_GOOD_NIGHT))
		return
	# Umbuchen: die alte Buchung gilt, bis die neue bezahlt ist. Im Original war sie schon nach dem Ja weg, auch wenn die
	# Zimmerwahl dann abgebrochen wurde (das Geld kam zurück, aber Schlafen ging nicht mehr)
	var rebooking := false
	if world.inn_lodging != InnRules.Room.NONE:
		if rules.booked_here(inn):
			if not await Ui.confirm(_text(TEXT_OTHER_ROOM)):
				return
			rebooking = true
		else:
			rules.cancel(party, false)   # ein Zimmer anderswo verfällt ohne Erstattung
	var options: Array = []
	for room_type in [InnRules.Room.DORMITORY, InnRules.Room.SINGLE, InnRules.Room.SUITE]:
		options.append(_text(TEXT_ROOM_OPTIONS + room_type - 1) % rules.room_price(room_type, inn))
	var choice := await Ui.choose(_text(TEXT_WHICH_ROOM), options)
	if choice < 0:
		return
	var days := await Ui.number(_text(TEXT_HOW_MANY_DAYS), 0, rules.max_days())
	if days == Ui.CANCELLED or days < 1:
		return
	var old := [world.inn_lodging, world.inn_days, world.inn_index, world.inn_map, world.inn_paid]
	if rebooking:
		rules.cancel(party, true)
	if not rules.book(party, inn, choice + 1, days):
		if rebooking:
			# zu wenig Geld auch mit der Erstattung: die alte Buchung bleibt, wie sie war
			GameState.rules.trade.pay(party, old[4])
			world.inn_lodging = old[0]
			world.inn_days = old[1]
			world.inn_index = old[2]
			world.inn_map = old[3]
			world.inn_paid = old[4]
		await Ui.message(NltTexts.text("GLOBLTXT", GLOBL_NO_MONEY))
		return
	# Wer in Gashok nach der Asche (`gashok_ashes_seen`) ein Zimmer nimmt, meldet das Ritual an (`gashok_ritual_state` := 1, G16)
	if inn.index in GASHOK_INNS and world.is_set(ASHES_SEEN) and world.flag(RITUAL) == 0:
		world.set_flag(RITUAL, 1)
	await _guest_form()
	await Ui.message(_text(TEXT_GOOD_NIGHT))
	if await _tiefhusen_arrest():
		wants_leave = true


## A97 (LE-2): In Lowangen legt der Wirt beim ersten Zimmer jedem Gast ein Gästeblatt vor
func _guest_form() -> void:
	if Settings.rules.no_extra_probes or GameState.active().map != InnDSA2.SIEGE_TOWN \
			or GameState.world.is_set(GUEST_FORM_FLAG):
		return
	await _run_event(LOWANGEN_EVENTS, GUEST_FORM_EVENT)


## Talent anwenden: ein Held, dann `SkillUse` (hier mit Alchemie); zehn Minuten. Liefert
## es −1 (auch für einen Helden, der nicht handeln kann, F16), wirft der Wirt die Gruppe hinaus und
## lässt sie nie wieder herein.
func skill_action() -> void:
	var hero := await choose_hero(_text(TEXT_WHICH_SKILL_HERO))
	if hero != null:
		var place := SkillUse.Place.new()
		place.building = BuildingEntrance.Type.INN
		place.lodging = MagicRules.Lodging.new()
		place.lodging.inn = true
		place.lodging.days = GameState.world.inn_days if _rules().booked_here(inn) else -1
		place.lodging.quality = _rules().sleep_quality(inn)
		if await SkillUse.use(hero, place) == SkillUse.FAILED:
			GameState.world.banned_inns[inn.index] = true
			wants_leave = true
	World.clock.advance(SKILL_SECONDS)
	# Geldscheißer (B-69): Ist der Brauer allein davongelaufen, springt das Spiel zur nächsten Gruppe
	await GroupChoices.leave_empty_group()


## Magie anwenden: nur Zauberkundige, je Rast einmal der Stabzauber
func spell_action() -> void:
	var hero := await choose_hero(_text(TEXT_WHICH_MAGIC_HERO), true)
	if hero == null:
		return
	if not hero.is_spellcaster():
		await Ui.message(_text(TEXT_GIFTED_ONLY))
	elif hero.rest_spent:
		await Ui.message(_text(TEXT_MAGIC_SPENT))
	elif await GameState.rules.magic.magic_menu(hero):
		hero.rest_spent = true
		World.clock.advance(MAGIC_SECONDS)


func sleep() -> void:
	var rules := _rules()
	var party := GameState.active()
	if not rules.booked_here(inn) or not await Ui.confirm(_text(TEXT_REALLY_SLEEP)):
		return
	World.needs.slowdown = 1
	if rules.is_siege_inn(inn):
		await _siege_night(rules, party)
	else:
		var nights := 1
		var days := GameState.world.inn_days
		if days > 1:
			nights = await Ui.number(_text(TEXT_HOW_MANY_NIGHTS), 1, days)
		await _sleep_nights(nights)
	World.needs.slowdown = 0


## `nights` Nächte schlafen: bis Mitternacht, dann in Gashok Lynchmob (G17) bzw. Ritual (G16), sonst der Traum der
## ersten Nacht (W4), weiter bis 8 Uhr, Erholung
func _sleep_nights(nights: int) -> void:
	var rules := _rules()
	var party := GameState.active()
	World.needs.slowdown = 1
	for night in maxi(0, nights):
		var bonus := 0
		var days_before := GameState.world.inn_days
		var date_before := World.clock.day
		# Stunde, zu der die Nachtruhe beginnt (Ereignis G16 Gashok: das Ritual nur ab 8 Uhr)
		GameState.world.set_flag(REST_START_FLAG, World.clock.hour())
		if await _sleep_until(true):
			break
		# erst den Tageswechsel (z. B. `game_murder_pursuit_days` −1), dann das Ereignis der Nacht
		await World.event_clock.flush()
		var midnight := _midnight_event()
		if not midnight.is_empty():
			await _run_event(GASHOK_EVENTS, midnight, {"kind": "inn_night", "event": midnight,
				"nights_left": nights - night - 1})
			if midnight == "gashok.G17":
				# nach dem Lynchmob verlässt die Gruppe die Herberge
				_lynch_pending = false
				wants_leave = true
				break
		elif await _dream():
			bonus = DREAM_SLEEP_MALUS
		if await _sleep_until(false):
			break
		# Erst nach Mitternacht schlafen gegangen: Die Nacht zählt trotzdem als ein Tag des Zimmers (sonst ging mit einem
		# Tag eine zweite Nacht, Playtest PT14)
		if World.clock.day == date_before and GameState.world.inn_days == days_before:
			rules.use_up_day(GameState.world)
		await _sleep_messages(func(messages: Array[String]) -> void: rules.night(party, inn, bonus, messages))
	World.needs.slowdown = 0


## Das Ereignis um Mitternacht in den Gashoker Herbergen: der Lynchmob, wenn er beim Betreten fällig war oder `game_murder_pursuit_days`
## inzwischen 1 ist; sonst das angemeldete Ritual (`gashok_ritual_state` ≥ 1, Deregorn lebt); "" = keins (dann der Traum)
func _midnight_event() -> String:
	var world := GameState.world
	if inn == null or not inn.index in GASHOK_INNS:
		return ""
	if _lynch_pending or world.flag(MURDER_PURSUIT) == 1:
		return "gashok.G17"
	if world.flag(RITUAL) >= 1 and world.flag(DEREGORN) != 0xFF:
		return "gashok.G16"
	return ""


## TH12: in Tiefhusen mit gemietetem Zimmer, wenn Hensger feindlich ist; liefert, ob es lief (dann geht die Gruppe)
func _tiefhusen_arrest() -> bool:
	var world := GameState.world
	if not world.is_set(HENSGER_HOSTILE) or MapLoader.place_of(GameState.active().map) != TIEFHUSEN \
			or world.inn_lodging == InnRules.Room.NONE or world.inn_days < 1:
		return false
	await _run_event(TIEFHUSEN_EVENTS, "tiefhusen.TH12", {"kind": "leave"})
	return true


func _run_event(path: String, event_id: String, after := {}) -> void:
	var file: Variant = load(path)
	if not file is EditorFile:
		return
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(file, event_id, heroes[0] if not heroes.is_empty() else null)
	runner.after = after
	await runner.run()


## Eine Nacht in Lowangen: Diebe nachts (bis Mitternacht geschlafen) oder morgens
func _siege_night(rules: InnRules, party: Party) -> void:
	var roll := rules.dice.about(I18n.t("Diebe in der belagerten Herberge (nachts bis %d, morgens bis %d)") % [InnDSA2.NIGHT_THEFT_BELOW - 1, InnDSA2.MORNING_THEFT_BELOW - 1]).roll(100)
	_advance_past_midnight()
	var robbed := rules.night_theft(party, roll)
	_advance_until_morning()
	# die belagerte Herberge setzt die Rastmarken nicht zurück
	await _sleep_messages(func(messages: Array[String]) -> void: rules.night(party, inn, 0, messages, false))
	if robbed.is_empty():
		robbed = rules.morning_theft(party, roll)
	if not robbed.is_empty():
		await Ui.message(robbed)


## Die Zeit läuft beim Schlafen sichtbar ab (bis Mitternacht, dann bis 8 Uhr): je Bild eine
## Viertelstunde mal `Settings.sleep_speed`. Bei einem Tastendruck oder Mausklick fragt INN 73 „Schlafen wirklich unterbrechen?“;
## bei Ja endet das Schlafen ohne Erholung dieser Nacht und aller weiteren (liefert true).
func _sleep_until(midnight: bool) -> bool:
	var tree := Ui.get_tree()
	while Input.is_anything_pressed():   # den Klick, der „Schlafen“ gewählt hat, nicht mitzählen
		await tree.process_frame
	while World.clock.hour() >= WAKE_HOUR if midnight else World.clock.hour() < WAKE_HOUR:
		var rest := Clock.DAY_SECONDS - World.clock.time_seconds if midnight \
				else WAKE_HOUR * Clock.HOUR_SECONDS - World.clock.time_seconds
		World.clock.advance(clampi(roundi(SLEEP_STEP_SECONDS * Settings.sleep_speed), 1, rest))
		await tree.process_frame
		if Input.is_anything_pressed() and await Ui.confirm(_text(TEXT_INTERRUPT)):
			return true
	return false


## Stundenweise weiter, bis Mitternacht vorbei ist, ohne Unterbrechung (belagerte Herbergen)
func _advance_past_midnight() -> void:
	while World.clock.hour() >= WAKE_HOUR:
		World.clock.advance(Clock.HOUR_SECONDS)


## Stundenweise weiter bis 8 Uhr
func _advance_until_morning() -> void:
	while World.clock.hour() < WAKE_HOUR:
		World.clock.advance(Clock.HOUR_SECONDS)


## Die Meldungen der Nacht (Regeneration) in einem Fenster
func _sleep_messages(sleep_night: Callable) -> void:
	var messages: Array[String] = []
	sleep_night.call(messages)
	if not messages.is_empty():
		await Ui.message("\n".join(messages))


## Der Traum der ersten Herbergsnacht (W4): einmal im Spiel
func _dream() -> bool:
	var world := GameState.world
	if world.is_set(DREAM_SEEN_2):
		return false
	if CutscenePlayer.exists(DREAM_CUTSCENE) and SceneRouter.slot != null:
		# Zwischensequenz mit Untertiteln über die Bildmarken (wie das Ereignis W4)
		await Ui.cutscene(DREAM_CUTSCENE)
	else:
		for line in DREAM_LINES:
			var text := NltTexts.text(DREAM_TEXTS, line)
			if not text.is_empty():
				Audio.play_speech(DREAM_VOICE_FIRST + line if line < 6 else DREAM_VOICE_SECOND + line - 6)
				await Ui.message(text)
	world.add_diary(NltTexts.text(DREAM_TEXTS, DREAM_DIARY))
	world.set_flag(DREAM_SEEN_2, 1)
	world.set_flag(DREAM_SEEN, 1)
	return true


func _host() -> String:
	return _text(TEXT_HOST_FEMALE if inn != null and inn.owner_gender == BuildingData.OwnerGender.FEMALE
		else TEXT_HOST_MALE)


func _rules() -> InnRules:
	return GameState.rules.inn


func _text(index: int) -> String:
	return NltTexts.text(INN, index)
