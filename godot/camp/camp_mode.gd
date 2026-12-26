class_name CampMode
extends Node
## Spielmodus Lager in der Wildnis (G10.7, `docs/regeln/REISE.md` §8, Lagermodul): im Rahmen
## der Erkundung mit den Heldenportraits läuft statt der 3D-Ansicht die Lager-Animation (CAMP1.BOB von
## 8 bis 18 Uhr, sonst CAMP2.BOB). Das Menü sind wie im Original die Icons in den Sockeln
## (Handlungen 69, Talent 25, Magie 11, Disk 40, Gruppe 51, Schlafen 17, alte Einstellungen 71, tagsüber
## Weiterreisen 50; „Handlungen“ wechselt zu Wachen 9, Vorräte 16, Kräuter 20, Plan löschen 70, Zurück 8).
## Rechtsklick bzw. Bild↑ (auch ein Klick ins Bild) öffnet dieselben Punkte als Liste „Lager-Optionen“;
## Esc das Spielmenü.
##
## - Handlungen ausführen: Wachen einteilen, Vorräte auffüllen (höchstens zwei Versuche),
##   Kräuter suchen, die alten Einstellungen löschen; „alte Einstellungen ausführen“ wiederholt sie.
## - Talent anwenden, Magie anwenden (je Rast einmal der Stabzauber), Disk-Optionen (Spielmenü).
## - Schlafen bis 8 Uhr: Wachen können einschlafen (KK-Probe), nachts droht ein Vorfall; hält in seiner
##   Schicht jemand Wache, weckt sie jeden anderen mit 30 % (CAMP 45–48), Schlafende kommen im
##   Lagergefecht erst in der zweiten Runde und noch schlafend aufs Brett –
##   ein Lagergefecht nach Landschaft mit gekürzter Gegnerzahl (danach geht die Nacht weiter; geflohen:
##   Gepäck durchwühlt; verloren: Spielende) oder ein anderes Nachtereignis; dann die Nacht nach
##   `Ruleset.rest.camp_night`. Die Zeit läuft dabei sichtbar ab (`night_ms_per_hour`). Danach endet das Lager
##   wie mit „Weiterreisen“ (Schlafen liefert 1), außer die Gruppe ist erschöpft (CAMP 112).
## - Weiterreisen nur tagsüber (8 bis 18 Uhr), nicht in erschöpftem Zustand (CAMP 112).
## Beim Lagerbeginn essen und trinken die Hungrigen und Durstigen. Die nächtlichen Besucher und
## ihre Folgen am Morgen sind Ereignisse der Art `camp_night` (`reise_lager.devt`, G10.8b). Gruppen-Optionen:
## `group_choices` (G5.6).
##
## **Lager in Stadt und Dungeon** (G5.7, `kind`; Modus 1/2, Gebäudecode 9/10, Hintergrund CAMP3/CAMP4.BOB):
## Menü mit Wachen 9, Talent 25, Magie 11, Schlafen 17, mit Gast NPC entlassen 66, Lager abbrechen 8 – ohne
## Vorräte, Kräuter, Disk und Gruppen-Optionen. Den nächtlichen Vorfall bestimmt die Lagerregel der Kartenszene
## (`CampZone`, Chance und Art): in der Stadt ein Dieb, im Dungeon ein Lagerkampf nach Tabelle:
## das Lager endet, der dynamische Kampf 171 (`DynamicFight`) beginnt auf dem Feld, Schlafende kommen in Runde 1 dazu.
## Nach der Nacht steht die Gruppe wieder auf ihrem Feld.

## Gebäudecode des Wildnislagers (8): so steht das Lager im Spielstand
const CAMP_BUILDING := 8
## Schlafbonus eines Ereignisses für die nächste Lagernacht (FK3, Knoten „Rasten“), danach wieder 0
const SLEEP_BONUS_FLAG := &"camp_sleep_bonus"
## A97 (T-39): Ausgang eines Überfalls vor dem Kampf (Ereignis `Ueberfall-Hunde`)
const RAID_OUTCOME_FLAG := &"camp_raid_outcome"
const RAID_CALMED := 1
const RAID_ENRAGED := 2
## Lager in der Stadt bzw. im Dungeon (Modus 1/2, Gebäudecode 9/10; G5.7)
const TOWN_CAMP_BUILDING := 9
const DUNGEON_CAMP_BUILDING := 10
enum Kind { WILD, TOWN, DUNGEON }
const KIND_BUILDINGS := {Kind.WILD: CAMP_BUILDING, Kind.TOWN: TOWN_CAMP_BUILDING, Kind.DUNGEON: DUNGEON_CAMP_BUILDING}
## Hintergrund in der Stadt und im Dungeon
const BOB_TOWN := "CAMP3"
const BOB_DUNGEON := "CAMP4"
## Animationen tagsüber (8 bis 18 Uhr) und nachts
const BOB_DAY := "CAMP1"
const BOB_NIGHT := "CAMP2"
const DAY_HOURS := Vector2i(8, 18)
const BOB_SCALE := 2
## Merker der Schlafqualität der nächsten Nacht (`game_sleep_quality_modifier`, `RestRules.CampNight.course`)
const SLEEP_FLAG := &"game_sleep_quality_modifier"
## Höchstens zwei Versuche, die Vorräte aufzufüllen
const SUPPLY_TRIES := 2
## Zeit: Talent 10, Magie 30 Minuten, Vorräte eine Stunde
const SKILL_SECONDS := 10 * 60
const MAGIC_SECONDS := 30 * 60
const SUPPLY_SECONDS := 60 * 60
## Nach einem Vorfall zählt die Nacht als gestört („Zahleneingabe“ 3, `CampNight.entered`)
const INCIDENT_ENTERED := 3
## Stadt und Dungeon: Nach einem Dieb oder einem ausgebliebenen Lagerkampf wird die Nacht nicht abgerechnet (keine Erholung)
const NIGHT_LOST := -1
## Stadt und Dungeon: So viele Stunden schläft die Gruppe mindestens
const MIN_SLEEP_HOURS := 3
## In dieser Schicht (die zweite) stillt der Vampir seinen Hunger
const VAMPIRE_SHIFT := 1
const SHIFTS := 3
## CAMP.LTX
const CAMP := "CAMP"
const TEXT_MENU := 1
const TEXT_GUARDS := 2
const TEXT_SUPPLIES := 3
const TEXT_SKILL := 4
const TEXT_MAGIC := 5
const TEXT_HERBS := 6
const TEXT_SLEEP := 7
const TEXT_CONTINUE := 8
const TEXT_WHICH_SKILL := 9
const TEXT_NO_GUARD := 10
const TEXT_WHICH_GUARD := 11
const TEXT_WHICH_SUPPLIES := 14
const TEXT_ALREADY_HUNTED := 15
const TEXT_NO_MORE_TRIES := 20
const TEXT_WHICH_HERBS := 21
const TEXT_ALREADY_HERBS := 22
const TEXT_HERB_HOURS := 23
const TEXT_REALLY_SLEEP := 27
const TEXT_SLEEP_HOURS := 31
const TEXT_MAGIC_SPENT := 29
const TEXT_WHICH_MAGIC := 32
const TEXT_DISK := 35
const TEXT_BACK := 40
const TEXT_GUARD_ASLEEP := 44
const TEXT_GUARD_NOTHING := 49
const TEXT_CANNOT_TRAVEL := 112
const TEXT_SNIFFING := 113
## Nächtliche Besucher: nur vor 8 bzw. ab 20 Uhr; hält jemand Wache, nur bei W100 < 70
const VISITOR_HOURS := Vector2i(8, 20)
const VISITOR_AWAKE_ROLL := 70
## Flucht aus dem Lagergefecht: die Gruppe (114, 115) bzw. ein Held (116) flieht, das Gepäck ist durchwühlt (117)
const TEXT_FLED_PARTY := 114
const TEXT_FLED_PARTY_BACK := 115
const TEXT_FLED_HERO := 116
const TEXT_LUGGAGE := 117
## Die Flucht kostet eine Stunde
const FLIGHT_SECONDS := 60 * 60
## Echtzeit je Spielstunde, während die Nacht abläuft (sie rückt stundenweise vor und zeichnet die Anzeige neu)
const NIGHT_MS_PER_HOUR := 500
const TEXT_ACTIONS := 124
const TEXT_CLEAR_PLAN := 125
const TEXT_REPEAT_PLAN := 126
const TEXT_WHAT_TO_DO := 127
const TEXT_PLAN_INVALID := 128
## INN 27: nur für Zauberkundige
const INN_GIFTED_ONLY := 27
## Wecken: „%s weckt “, „ und “, „Was ist denn los?“, „Ich glaube, ich habe was gehört!“
const TEXT_WAKES := 45
const TEXT_WAKES_AND := 46
const TEXT_WHATS_UP := 47
const TEXT_HEARD := 48
## Debug-Befehl `campnight`: ruhig, Nachtereignis ohne Wecken, Kampf ohne Wecken, Wecken ohne Kampf, Wecken mit Kampf
const DEBUG_NIGHTS := {"quiet": "kein Vorfall", "event": "Vorfall ohne Kampf, niemand geweckt",  # NO_TRANSLATE
	"fight": "Lagergefecht, niemand geweckt", "wake": "die Wache weckt alle, kein Kampf",  # NO_TRANSLATE
	"wake_fight": "die Wache weckt alle, dann Lagergefecht",  # NO_TRANSLATE
	"nightmare": "der Nachtalp kommt, niemand geweckt"}  # NO_TRANSLATE

## Fund an den Handelnden (PT39, eigene Texte): an die Gefährten übergeben, alle voll, Rest bleibt liegen
const TEXT_PASSED_HERBS := "%s Inventar ist voll, die Kräuter wurden an %s Gefährten übergeben."  # TR
const TEXT_PASSED_PROVISIONS := "%s Inventar ist voll, der Proviant wurde an %s Gefährten übergeben."  # TR
const TEXT_ALL_FULL := "Alle Inventare sind voll. Etwas wegwerfen, um Platz für den Fund zu schaffen?"  # TR
const TEXT_LEFT_BEHIND := "Für den Rest des Funds ist kein Platz, er bleibt zurück."  # TR
## Claudibus auf dem Lager (A97, CL-1): der Vorfall bleibt draußen
const TEXT_SEAL_HOLDS := "Einmal in der Nacht drückt etwas von außen gegen die Grenze Eures Lagers. Erst vorsichtig, dann mit Anlauf. Dann überlegt es sich das und geht, und es klingt beleidigt."
const TEXT_GROUP := 36
## Lager in Stadt und Dungeon: „Lager abbrechen“
const TEXT_BREAK_CAMP := 30
## Gruppen-Optionen: Gruppe aufteilen, Gruppen vereinen, Nächste Gruppe, Zurück, Sperrhinweis beim
## Freiräumen, NPC entlassen, Rückfrage dazu
const TEXT_GROUP_SPLIT := 37
const TEXT_GROUP_MERGE := 38
const TEXT_GROUP_NEXT := 39
const TEXT_GROUP_BACK := 40
const TEXT_GROUP_CLEARING := 118
const TEXT_GROUP_DISMISS := 119
const TEXT_GROUP_LEAVE_NPC := 123

enum Action { ACTIONS, SKILL, MAGIC, DISK, GROUP, SLEEP, REPEAT_PLAN, CONTINUE, GUARDS, DISMISS_NPC, BREAK_CAMP }
enum Plan { GUARDS, SUPPLIES, HERBS, CLEAR_PLAN, BACK }
## Icons (ICONS.NVF) und Texte (CAMP) der Menüpunkte, in der Reihenfolge des Originals
const ACTION_ICONS := {Action.ACTIONS: 69, Action.SKILL: 25, Action.MAGIC: 11, Action.DISK: 40, Action.GROUP: 51,
	Action.SLEEP: 17, Action.REPEAT_PLAN: 71, Action.CONTINUE: 50, Action.GUARDS: 9, Action.DISMISS_NPC: 66,
	Action.BREAK_CAMP: 8}
const ACTION_TEXTS := {Action.ACTIONS: TEXT_ACTIONS, Action.SKILL: TEXT_SKILL, Action.MAGIC: TEXT_MAGIC,
	Action.DISK: TEXT_DISK, Action.GROUP: TEXT_GROUP, Action.SLEEP: TEXT_SLEEP, Action.REPEAT_PLAN: TEXT_REPEAT_PLAN,
	Action.CONTINUE: TEXT_CONTINUE, Action.GUARDS: TEXT_GUARDS, Action.DISMISS_NPC: TEXT_GROUP_DISMISS,
	Action.BREAK_CAMP: TEXT_BREAK_CAMP}
const PLAN_ICONS := {Plan.GUARDS: 9, Plan.SUPPLIES: 16, Plan.HERBS: 20, Plan.CLEAR_PLAN: 70, Plan.BACK: 8}
const PLAN_TEXTS := {Plan.GUARDS: TEXT_GUARDS, Plan.SUPPLIES: TEXT_SUPPLIES, Plan.HERBS: TEXT_HERBS,
	Plan.CLEAR_PLAN: TEXT_CLEAR_PLAN, Plan.BACK: TEXT_BACK}

## Die alten Einstellungen (Wachen je Schicht, Vorräte, Kräuter mit Stunden), über Lager hinweg – im Spielstand
## (`WorldState.camp_plan`)
static var plan: Dictionary:
	get:
		return GameState.world.camp_plan
## Ereignisse der Art `camp_night` je Phase („night“, „morning“): `[Pfad, EditorFlow]`, einmal gelesen
static var _camp_events := {}
## Debug (`campnight`): die Nächte vorgeben statt auswürfeln – "" würfeln, sonst einer von `DEBUG_NIGHTS`
static var debug_night := ""
## Echtzeit je Spielstunde beim Schlafen; Prüfläufe setzen 0 (die Zeit springt)
static var night_ms_per_hour := NIGHT_MS_PER_HOUR

## Rückfragen des Lagers (`Ui.dialogs`; Prüfläufe setzen eine Antwortliste ein, G18.10)
var ui: Dialogs = Ui.dialogs
## Wachen je Schicht (null = keine)
var guards: Array[Hero] = [null, null, null]
## Der letzte Vorfall im Stadtlager war ein Überfall (A50 modern) und kein Dieb
var _raided := false
## Wildnis, Stadt oder Dungeon (`configure` mit `kind`, sonst nach dem Gebäudecode der Gruppe)
var kind := Kind.WILD
## Der Lagerkampf auf dem Feld des Lagers, sobald die Erkundung wieder steht (dynamischer Kampf 171)
static func _fight_after_camp(fight_groups: Array, asleep: Array, tactics: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i in 3:
		await tree.process_frame
	var scene := DynamicFight.scene_here(fight_groups)
	if scene == null:
		CampLog.line("Lagerkampf: kein Kampfbrett (keine Dungeonkarte), gilt als gewonnen")
		return
	var sleeping: Array[Hero] = []
	sleeping.assign(asleep)
	await SceneRouter.fight(DynamicFight.NUMBER, {"scene": scene, "sleeping_heroes": sleeping, "tactics": tactics})


## Die Lagerregel am Standort (einmal gelesen, `camp_zone`)
var _zone: CampZone
var _supply_tries := 0
var _new_camp := false
var _menu_open := false
## Die Sockel zeigen das Untermenü „Handlungen ausführen“
var _in_actions := false
## Ein Menüpunkt läuft gerade (weitere Klicks warten)
var _busy := false
## Der Beginn des Lagers läuft (Essen, Rest der Nacht nach einem Kampf)
var _starting := true

@onready var _bob: BobPlayer = %Bob
@onready var _view: Control = %View
@onready var _hud: Hud = get_node_or_null("Hud")


## `new`: das Lager wird gerade aufgeschlagen (Essen beim Lagerbeginn)
func configure(options: Dictionary) -> void:
	_new_camp = options.get("new", false)
	kind = options.get("kind", kind_of(GameState.active()))


## Musik des Lagers (CAMP)
const CAMP_MUSIC := 11


func _ready() -> void:
	GameState.active().building = KIND_BUILDINGS[kind]
	# Musik 11 (CAMP) wie im Lagermenü des Originals; Reise und Erkundung setzen danach wieder ihre eigene
	Music.play_id(CAMP_MUSIC)
	# Umgebungsgeräusche: in der Wildnis nach Wetter mit Wolfsgeheul in der Nacht, sonst die des Orts
	Ambience.set_source(self, func() -> String:
		if kind == Kind.WILD:
			return Ambience.travel_kind(true)
		var map := GameState.active().map
		return Ambience.location_kind(map, int(MapLoader.info(map).get("place", SkyState.Place.DUNGEON)) as SkyState.Place))
	_bob.show_in(_view.size, _background(), BOB_SCALE)
	_view.gui_input.connect(_on_view_input)
	if _hud != null:
		_hud.icon_pressed.connect(_on_icon)
	_show_icons()
	_start.call_deferred()


func map_name() -> String:
	return TravelMode.MAP_NAME if kind == Kind.WILD else GameState.active().map


## Die Lagerart der Gruppe nach ihrem Gebäudecode (Wildnis, Stadt, Dungeon)
static func kind_of(party: Party) -> Kind:
	return Kind.TOWN if party.building == TOWN_CAMP_BUILDING else Kind.DUNGEON if party.building == DUNGEON_CAMP_BUILDING \
		else Kind.WILD


## Lagert die Gruppe (Wildnis, Stadt oder Dungeon)?
static func is_camp(party: Party) -> bool:
	return party.building in KIND_BUILDINGS.values()


func _background() -> String:
	match kind:
		Kind.TOWN:
			return BOB_TOWN
		Kind.DUNGEON:
			return BOB_DUNGEON
	return BOB_DAY if _day() else BOB_NIGHT


func _exit_tree() -> void:
	CampLog.end("Lager verlassen (Moduswechsel)")
	if _zone != null:
		_zone.free()


func _start() -> void:
	await _begin()
	_starting = false


func _begin() -> void:
	if GameState.world.camp_pending_night.has("fight"):
		GameState.world.camp_pending_night.erase("fight")
		CampLog.begin("Lager nach dem Lagergefecht (%s)" % FightScreen.TEXT_RESULTS.get(SceneRouter.last_fight_result, "?"))
		await after_fight(SceneRouter.last_fight_result)
	else:
		CampLog.begin("Lager aufgeschlagen" if _new_camp else "Lager")
		log_state("Beim Aufschlagen")
	if TravelPlaces.is_game_over():
		CampLog.end("Spielende")   # den Bildschirm zeigt `GameOver` (G13.2)
		return
	if not GameState.world.camp_pending_night.is_empty():
		await _finish_night()
		if kind == Kind.WILD:
			await continue_travel()
		else:
			leave_camp()   # Stadtlager nach einem Überfall (G16.1)
		return

	elif _new_camp and kind == Kind.WILD:
		var messages: Array[String] = []
		GameState.rules.camp.arrival_meal(_heroes(), messages)
		for message in messages:
			await ui.message(message)
	_show_icons()


## Klick ins Bild oder Rechtsklick bzw. Bild↑: die Menüpunkte als Liste
func _on_view_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_open_list()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_PAGEUP:
		_open_list()


func _open_list() -> void:
	if _menu_open or _busy or not InputManager.is_active(InputManager.Context.CAMP):
		return
	if _in_actions:
		actions_menu()
	else:
		menu()


## Die Menüpunkte des Lagers in der Reihenfolge des Originals; „Weiterreisen“ nur tagsüber (8 bis 18 Uhr)
func actions() -> Array[Action]:
	if kind != Kind.WILD:
		# Lager in Stadt und Dungeon: Wachen, Talent, Magie, Schlafen, mit Gast „NPC entlassen“, Lager abbrechen
		var town: Array[Action] = [Action.GUARDS, Action.SKILL, Action.MAGIC, Action.SLEEP]
		if GameState.guest != null and GameState.guest in GameState.active_heroes():
			town.append(Action.DISMISS_NPC)
		town.append(Action.BREAK_CAMP)
		return town
	var result: Array[Action] = [Action.ACTIONS, Action.SKILL, Action.MAGIC, Action.DISK, Action.GROUP, Action.SLEEP,
		Action.REPEAT_PLAN]
	if _day():
		result.append(Action.CONTINUE)
	return result


## Die Sockel: Lagermenü bzw. „Handlungen ausführen“
func _show_icons() -> void:
	if _hud == null or not is_inside_tree():
		return
	var icons: Array[int] = []
	var texts: Array[String] = []   # Tooltips (PT59): die Menüpunkte des Originals
	if _in_actions:
		icons.assign(PLAN_ICONS.values())
		texts.assign(PLAN_ICONS.keys().map(func(entry: Plan) -> String: return _text(PLAN_TEXTS[entry])))
	else:
		icons.assign(actions().map(func(action: Action) -> int: return ACTION_ICONS[action]))
		texts.assign(actions().map(func(action: Action) -> String: return _text(ACTION_TEXTS[action])))
	_hud.set_icons(icons, texts)


## Klick auf ein Icon: der Menüpunkt (bzw. das Untermenü)
func _on_icon(icon: int) -> void:
	if _busy or _menu_open or not InputManager.is_active(InputManager.Context.CAMP):
		return
	_busy = true
	if _in_actions:
		await _do_plan(PLAN_ICONS.find_key(icon))
	elif ACTION_ICONS.find_key(icon) == Action.ACTIONS:
		_in_actions = true
	elif ACTION_ICONS.find_key(icon) != null:
		await _do_action(ACTION_ICONS.find_key(icon))
	_busy = false
	_show_icons()


## Das Menü „Lager-Optionen“ als Liste: ein Punkt, dann wieder die Icons
func menu() -> void:
	if _menu_open:
		return
	_menu_open = true
	var shown := actions()
	var index: int = await ui.choose(_text(TEXT_MENU), shown.map(func(action: Action) -> String:
		return _text(ACTION_TEXTS[action])))
	_menu_open = false
	if index < 0:
		return
	_busy = true
	if shown[index] == Action.ACTIONS:
		_busy = false
		await actions_menu()
		return
	await _do_action(shown[index])
	_busy = false
	_show_icons()


## Einen Menüpunkt ausführen
func _do_action(action: Action) -> void:
	match action:
		Action.SKILL:
			await skill_action()
		Action.MAGIC:
			await spell_action()
		Action.DISK:
			var game_menu := get_tree().root.find_child("GameMenu", true, false) as GameMenu
			if game_menu != null:
				game_menu.open()
		Action.GROUP:
			await group_choices()
		Action.GUARDS:
			await assign_guards()
		Action.DISMISS_NPC:
			var npc := GameState.guest
			if npc != null and await ui.confirm(NltTexts.format(_text(TEXT_GROUP_LEAVE_NPC), [npc.character_name])):
				await EventHeroes.dismiss_companion()
		Action.BREAK_CAMP:
			leave_camp()
		Action.SLEEP:
			await sleep()
		Action.REPEAT_PLAN:
			await repeat_plan()
		Action.CONTINUE:
			await continue_travel()


## Gruppen-Optionen: Aufteilen; Nächste Gruppe, wenn es mehrere gibt; Vereinen, wenn eine andere Gruppe
## hier lagert; NPC entlassen, wenn ein Gast dabei ist; Zurück. Nicht, solange die Gruppe den Weg freiräumt
## (Reisezustand 4/6). Nach dem Wechsel auf eine Gruppe, die nicht lagert, endet das Lager (`GroupChoices.enter`).
func group_choices() -> void:
	var state := GameState.world.flag(TravelPlaces.STATE_FLAG)
	if state == TravelPlaces.STATE_BUILDING or state == TravelPlaces.STATE_CONTINUE:
		await ui.message(_text(TEXT_GROUP_CLEARING))
		return
	while true:
		var options: Array[int] = [TEXT_GROUP_SPLIT]
		if GameState.used_groups().size() > 1:
			options.append(TEXT_GROUP_NEXT)
		if not GroupChoices.groups_here().is_empty():
			options.append(TEXT_GROUP_MERGE)
		var npc := GameState.guest if GameState.guest != null and GameState.guest in GameState.active_heroes() else null
		if npc != null:
			options.append(TEXT_GROUP_DISMISS)
		options.append(TEXT_GROUP_BACK)
		var index: int = await ui.choose(_text(TEXT_GROUP), options.map(func(text: int) -> String: return _text(text)))
		match options[index] if index >= 0 else TEXT_GROUP_BACK:
			TEXT_GROUP_SPLIT:
				await GroupChoices.split(ui)
				CampLog.line("Gruppe aufgeteilt: %s" % _names(_heroes()))
			TEXT_GROUP_NEXT:
				var target := await GroupChoices.switch(ui)
				if target >= 0:
					CampLog.line("Auf Gruppe %d umgeschaltet" % (target + 1))
					GroupChoices.enter(target)
					return
			TEXT_GROUP_MERGE:
				await GroupChoices.merge(ui)
				CampLog.line("Gruppen vereint: %s" % _names(_heroes()))
			TEXT_GROUP_DISMISS:
				if await ui.confirm(NltTexts.format(_text(TEXT_GROUP_LEAVE_NPC), [npc.character_name])):
					await EventHeroes.dismiss_companion()
			_:
				return


## „Handlungen ausführen“ als Liste („Was wollt Ihr unternehmen?“); die Sockel zeigen dabei
## die Icons des Untermenüs
func actions_menu() -> void:
	if _menu_open:
		return
	_menu_open = true
	_in_actions = true
	_show_icons()
	var options: Array[Plan] = [Plan.GUARDS, Plan.SUPPLIES, Plan.HERBS, Plan.CLEAR_PLAN, Plan.BACK]
	var index: int = await ui.choose(_text(TEXT_WHAT_TO_DO), options.map(func(option: Plan) -> String:
		return _text(PLAN_TEXTS[option])))
	_menu_open = false
	_busy = true
	await _do_plan(options[index] if index >= 0 else Plan.BACK)
	_busy = false
	_show_icons()


## Einen Punkt aus „Handlungen ausführen“; danach (und mit „Zurück“) wieder das Lagermenü
func _do_plan(option: Variant) -> void:
	_in_actions = false
	match option:
		Plan.GUARDS:
			await assign_guards()
		Plan.SUPPLIES:
			await supplies()
		Plan.HERBS:
			await herbs()
		Plan.CLEAR_PLAN:
			plan.clear()


## Wachen einteilen: je Schicht ein Held; Abbruch beendet die Einteilung wie im Original, spätere Schichten
## bleiben dann ohne Wache. Deshalb reicht es, beim nächtlichen Vorfall die erste Wache zu prüfen.
func assign_guards(planned: Array = []) -> void:
	for hero in _heroes():
		hero.guard_shifts = 0
	guards = [null, null, null]
	var candidates: Array[Hero] = []
	candidates.assign(_heroes().filter(func(hero: Hero) -> bool: return hero.can_act()))
	if candidates.is_empty():
		await ui.message(_text(TEXT_NO_GUARD))
		return
	for shift in SHIFTS:
		var hero: Hero = null
		if not planned.is_empty():
			hero = GameState.hero_by_name(planned[shift]) if planned[shift] != "" else null
		else:
			var index: int = await ui.choose(NltTexts.format(_text(TEXT_WHICH_GUARD), [shift + 1]),
				candidates.map(func(candidate: Hero) -> String: return candidate.character_name))
			hero = candidates[index] if index >= 0 else null
		if hero == null or not hero in candidates:
			break
		guards[shift] = hero
		hero.guard_shifts += 1
	plan["guards"] = guards.map(func(hero: Hero) -> String: return hero.character_name if hero != null else "")
	CampLog.line("Wachen eingeteilt: %s" % _names(guards))


## Vorräte auffüllen: höchstens zwei Versuche je Lager, je Held einmal, eine Stunde
func supplies(planned_hero: Hero = null) -> void:
	if _supply_tries >= SUPPLY_TRIES:
		await ui.message(_text(TEXT_NO_MORE_TRIES))
		return
	var hero := planned_hero if planned_hero != null else await _choose_hero(_text(TEXT_WHICH_SUPPLIES))
	if hero == null:
		return
	if hero.camp_supplies_searched:
		await ui.message(NltTexts.format(_text(TEXT_ALREADY_HUNTED), [hero.character_name]))
		return
	_supply_tries += 1
	plan["supplies"] = hero.character_name
	CampLog.line("Vorräte: %s sucht (Versuch %d), Jahreszeit %d, Landschaft %d, Wetterstufe %d" % [hero.character_name,
		_supply_tries, _season(), _landscape(), World.weather.level()])
	var text := GameState.rules.camp.search_supplies(hero, _heroes(), _season(), _landscape(), World.weather.felt_level())
	World.clock.advance(SUPPLY_SECONDS)
	await ui.message(text)
	var handover: Dictionary = GameState.rules.camp.last_handover
	if not handover.is_empty():
		await _after_find(hero, bool(handover.passed), handover.left, TEXT_PASSED_PROVISIONS)


## Kräuter suchen: ein Held, gewählte Stunden + 1
func herbs(planned_hero: Hero = null, planned_hours := 0) -> void:
	var hero := planned_hero if planned_hero != null else await _choose_hero(_text(TEXT_WHICH_HERBS))
	if hero == null:
		return
	if hero.camp_herbs_searched:
		await ui.message(NltTexts.format(_text(TEXT_ALREADY_HERBS), [hero.character_name]))
		return
	var hours := planned_hours
	if hours <= 0:
		var most := GameState.rules.camp.herb_max_hours(World.clock.hour())
		hours = await ui.number(NltTexts.format(_text(TEXT_HERB_HOURS), [most, hero.character_name]), 1, most)
		if hours == Ui.CANCELLED or hours < 1:
			return
	plan["herbs"] = [hero.character_name, hours]
	CampLog.line("Kräuter: %s sucht %d Stunden, Jahreszeit %d, Landschaft %d" % [hero.character_name, hours, _season(),
		_landscape()])
	var rules := GameState.rules.camp
	var found := rules.search_herbs(hero, hours, _season(), _landscape())
	# Die Kräuter bekommt der Sucher, was er nicht trägt, die Gefährten der Reihe nach (PT39)
	var passed := false
	var left := {}
	for item_index: int in found:
		var handed: Dictionary = GameState.rules.items.give_finder(hero, _heroes(), Database.item(item_index), found[item_index])
		passed = passed or bool(handed.passed)
		if handed.given < found[item_index]:
			left[item_index] = found[item_index] - int(handed.given)
	World.clock.advance((hours + 1) * Clock.HOUR_SECONDS)
	await ui.message(rules.herbs_text(hero, found))
	await _after_find(hero, passed, left, TEXT_PASSED_HERBS)


## Nach einem Fund (PT39): Meldung, wenn Gefährten etwas bekamen; hatte niemand mehr Platz, die Frage nach dem
## Wegwerfen, dann das Inventar des Finders – beim Schließen kommt hinein, was jetzt Platz hat, der Rest bleibt liegen
func _after_find(finder: Hero, passed: bool, left: Dictionary, passed_text: String) -> void:
	if passed:
		await ui.message(I18n.t(passed_text) % [finder.genitive_name(), finder.possessive_pronoun()])
	if left.is_empty():
		return
	if await ui.confirm(I18n.t(TEXT_ALL_FULL)):
		var screen := get_node_or_null(^"CharacterScreen") as CharacterScreen
		if screen != null:
			screen.open_for(finder)
			await screen.closed
		for item_index: int in left.keys():
			var handed: Dictionary = GameState.rules.items.give_finder(finder, _heroes(), Database.item(item_index), left[item_index])
			left[item_index] -= int(handed.given)
			if left[item_index] <= 0:
				left.erase(item_index)
	if not left.is_empty():
		await ui.message(I18n.t(TEXT_LEFT_BEHIND))


## „alte Einstellungen ausführen“
func repeat_plan() -> void:
	var heroes_ok := func(names: Array) -> bool:
		return names.all(func(hero_name: String) -> bool: return hero_name == "" or GameState.hero_by_name(hero_name) != null)
	var valid: bool = heroes_ok.call(plan.get("guards", [])) and heroes_ok.call([plan.get("supplies", "")]) \
		and heroes_ok.call([plan.get("herbs", ["", 0])[0]])
	if not valid:
		await ui.message(_text(TEXT_PLAN_INVALID))
		return
	if plan.has("guards"):
		await assign_guards(plan.guards)
	if plan.has("supplies"):
		await supplies(GameState.hero_by_name(plan.supplies))
	if plan.has("herbs"):
		await herbs(GameState.hero_by_name(plan.herbs[0]), int(plan.herbs[1]))


func skill_action() -> void:
	var hero := await _choose_hero(_text(TEXT_WHICH_SKILL))
	if hero == null:
		return
	var place := SkillUse.Place.new()
	place.lodging = MagicRules.Lodging.new()
	await SkillUse.use(hero, place)
	World.clock.advance(SKILL_SECONDS)
	# Geldscheißer (B-69): Ist der Brauer allein davongelaufen, springt das Spiel zur nächsten Gruppe
	await GroupChoices.leave_empty_group()


## Magie anwenden: nur Zauberkundige, je Rast einmal der Stabzauber
func spell_action() -> void:
	var hero := await _choose_hero(_text(TEXT_WHICH_MAGIC), true)
	if hero == null:
		return
	if not hero.is_spellcaster():
		await ui.message(NltTexts.text("INN", INN_GIFTED_ONLY))
	elif hero.rest_spent:
		await ui.message(NltTexts.format(_text(TEXT_MAGIC_SPENT), [hero.genitive_name()]))
	elif await GameState.rules.magic.magic_menu(hero):
		hero.rest_spent = true
		World.clock.advance(MAGIC_SECONDS)


## Schlafen; true = das Lager geht in einen Kampf (das Menü schließt). Nach der Nacht geht die Reise
## weiter (`continue_travel`).
func sleep() -> bool:
	if not await ui.confirm(_text(TEXT_REALLY_SLEEP).replace("@", " ")):
		return false
	var rules := GameState.rules.camp
	var hours := rules.sleep_hours(World.clock.hour())
	if kind != Kind.WILD:
		# In Stadt und Dungeon wählt der Spieler die Stunden, höchstens bis 8 Uhr (Vorschlag)
		var most := maxi(hours, MIN_SLEEP_HOURS)
		Ui.next_number_preset = most
		hours = await ui.number(NltTexts.format(_text(TEXT_SLEEP_HOURS), [MIN_SLEEP_HOURS, most]), MIN_SLEEP_HOURS, most)
		Ui.next_number_preset = Ui.CANCELLED
		if hours < MIN_SLEEP_HOURS:
			return false
	var wake := World.clock.now() + hours * Clock.HOUR_SECONDS
	@warning_ignore("integer_division")
	var shift_length := hours * Clock.HOUR_SECONDS / SHIFTS
	log_state("Vor dem Schlafen")
	var forced := debug_night
	var zone := camp_zone()
	if kind != Kind.WILD:
		CampLog.line("Lagerregel: %s" % (String(zone.name) if zone != null else "keine (kein Vorfall)"))
	var incident := forced != "quiet"
	if forced.is_empty():
		incident = rules.incident(guards[0] != null, zone) if kind == Kind.WILD or zone != null else false
	if not forced.is_empty():
		CampLog.decision("Vorfall vorgegeben (campnight %s): %s" % [forced, "ja" if incident else "nein"])
	var incident_shift := -1
	if incident and forced.begins_with("wake") and guards.any(func(hero: Hero) -> bool: return hero != null):
		incident_shift = guards.find_custom(func(hero: Hero) -> bool: return hero != null)
		CampLog.decision("Schicht des Vorfalls vorgegeben: %d (erste mit Wache)" % (incident_shift + 1))
	elif incident:
		incident_shift = rules.incident_shift(hours)
	# A97 (CL-1): der Claudibus hält draußen, was sonst gekommen wäre; niemand muss dafür aufstehen
	var sealed := incident and GameState.world.camp_sealed and kind == Kind.DUNGEON
	if sealed:
		CampLog.decision("Vorfall abgehalten (Claudibus)")
	var start := World.clock.now()
	# „Zahleneingabe“ (`CampNight.entered`): in Stadt und Dungeon die Schlafstunden, sie gehen in die Erholung ein
	var entered := 0 if kind == Kind.WILD else hours
	var disturbed := false
	World.needs.slowdown = 1
	# Schicht für Schicht: erst die Wachprobe, dann ein Vorfall dieser Schicht (nach der halben
	# Schicht). Schläft die Wache ein (CAMP 44), wacht für den Rest der Nacht niemand mehr – die Wachdienste
	# der späteren Schichten entfallen –, der Vorfall bleibt.
	var shift_of := {}
	for shift in SHIFTS:
		await _guard_check(shift, shift_of, forced, incident_shift)
		if shift != incident_shift:
			if shift == VAMPIRE_SHIFT and not disturbed and GameState.guest in GameState.active_heroes():
				rules.vampire_feeds(GameState.guest, _heroes())
			continue
		@warning_ignore("integer_division")
		await _pass_to(start + shift * shift_length + shift_length / 2)
		if sealed:
			await ui.message(I18n.t(TEXT_SEAL_HOLDS))
			continue
		disturbed = true
		entered = INCIDENT_ENTERED
		CampLog.line("Vorfall in der %d. Schicht, %s" % [shift + 1, World.clock.clock_text()])
		if kind != Kind.WILD:
			if await _town_incident(zone, guards[shift], wake, entered, _night_tag("camp_raid", shift, wake, entered)):
				return true
			if not _raided:
				entered = NIGHT_LOST
			continue
		if forced == "nightmare" or (forced.is_empty() and rules.nightmare()):
			if await _nightmare(guards[shift], wake, entered, _night_tag("camp_raid", shift, wake, entered)):
				return true
			continue
		var awake := await wake_up(guards[shift])
		var is_fight := rules.incident_is_fight() if forced.is_empty() else forced.ends_with("fight")
		if not forced.is_empty():
			CampLog.decision("Kampf vorgegeben (campnight %s): %s" % [forced, "ja" if is_fight else "nein"])
		var fight := rules.camp_battle(_landscape()) if is_fight else -1
		if fight >= 0 and SceneRouter.slot != null and not SceneRouter.fight_scene(fight).is_empty():
			GameState.world.camp_pending_night = {"wake": wake, "entered": entered, "fight": fight}
			World.needs.slowdown = 0
			var sleeping: Array[Hero] = []
			sleeping.assign(_heroes().filter(func(hero: Hero) -> bool: return not hero in awake))
			if GameState.guest != null and not GameState.guest in awake:
				sleeping.append(GameState.guest)
			var limit := rules.camp_battle_enemies(fight)
			CampLog.line("Lagergefecht %d mit %d Gegnern; schlafend (kommen in Runde 2 aufs Brett): %s" % [fight, limit,
				_names(sleeping)])
			CampLog.end("Weiter im Kampf")
			SceneRouter.fight(fight, {"enemy_limit": limit, "sleeping_heroes": sleeping, "tactics": guards[shift] != null,
				"fight_param": 1})   # die Gegner beginnen
			return true
		await _night_event(guards[shift], _night_tag("camp_night", shift, wake, entered))
	return await _night_end(wake, entered)


## A97 (S-04): Was der Tag gekostet hat – im Wildnislager ein Marschtag, nach dem Eilmarsch mehr
func _march() -> CampRules.March:
	if kind != Kind.WILD:
		return CampRules.March.NONE
	return CampRules.March.DAY if GameState.world.flag(SLEEP_FLAG) in [0, TravelMode.NIGHT_CAMP_SLEEP] else CampRules.March.FORCED


## Wachprobe der Schicht `shift`: Schläft die Wache ein (CAMP 44), wacht für den Rest der Nacht niemand mehr –
## die Wachdienste der späteren Schichten entfallen
func _guard_check(shift: int, shift_of: Dictionary, forced: String, incident_shift: int) -> void:
	var guard := guards[shift]
	if guard == null or not guard.is_available():
		return
	shift_of[guard] = shift_of.get(guard, -1) + 1
	if forced.begins_with("wake") and shift <= incident_shift:
		CampLog.decision("Wache %s bleibt wach (campnight %s)" % [guard.character_name, forced])
	elif GameState.rules.camp.guard_falls_asleep(guard, shift_of[guard], guard.guard_shifts, _march()):
		await ui.message(NltTexts.format(_text(TEXT_GUARD_ASLEEP), [guard.character_name]))
		for later in range(shift + 1, SHIFTS):
			if guards[later] != null:
				guards[later].guard_shifts -= 1
		for unguarded in range(shift, SHIFTS):
			guards[unguarded] = null


## Ende der Nacht: Rest bis zum Aufwachen, Schlaf, weiter auf die Reise bzw. aus dem Stadtlager
func _night_end(wake: int, entered: int) -> bool:
	GameState.world.camp_pending_night = {"wake": wake, "entered": entered}
	await _finish_night()
	if kind == Kind.WILD:
		await continue_travel()
	else:
		leave_camp()
	return false


# --- Speichern während eines Ereignisses im Lager (29.11.2026) ------------------------------------------------------

## Kennzeichen eines Nachtereignisses (`EventRunner.after`): Schicht, Wachen, Aufwachen, Eintritt
func _night_tag(tag_kind: String, shift: int, wake: int, entered: int) -> Dictionary:
	var all := GameState.all_heroes()
	return {"kind": tag_kind, "shift": shift, "wake": wake, "entered": entered,
		"guards": guards.map(func(hero: Hero) -> int: return all.find(hero) if hero != null else -1)}


## Speicherbar, wenn das Lagermenü ruht (nicht beim Schlafen, Aufschlagen, in einer Liste)
func can_save() -> bool:
	return not _busy and not _menu_open and not _starting and InputManager.is_active(InputManager.Context.CAMP)


## Nach dem Laden lief ein Ereignis des Lagers zu Ende: der Rest der Nacht (übrige Schichten, Aufwachen, weiter), nach dem
## Überfall der Kampf, nach einem Morgenereignis die übrigen und die Weiterreise
func after_resumed(tag: Dictionary, _runner: EventRunner) -> void:
	_busy = true
	var all := GameState.all_heroes()
	var saved: Array = tag.get("guards", [])
	for i in mini(saved.size(), SHIFTS):
		var index := int(saved[i])
		guards[i] = all[index] if index >= 0 and index < all.size() else null
	var shift := int(tag.get("shift", -1))
	var wake := int(tag.get("wake", World.clock.now()))
	var entered := int(tag.get("entered", 0))
	match str(tag.get("kind", "")):
		"camp_night", "camp_raid":
			World.needs.slowdown = 1
			if tag.kind == "camp_raid" and await _raid_fight(tag.get("spec", {}), tag.get("awake", []), wake, entered,
					str(tag.get("raid", ""))):
				return
			var shift_of := {}
			for earlier in range(0, shift + 1):
				var guard := guards[earlier]
				if guard != null and guard.is_available():
					shift_of[guard] = shift_of.get(guard, -1) + 1
			for later in range(shift + 1, SHIFTS):
				await _guard_check(later, shift_of, "", shift)
			await _night_end(wake, entered)
		"camp_morning":
			var events := camp_events("morning")
			for index in range(int(tag.get("index", 0)) + 1, events.size()):
				await _run_event(events[index][0], (events[index][1] as EditorFlow).id, {}, {"kind": "camp_morning",
					"index": index})
			if kind == Kind.WILD:
				await continue_travel()
			else:
				leave_camp()
	_busy = false
	if is_inside_tree():
		_show_icons()


## Vorfall im Lager einer Stadt bzw. eines Dungeons (Modus 1/2) nach der Lagerregel `zone`: der Dieb nimmt
## einem zufälligen Helden einen Gegenstand (kein Wecken); im Dungeon weckt die Wache, dann ein Lagerkampf nach der
## Kampftabelle (danach ist die Nacht vorbei). True = das Lager endet.
##
## G16.1 (Schalter A50, modern): Statt des Diebs kommt manchmal ein Überfall – ein zufälliges Ereignis der Phase
## `town_raid` (Einleitung), danach sofort der Kampf (`_town_raid`). `wake`/`entered` braucht die Nacht nach dem Kampf.
func _town_incident(zone: CampZone, guard: Hero, wake := 0, entered := 0, tag := {}) -> bool:
	_raided = false
	var incident: CampZone.Incident = zone.incident if zone != null else CampZone.Incident.NONE
	match incident:
		CampZone.Incident.THIEF:
			var raids := camp_events("town_raid")
			if not raids.is_empty() and GameState.rules.camp.town_raid():
				var entry: Array = raids[GameState.rules.dice.about(I18n.t("Lager: welcher Überfall")).roll(raids.size()) - 1]
				_raided = true
				return await _town_raid(entry[0], entry[1], guard, wake, entered, tag)
			var stolen := GameState.rules.camp.theft(GameState.active_heroes())
			if not stolen.is_empty():
				CampLog.line("Gestohlen: %s bei %s" % [(stolen.item as Item).item_name, (stolen.hero as Hero).character_name])
				await ui.message(GameState.rules.camp.theft_text(stolen))
		CampZone.Incident.FIGHT:
			var awake := await wake_up(guard)
			var groups := zone.pick_groups(GameState.rules.dice)
			if groups.is_empty():
				CampLog.line("Lagerkampf: keiner (Tabelle)")
				return false
			var parts: Array[String] = []
			var fight_groups: Array = []
			for i in groups.size():
				var count := GameState.rules.camp.dungeon_fight_count(groups[i], i == 0)
				if count > 0:
					parts.append("%d × Monster %d%s" % [count, groups[i].monster,
						" ab Runde %d" % groups[i].appear_round if groups[i].appear_round > 0 else ""])  # NO_TRANSLATE (Lagerprotokoll)
					# Abstandsband 0 (Vermutung: der Aufbau des Bretts ist nicht geklärt)
					fight_groups.append({"monster": groups[i].monster, "count": count, "band": 0,
						"round": groups[i].appear_round})
			CampLog.line("Lagerkampf (Kampf 171): %s" % ", ".join(parts))
			World.needs.slowdown = 0
			GameState.world.camp_pending_night = {}
			var asleep := GameState.active_heroes().filter(func(hero: Hero) -> bool: return not hero in awake)
			leave_camp()
			_fight_after_camp.call_deferred(fight_groups, asleep, guard != null)
			return true
	return false


## Überfall auf das Stadtlager (G16.1): die Wache weckt, die Einleitung des Ereignisses, dann der Kampf auf dem Brett
## aus `camp_battle` des Startknotens (`TownFight`; Gegner nach der Stufe der Gruppe, Beute und Geld:
## `CampDSA2.town_raid_fight`). Schlafende kommen in Runde 2 aufs Brett
## (wie im Lagergefecht der Wildnis); nach dem Kampf geht die Nacht weiter. True = der Kampf läuft.
func _town_raid(path: String, flow: EditorFlow, guard: Hero, wake: int, entered: int, tag := {}) -> bool:
	var awake := await wake_up(guard)
	var spec: Dictionary = flow.start().get("camp_battle", {})
	var all := GameState.all_heroes()
	var after := tag.duplicate()
	after.merge({"spec": spec, "raid": flow.id, "awake": awake.map(func(hero: Hero) -> int: return all.find(hero))}, true)
	await _run_event(path, flow.id, {}, after)
	return await _raid_fight(spec, after.awake, wake, entered, flow.id)


## A121 (Nutzerwunsch 22.12.2026): Der Nachtalp sucht das Lager in der Wildnis heim – Ablauf wie beim Überfall, mit dem
## Ereignis der Phase `nightmare`; danach hat die Gruppe zwei Wochen Ruhe. True = der Kampf läuft.
func _nightmare(guard: Hero, wake: int, entered: int, tag: Dictionary) -> bool:
	var events := camp_events("nightmare")
	if events.is_empty():
		return false
	World.timers.start_timer(CampDSA2.NIGHTMARE_TIMER, Clock.ticks(CampDSA2.NIGHTMARE_REST_DAYS * Clock.DAY_SECONDS))
	return await _town_raid(events[0][0], events[0][1], guard, wake, entered, tag)


## Der Kampf des Überfalls nach seiner Einleitung (`awake`: Nummern der geweckten Helden in `GameState.all_heroes`); true =
## der Kampf läuft
func _raid_fight(spec: Dictionary, awake_indices: Array, wake: int, entered: int, raid_id: String) -> bool:
	var all := GameState.all_heroes()
	var awake: Array[Hero] = []
	for index: Variant in awake_indices:
		if int(index) >= 0 and int(index) < all.size():
			awake.append(all[int(index)])
	# A97 (T-39): die Hunde sind beruhigt (kein Kampf) oder gereizt (AT +2 in der ersten Runde)
	var outcome := GameState.world.flag(RAID_OUTCOME_FLAG)
	GameState.world.set_flag(RAID_OUTCOME_FLAG, 0)
	if outcome == RAID_CALMED:
		CampLog.line("Überfall abgewendet, kein Kampf")  # NO_TRANSLATE (Lagerprotokoll)
		return false
	var fight := GameState.rules.camp.town_raid_fight(spec, _heroes())
	CampLog.line("Überfall im Stadtlager (G16.1, %s, Stufe %d): %s, Beute %s, %d H" % [raid_id, fight.level, fight.groups,
		fight.loot, fight.money])  # NO_TRANSLATE (Lagerprotokoll)
	# In der Wildnis richtet sich das Brett nach der Landschaft (Nachtalp)
	var board := int(spec.get("boards", {}).get(TravelRoute.LANDSCAPE_IDS[_landscape()], spec.get("board", 157)))
	var scene := TownFight.scene(board, fight.groups, fight.loot, fight.money) \
		if SceneRouter.slot != null else null
	if scene == null:
		CampLog.line("Überfall: keine Kampfszene (Prüflauf oder Pipeline), gilt als überstanden")  # NO_TRANSLATE
		return false
	GameState.world.camp_pending_night = {"wake": wake, "entered": entered, "fight": DynamicFight.NUMBER,
		"nightmare": fight.groups.any(func(group: Dictionary) -> bool: return int(group.monster) == NIGHTMARE_MONSTER)}
	World.needs.slowdown = 0
	var sleeping: Array[Hero] = []
	sleeping.assign(_heroes().filter(func(hero: Hero) -> bool: return not hero in awake))
	if GameState.guest != null and not GameState.guest in awake:
		sleeping.append(GameState.guest)
	CampLog.end("Weiter im Kampf")
	SceneRouter.fight(DynamicFight.NUMBER, {"scene": scene, "sleeping_heroes": sleeping, "tactics": not awake.is_empty(),
		"fight_param": 5 if outcome == RAID_ENRAGED else 0})
	return true


## Die Lagerregel am Standort (`CampZone` der Kartenszene; null in der Wildnis oder ohne Regel)
func camp_zone() -> CampZone:
	if kind == Kind.WILD:
		return null
	if _zone == null:
		_zone = MapLoader.camp_zone_in(GameState.active().map, GameState.active().field)
	return _zone


## Lager abbrechen bzw. nach der Nacht (Stadt, Dungeon): zurück in die Erkundung auf dasselbe Feld
func leave_camp() -> void:
	var party := GameState.active()
	_reset_rest_marks()
	party.building = 0
	GameState.world.set_flag(SLEEP_FLAG, 0)
	GameState.world.camp_sealed = false
	log_state("Beim Verlassen")
	CampLog.end("Lager abgebrochen" if World.needs.slowdown == 0 else "Lager verlassen")
	if SceneRouter.slot != null:
		SceneRouter.change_mode(&"exploration", {"map": party.map, "field": party.field, "facing": party.facing})


## Ein Vorfall in der Schicht von `guard`: Hält jemand Wache, weckt sie jeden anderen
## marschfähigen Helden mit 30 % (`CampRules.wakes_up`; vorgegeben mit `campnight`), dann CAMP 45/46 „X weckt A und
## B“, 47 „Was ist denn los?“ (der zuletzt Geweckte), 48 „Ich glaube, ich habe was gehört!“. Den Gast weckt sie mit,
## wenn sie überhaupt jemanden weckt. Ohne Wache schlafen alle. Liefert, wer wach ist: Wache, Geweckte, Gast.
func wake_up(guard: Hero) -> Array[Hero]:
	var awake: Array[Hero] = []
	if guard == null:
		CampLog.line("Keine Wache in dieser Schicht: alle schlafen")
		return awake
	awake.append(guard)
	var woken: Array[Hero] = []
	for hero in _heroes():
		if hero == guard:
			continue
		var wakes := false
		if debug_night.is_empty():
			wakes = GameState.rules.camp.wakes_up(hero)
		else:
			wakes = debug_night.begins_with("wake") and hero.can_act()
			CampLog.decision("%s geweckt (campnight %s): %s" % [hero.character_name, debug_night, "ja" if wakes else "nein"])
		if wakes:
			woken.append(hero)
	if woken.is_empty():
		return awake
	if GameState.guest != null:
		woken.append(GameState.guest)
	awake.append_array(woken)
	Fx.wake(woken)
	var text := NltTexts.format(_text(TEXT_WAKES), [guard.character_name])
	text += _text(TEXT_WAKES_AND).join(woken.map(func(hero: Hero) -> String: return hero.character_name))
	await ui.message(text)
	await ui.message(NltTexts.format(_text(TEXT_WHATS_UP), [woken[-1].character_name]))
	await ui.message(NltTexts.format(_text(TEXT_HEARD), [guard.character_name]))
	return awake


const NIGHTMARE_MONSTER := 215
const TEXT_FLED_NIGHTMARE := "Ihr rennt in die Nacht hinaus, jeder in eine andere Richtung. Im Morgengrauen findet Ihr Euch am kalten Feuer wieder. Es fehlt nichts, nur ausgeschlafen ist keiner."  # TR


## Nach dem Lagergefecht: verloren → Spielende (lebt eine andere Gruppe, ist `SceneRouter` schon dorthin gewechselt); geflohen → die Gruppe bzw. der einzige
## marschfähige Held flieht in den Wald und kommt zurück, das Gepäck ist durchwühlt (`CampRules.flight_losses`),
## eine Stunde vergeht
func after_fight(result: int) -> void:
	if result == FightScreen.Result.DEFEAT:
		TravelPlaces.game_over()
		CampLog.line("Kampf verloren: Spielende")
		return
	if result != FightScreen.Result.FLED:
		return
	# Vor dem Nachtalp zu fliehen kostet kein Gepäck: Daran hat er kein Interesse
	if GameState.world.camp_pending_night.get("nightmare", false):
		await ui.message(I18n.t(TEXT_FLED_NIGHTMARE))
		return
	var marching := _heroes().filter(func(hero: Hero) -> bool: return hero.can_act())
	if marching.size() > 1:
		await ui.message(_text(TEXT_FLED_PARTY))
		await ui.message(_text(TEXT_FLED_PARTY_BACK))
	elif not marching.is_empty():
		var hero: Hero = marching[0]
		await ui.message(NltTexts.format(_text(TEXT_FLED_HERO), [hero.character_name, hero.pronoun(), hero.pronoun(),
			hero.pronoun()]))
	await ui.message(_text(TEXT_LUGGAGE))
	GameState.rules.camp.flight_losses(GameState.active())
	World.needs.slowdown = 1
	await _pass_to(World.clock.now() + FLIGHT_SECONDS)
	World.needs.slowdown = 0


## Die (restliche) Nacht bis zum Aufwachen und der Schlaf aller (`Ruleset.rest.camp_night`)
func _finish_night() -> void:
	var pending := GameState.world.camp_pending_night
	World.needs.slowdown = 1
	await _pass_to(int(pending.get("wake", World.clock.now())))
	var night := RestRules.CampNight.new()
	night.course = GameState.world.flag(SLEEP_FLAG)
	night.entered = int(pending.get("entered", 0))
	night.season = GameState.rules.calendar.season(World.clock)
	night.terrain = _landscape()
	night.town_or_dungeon = kind != Kind.WILD
	night.extra_bonus = GameState.world.flag(SLEEP_BONUS_FLAG) + SkillUse.camp_music_bonus()
	night.weather = World.weather.felt_level()
	var messages: Array[String] = []
	CampLog.line("Aufwachen %s" % World.clock.clock_text())
	if night.entered == NIGHT_LOST:
		CampLog.line("Nacht nicht abgerechnet: keine Erholung")
	else:
		GameState.rules.rest.camp_night(_heroes(), night, messages)
	Fx.wake(_heroes())   # weckt alle
	GameState.world.set_flag(SLEEP_BONUS_FLAG, 0)
	GameState.world.set_flag(SkillUse.CAMP_MUSIC_FLAG, 0)
	World.needs.slowdown = 0
	GameState.world.camp_pending_night = {}
	GameState.world.set_flag(SLEEP_FLAG, 0)
	guards = [null, null, null]
	_supply_tries = 0
	_bob.show_in(_view.size, _background(), BOB_SCALE)
	if not messages.is_empty():
		await ui.message("\n".join(messages))
	if kind != Kind.WILD:
		return
	var morning := camp_events("morning")
	for index in morning.size():
		await _run_event(morning[index][0], (morning[index][1] as EditorFlow).id, {}, {"kind": "camp_morning", "index": index})


## Ein Vorfall ohne Kampf: ein nächtlicher Besucher (Ereignis der Art `camp_night`), sonst mit Wache
## „nichts Gefährliches“ (CAMP 49) bzw. etwas schnüffelt am Gepäck (CAMP 113)
func _night_event(guard: Hero, after := {}) -> void:
	var visitor := _visitor(guard != null)
	CampLog.line("Nachtereignis: %s" % ((visitor[1] as EditorFlow).id if not visitor.is_empty() else
		("nichts Gefährliches (CAMP 49)" if guard != null else "etwas schnüffelt am Gepäck (CAMP 113)")))  # NO_TRANSLATE (Lagerprotokoll)
	if not visitor.is_empty():
		# Hält in der Schicht jemand Wache? (Engine-Abfrage `camp_guard_awake`, im Lauf statt statisch, G18.4)
		await _run_event(visitor[0], (visitor[1] as EditorFlow).id, {"camp_guard_awake": guard != null}, after)
		return
	if guard != null:
		await ui.message(NltTexts.format(_text(TEXT_GUARD_NOTHING), [guard.character_name]).replace("@", " "))
		return
	var awake: Hero = GameState.rules.dice.about(Dice.UNLOGGED).pick(_heroes().filter(func(hero: Hero) -> bool: return hero.is_available()))
	if awake != null:
		await ui.message(NltTexts.format(_text(TEXT_SNIFFING), [awake.character_name, awake.character_name]).replace("@", " "))


## Der Besucher dieser Nacht: nachts, bei Wache nur mit W100 < 70; das erste noch nicht erlebte
## Ereignis der Phase „night“, dessen Lagerstrecken den Abschnitt der Gruppe enthalten. Leer = keiner.
func _visitor(guarded: bool) -> Array:
	var hour := World.clock.hour()
	if hour >= VISITOR_HOURS.x and hour < VISITOR_HOURS.y:
		return []
	if guarded:
		var roll := GameState.rules.dice.about(I18n.t("Lager: Besucher trotz Wache"), VISITOR_AWAKE_ROLL - 1).between(1, 100)
		CampLog.decision("Besucher trotz Wache (W100 < %d): %s" % [VISITOR_AWAKE_ROLL, "ja" if roll < VISITOR_AWAKE_ROLL
			else "nein"], (VISITOR_AWAKE_ROLL - 1) / 100.0)
		if roll >= VISITOR_AWAKE_ROLL:
			return []
	var travel := GameState.active().travel
	var section := travel.section if travel != null else -1
	for entry: Array in camp_events("night"):
		var flow: EditorFlow = entry[1]
		var start := flow.start()
		var routes: Array = start.get("routes", []).map(func(r: Variant) -> int: return int(str(r)))
		var not_routes: Array = start.get("routes_not", []).map(func(r: Variant) -> int: return int(str(r)))
		if section in routes and not section in not_routes \
				and not (start.get("repeat") == "once" and GameState.world.finished_events.has(StringName(flow.id))):
			return entry
	return []


## Ereignisse der Art `camp_night` einer Phase, in der Reihenfolge der Dateien
static func camp_events(phase: String) -> Array:
	if _camp_events.is_empty():
		_camp_events = {"night": [], "morning": [], "town_raid": [], "nightmare": []}
		# die beim Start geladenen Editor-Dateien (`EventCatalog.files`), in der Reihenfolge der Dateinamen
		var loaded := EventCatalog.files()
		var paths: Array = loaded.keys().filter(func(path: String) -> bool:
			return path.begins_with(GameContent.active().events_dir) and path.get_extension() == "devt")
		paths.sort()
		for path: String in paths:
			var file: EditorFile = loaded[path]
			if file.category != "camp_night":
				continue
			for flow: EditorFlow in file.flows.values():
				var key: String = flow.start().get("camp_phase", "night")
				if _camp_events.has(key):
					_camp_events[key].append([path, flow])
	return _camp_events.get(phase, [])


func _run_event(path: String, event_id: String, extra := {}, after := {}) -> void:
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(load(path), event_id, heroes[0] if not heroes.is_empty() else null)
	runner.extra_values.merge(extra)
	runner.after = after   # was nach einem geladenen Lauf kommt (`after_resumed`)
	await runner.run()


## Weiterreisen (im Menü nur tagsüber, und nach dem Schlafen): nicht in erschöpftem Zustand; true = die Reise
## geht weiter. Die Reiseschleife beginnt neu, also auch die Abendfrage.
func continue_travel() -> bool:
	if GameState.rules.camp.exhausted(_heroes()):
		CampLog.line("Erschöpft: Weiterreise nicht möglich (CAMP 112)")
		await ui.message(_text(TEXT_CANNOT_TRAVEL))
		return false
	_reset_rest_marks()
	GameState.active().building = 0
	GameState.world.set_flag(SLEEP_FLAG, 0)
	if GameState.active().travel != null:
		GameState.active().travel.evening_asked = TravelController.evening_passed_at_start()
	log_state("Beim Verlassen")
	CampLog.end("Lager verlassen, weiter auf der Reise")
	if SceneRouter.slot != null:
		SceneRouter.change_mode(&"travel")
	return true


## Lagerprotokoll: Zeit, Ort, Merker und alle Helden mit den Werten, die Nacht und Regeneration bestimmen
func log_state(title: String) -> void:
	if not CampLog.is_active():
		return
	var world := GameState.world
	var travel := GameState.active().travel
	CampLog.line("--- %s ---" % title)
	CampLog.line("%s Jahreszeit %d; Wetter Index %d, Stufe %d" % [GameState.rules.calendar.date_text(World.clock), _season(),
		world.weather_index, World.weather.level()])
	CampLog.line("Ort: Landschaft %d, Abschnitt %d, Gebäude %d; Abendfrage gestellt %s; offene Nacht %s" % [_landscape(),
		travel.section if travel != null else -1, GameState.active().building, travel.evening_asked if travel != null else false,
		world.camp_pending_night])
	var blessings: Dictionary = GameState.rules.temple.camp_blessings()
	CampLog.line("Schlafverlauf %d; Lagerqualität %d; %s; campnight %s" % [
		world.flag(SLEEP_FLAG), GameState.rules.rest.camp_quality(_heroes()),
		", ".join(blessings.keys().map(func(key: String) -> String: return "%s %s" % [key, blessings[key]])),
		debug_night if not debug_night.is_empty() else "würfeln"])  # NO_TRANSLATE (Lagerprotokoll)
	CampLog.line("Wachen: %s; Vorräte-Versuche %d; Plan %s" % [_names(guards), _supply_tries, plan])
	var everyone: Array[Hero] = _heroes()
	if GameState.guest != null:
		everyone.append(GameState.guest)
	for hero in everyone:
		var states := PackedStringArray()
		for state in ["dead", "unconscious", "asleep", "petrified"]:
			if hero.get(state):
				states.append(state)
		if hero.active_disease() != 0:
			states.append("Krankheit %d" % hero.active_disease())  # NO_TRANSLATE (Lagerprotokoll)
		if hero.active_poison() != 0:
			states.append("Gift %d" % hero.active_poison())  # NO_TRANSLATE (Lagerprotokoll)
		CampLog.line(("  %s: LE %d/%d, AE %d/%d, Hunger %d, Durst %d, Wachschichten %d, Vorräte %s, Kräuter %s, "
			+ "Stabzauber %s, ruhige Nächte %d, Regenerationssperre %d s%s")  # NO_TRANSLATE (Lagerprotokoll)
			% [hero.character_name, hero.life, hero.max_life, hero.astral_energy, hero.max_astral, hero.hunger, hero.thirst,
			hero.guard_shifts, hero.camp_supplies_searched, hero.camp_herbs_searched, hero.rest_spent, hero.restful_nights,
			hero.regeneration_block_seconds, (", " + ", ".join(states)) if not states.is_empty() else ""])


static func _names(heroes: Array) -> String:
	var names := heroes.map(func(hero: Hero) -> String: return hero.character_name if hero != null else "–")
	return ", ".join(names) if not names.is_empty() else "niemand"


## Debug-Befehl `campnight [quiet|event|fight|wake|wake_fight|random]`: die Nächte vorgeben
static func debug_command(args: String) -> String:
	var word := args.strip_edges()
	if word == "random":
		debug_night = ""
	elif DEBUG_NIGHTS.has(word):
		debug_night = word
	elif not word.is_empty():
		return "campnight [%s|random]" % "|".join(DEBUG_NIGHTS.keys())
	return "Lagernächte: %s" % (DEBUG_NIGHTS[debug_night] if not debug_night.is_empty() else "ausgewürfelt (random)")  # NO_TRANSLATE


## Die Zeit läuft sichtbar bis `target` (`night_ms_per_hour` geteilt durch `Settings.sleep_speed`; ohne Szenenbaum oder mit 0 springt sie)
func _pass_to(target: int) -> void:
	while World.clock.now() < target:
		if night_ms_per_hour <= 0 or not is_inside_tree():
			World.clock.advance(target - World.clock.now())
			return
		await get_tree().process_frame
		var step := int(get_process_delta_time() * 1000.0 / night_ms_per_hour * Settings.sleep_speed * Clock.HOUR_SECONDS)
		World.clock.advance(clampi(step, 1, target - World.clock.now()))


## `casters_only`: Nicht-Zauberkundige gesperrt mit Grund (Playtest 21.12.2026)
func _choose_hero(title: String, casters_only := false) -> Hero:
	var heroes := _heroes()
	var names := heroes.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int
	if casters_only:
		var locks := LocationMenu.caster_locks(heroes)
		index = await ui.choose(title, names, locks.locked, locks.tooltips)
	else:
		index = await ui.choose(title, names)
	return heroes[index] if index >= 0 else null


## Ende des Lagers: die Rastmarken aller Helden aller Gruppen zurück; nicht beim Wechsel
## auf eine andere Gruppe
func _reset_rest_marks() -> void:
	GameState.world.set_flag(SkillUse.CAMP_MUSIC_FLAG, 0)
	GameState.rules.rest.reset_rest_marks(GameState.all_heroes())


func _heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	result.assign(GameState.active().members.filter(func(hero: Hero) -> bool: return hero != null))
	return result


func _day() -> bool:
	return World.clock.hour() >= DAY_HOURS.x and World.clock.hour() < DAY_HOURS.y


func _season() -> int:
	return GameState.rules.calendar.season(World.clock)


func _landscape() -> int:
	var travel := GameState.active().travel
	return travel.landscape if travel != null else 0


static func _text(index: int) -> String:
	return NltTexts.text(CAMP, index)
