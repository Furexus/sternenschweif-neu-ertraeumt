class_name WalkthroughBot
extends RefCounted
## Der Bot (G18.12, CODE_DURCHSICHT §7 Stufe 4/5): spielt ein Drehbuch Schritt für Schritt im echten Spiel – die
## Gruppe läuft über die Felder (Wegsuche über `MapLoader.can_move`, Schritte über `Player`, damit Auslöser, Türen
## und Feldobjekte wirklich feuern), Ereignisse, Gespräche und Kämpfe laufen über `BotUi` ohne Bildschirm. Nach jedem
## Schritt prüft `StateAudit` die Invarianten; am Kapitelende ein Kontrollpunkt (Spielstand), von dem das nächste
## Kapitel startet. Zufallsläufe (`monkey`) laufen mit festem Seed durch eine Karte.
##
## Drehbuch: JSON-Datei `tests/walkthrough/NN_name.json` mit `{"titel", "start", "schritte": [...]}`. `start` ist
## `"neues_spiel"` (Startgruppe, Seed 1) oder der Name eines Kontrollpunkts. Schritte (je ein Schlüssel):
##
##   {"karte": "KVIRASIM", "feld": [16, 16], "blick": 2}   Karte wechseln (ohne Feld: Startplatz der Ortsszene)
##   {"gehe": [12, 8]}                                       zu Fuß zum Feld; versetzt ein Ereignis die Gruppe,
##                                                           endet der Schritt dort (danach `erwarte`)
##   {"drehe": 3}                                            Blickrichtung 0 N 1 O 2 S 3 W
##   {"rueckwaerts": [8, 23]}                                rückwärts in gerader Linie zum Feld (Blick vom Ziel weg;
##                                                           Bolzenfalle FN2-2 trifft Rückwärtsgehende schwächer)
##   {"klopfe": [4, 29]}                                     vor ein Gebäude bzw. Feld gehen und dagegen laufen
##                                                           (löst „Blick auf“ aus: Haus, Zelt, Tür, Eingang)
##   {"kampf": 35, "schlafend": true}                       ein Kampf (wie im Lager mit schlafenden Helden)
##   {"reise": "Lowangen"}                                   über die Weltkarte (Ort, Abkürzung oder Kartenname;
##                                                           eine Zahl ist eine Kreuzung, z. B. 87 Artherions Hütte)
##   {"verlasse": true}                                      ein offenes Gebäude verlassen („gehe“ tut das selbst)
##   {"antworten": [1, 0]}                                   die nächsten Antworten (Fenster, Auswahl, Ja/Nein)
##   {"antworten": ["artherion", "getoff"]}                  Gesprächsthemen bzw. Antworten nach Namen (Kennung des
##                                                           Themas oder Wortlaut); fehlt eine, endet das Gespräch
##   {"ereignis": "kvirasim.K1"}                             ein Ereignis starten
##   {"gespraech": "KVIR01"}                                 ein Gespräch führen
##   {"zeit": 90}                                            Minuten vergehen lassen
##   {"zeit": {"bis": 19}}                                   bis zur nächsten vollen Stunde 19:00 warten
##   {"erwarte": {"merker": "name", "wert": 1}}              Erwartungen: merker/wert, gegenstand (Nummer bei
##   {"erwarte": {"karte": "KVIRASIM", "feld": [11, 9]}}       einem Helden), ohne_gegenstand, held, karte, feld,
##                                                            kasse_min (Heller), kampf ("won" …, zuletzt), uhr (Stunde),
##                                                            begehbar ([x, y], z. B. eine gefundene Geheimtür)
##   {"kontrollpunkt": "01_kvirasim"}                        Spielstand nach user://bot/<name>.json
##   {"verkaufe": [21, 54]}                              im offenen Laden aus den Rucksäcken verkaufen, was er
##                                                           ankauft (Ankaufpreis des Ladens, ohne Feilschen); mit
##                                                           {"alles": true, "behalte": [111]} alles Nichtmagische
##   {"immer": {"Brückenzoll": "zahlen"}}                  stehende Antworten bis Kapitelende: kommt ein Fenster mit
##                                                           diesem Text, die Antwort mit diesem Wortlaut (sonst nichts);
##                                                           bei einer Texteingabe genau diese Eingabe (Rätsel)
##   {"zeige_gepaeck": true}                                 Rucksäcke der aktiven Gruppe ins Protokoll (Nummer, Name, Anzahl)
##   {"netz": true}                                          im nächsten Kampf der Kampfart 3 (Sumpfrantze) wirft der
##                                                           Held am Zug das Netz auf den ersten Gegner (Antworten wie
##                                                           sonst, z. B. „mitnehmen“); bis dahin ohne Sofortsieg
##   {"einkauf": [[45, 12], [30, 3]]}                         Einkauf zum Listenpreis aus der Gruppenkasse (Nummer,
##                                                           Anzahl), ohne Ladenbildschirm
##   {"kleide": [96, 78]}                                    Kleidung anlegen (je Held mit freiem Platz, Listenpreis)
##   {"notheilung": true}                                    Notfall-Testhilfe: Kranke und Vergiftete heilen, erst wenn
##                                                           Heilkunde und Heiler versagt haben
##   {"dienst": ["room", "sleep"]}                           Menüpunkte des offenen Gebäudes (Methoden des Dienstes;
##                                                           "talk" = Icon „Reden“, in der Taverne mit dem Wirt)
##   {"teile": ["Melina"]}                                   Gruppe teilen: die Genannten bleiben als neue Gruppe hier
##   {"vereine": true}                                       Gruppen auf diesem Feld vereinen (Stadt-/Dungeon-Option)
##   {"vereine": "Melina"}                                   erst zur Gruppe dieses Helden (gleiche Karte) gehen
##   {"sammle": true}                                        alle anderen Gruppen auf dieser Karte aufsuchen und vereinen
##                                                           (Zurückgebliebene einer Verfolgung); ohne solche nichts
##   {"hinten": "Tjalf"}                                     Held ans Ende der Gruppe (Proben „letzter Held“); mit
##                                                           {"talent": "Gassenwissen", "erschwernis": 5} der Held
##                                                           (ohne Gast) mit der besten Chance für diese Probe
##   {"vorn": "Melina"}                                      Held an die Spitze der Gruppe (wie Heldentausch F2): der
##                                                           erste Held legt Proben wie die bei Vinsalter ab; mit
##                                                           Nummer ({"vorn": 3}) wer diesen Gegenstand trägt, mit
##                                                           {"talent": …, "erschwernis": …} wie bei `hinten`
##   {"gib": [316, "Tjalf"]}                                 einen Gegenstand (Nummer) an einen Helden der Gruppe reichen
##   {"umpacken": {"von": ["Tjalf"], "an": ["Durin"]}}        alles Nichtmagische (außer Hose, Schuhen, bei Heldinnen
##                                                           dem Hemd) in die Rucksäcke der anderen, soweit Platz ist
##                                                           (vor dem Orklager: die Orks nehmen genau das);
##                                                           "nur_rucksack": true lässt Getragenes, wo es ist
##   {"benutze": [85, "Tjalf"]}                              einen Gegenstand des Helden benutzen (z. B. Zunderkästchen:
##                                                           Fackel anzünden), Fenster wie sonst über `antworten`; ohne
##                                                           Namen ({"benutze": [333]}) benutzt ihn, wer ihn trägt
##   {"anlegen": [[311, 312, 313], "Tjalf"]}                 Gegenstände der Gruppe am Körper des Helden anlegen
##   {"heiler": 2}                                           zum Heiler (Heilerdaten Nr., 2 = Gashok): Krankheiten,
##                                                           Gifte, Wunden nach Preisen und Regeln des Heilers
##                                                           ("wunden": false: nur Krankheiten und Gifte)
##   {"heile": "Tjalf"}                                      der Held trinkt Heiltränke aus dem Gepäck der Gruppe, solange
##                                                           ihm mindestens 10 LE fehlen
##   {"rast": 5}                                             Lager aufschlagen und schlafen, bis alle volle LE haben
##                                                           (höchstens so viele Nächte), dann weiter
##   {"behandle": true}                                      Kranke mit Heilkunde Krankheiten und Kräutern behandeln
##   {"satt": true}                                          jeder Held isst und trinkt aus dem Gepäck der Gruppe, bis
##                                                           er satt ist (Proviant, Wasserschläuche; z. B. vor dem
##                                                           Orklager, das allen Proviant nimmt)
##                                                           (wie im Lager; Sperre 4 h je Kranken)
##   {"testhilfe": "win auto on"}                            ein Befehl der Debug-Konsole (Nutzerentscheidung 04.12.2026:
##                                                           wo ein Kampf nur am Würfelglück hängt, z. B. `win auto on`,
##                                                           `level all 5`); der Bot prüft dann Ablauf und Merker

const CHECKPOINTS := "user://bot/"
## Proviantpaket und Wasserschlauch (Schritt `satt`)
const FOOD_RATION := 45
const FOOD_WATERSKIN := 30
## Höchstens so lange wartet ein Schritt auf Ruhe (Sekunden, Echtzeit)
const STEP_TIMEOUT := 20.0
## Reise: Dauer eines Spieltags (ms) und höchste Reisezeit (Sekunden, Echtzeit)
const TRAVEL_DAY_MS := 60
const TRAVEL_TIMEOUT := 1500.0
## Kreuzungen mit dem Orklager vor Lowangen (P7, P9) und ein Ausgang der Sümpfe des Vergessens
const ORC_CAMP: Array[int] = [7, 9]
const SWAMP_EXIT := 44
## Höchstens so lange darf ein Kampf dauern (Sekunden, Echtzeit; Computerkampf mit Zeitraffer)
const FIGHT_TIMEOUT := 300.0
## Höchstens so viele weitere Nächte rastet eine erschöpfte Gruppe im selben Lager
const MAX_REST_NIGHTS := 5
## Ab diesem Schlosstyp lässt sich eine Tür weder einschlagen noch knacken (Gewalt KK 49, Zuschlag +99)
const UNBREAKABLE_LOCK := 13

## Heiltränke (stark, einfach) für den Schritt `heile`; getrunken wird, solange so viele LE fehlen
const HEALING_POTIONS: Array[int] = [146, 145]
const HEAL_MISSING := 10
const SWIM_SAFE_LIFE := 20   # ein misslungenes Schwimmen kostet bis 1W20 LE

## Ab diesem Durst bzw. Hunger sucht die Gruppe im Lager Vorräte
const SUPPLY_NEED := 30
## … bei Regen erst ab diesem Wert
const SUPPLY_NEED_RAIN := 70
## Schrittdauer der Gruppe im Bot (statt der Animation des Spiels)
const MOVE_SECONDS := 0.02

var tree: SceneTree
var ui := BotUi.new()
var audit := StateAudit.new()
## Fehler des Laufs (fehlgeschlagene Erwartungen, Verstöße gegen Invarianten, Wegsuche); leer = bestanden
var errors: PackedStringArray = []
## `expect` ohne Protokoll und ohne Fehler (Abbruchbedingung von `wiederhole`)
var _quiet := false
## Andere Würfel ab dem Start (−1 = wie im Kontrollpunkt)
var seed_value := -1
## Laufprotokoll: je Schritt Ort, Uhr, Zahl der neuen Fenster-/Probenzeilen
var protocol: PackedStringArray = []
## Befehle der Debug-Konsole für `testhilfe` (erst beim ersten Gebrauch angelegt)
var _commands: CommandSink
## Eine Lagernacht läuft (Wachen, Schlafen)
var _camp_busy := false


## Nimmt die Befehle aus `DebugCommands` an, ohne die Konsole selbst (Fenster, Debug-Modus) zu brauchen
class CommandSink:
	extends Node
	var commands := {}

	func register(command: String, callback: Callable, _help: String) -> void:
		commands[command] = callback

	func print_line(_line: String) -> void:
		pass

	func hide_panel() -> void:
		pass


## `--reload`: nach jedem Schritt speichern und laden; Unterschiede danach (nur gemeldet)
const RELOAD_SAVE := "bot_reload"
var reload_each := false
var reload_differences: PackedStringArray = []


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree
	ui.echo = "--bot-echo" in OS.get_cmdline_user_args()
	InputManager.context_changed.connect(_on_context_changed)
	Ui.event_ui_override = ui
	Ui.dialogs = ui
	Ui.skip_presentations = true
	TavernService.door_wait = false
	CampMode.night_ms_per_hour = 0
	# Wie im Spiel: Tageswechsel und andere Zeitauslöser laufen (Prüfszenen schalten sie sonst ab)
	EventClockSystem.enabled = true


## Fehlersuche: Wer öffnet ein Fenster mit eigenem Eingabekontext, das der Bot nicht beantwortet?
func _on_context_changed(_old: int, now: int) -> void:
	if now == InputManager.Context.POPUP:
		var calls := PackedStringArray()
		for frame: Dictionary in get_stack().slice(1, 7):
			calls.append("%s:%d %s" % [str(frame.source).get_file(), frame.line, frame.function])
		_log("       Fenster mit Eingabekontext geöffnet: " + " < ".join(calls))


## Nach dem Lauf die Fenster des Spiels wiederherstellen
func finish() -> void:
	if InputManager.context_changed.is_connected(_on_context_changed):
		InputManager.context_changed.disconnect(_on_context_changed)
	Ui.event_ui_override = null
	Ui.dialogs = Dialogs.new()
	Ui.skip_presentations = false
	TavernService.door_wait = true
	CampMode.night_ms_per_hour = CampMode.NIGHT_MS_PER_HOUR
	EventClockSystem.enabled = false
	FightScreen.auto_win = false
	if _commands != null:
		_commands.queue_free()


# --- Drehbuch ------------------------------------------------------------------------------------------------------

## `from`: Kontrollpunkt innerhalb des Kapitels, ab dem gespielt wird (leer = Kapitelanfang); `one_segment`: nur bis zum nächsten
## Kontrollpunkt. Was vor dem Einstieg stehend galt (`immer`, `testhilfe`, `netz`, noch offene Antworten), gilt auch dann.
func run_file(path: String, from := "", one_segment := false) -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		errors.append("%s: kein Drehbuch" % path)
		return false
	_log("== %s" % data.get("titel", path.get_file()))
	if not await _start(from if not from.is_empty() else String(data.get("start", "neues_spiel"))):
		return false
	ui.standing = BotUi.HABITS.duplicate()
	ui.net_pending = false
	var index := 0
	var skipped := 0
	if not from.is_empty():
		skipped = await _catch_up(data.get("schritte", []), from)
		if skipped == 0:
			return _fail("Kontrollpunkt %s gehört nicht zu diesem Kapitel" % from)
	var dead := _dead_heroes()
	var own_before := _own_heroes()
	var group_before := _active_names()
	_log("       aktive Gruppe: %s" % ", ".join(group_before))
	if not dead.is_empty():
		_log("       schon tot: %s" % ", ".join(dead))
	for step: Dictionary in data.get("schritte", []):
		index += 1
		if index <= skipped:
			continue
		var before := ui.lines.size()
		ui.new_step()
		var ok := await _step(step)
		# Ein Spieler spielte nach dem Tod eines Helden nicht einfach weiter: das Drehbuch muss vorsorgen (heilen, umgehen)
		var members := _active_names()
		if members != group_before:
			_log("       aktive Gruppe jetzt: %s (vorher %s)" % [", ".join(members), ", ".join(group_before)])
			group_before = members
		var died := _dead_heroes().filter(func(hero_name: String) -> bool: return not hero_name in dead)
		if not died.is_empty():
			ok = _fail("gestorben: %s" % ", ".join(died))
		# Versunken, abgestürzt, verschollen: aus dem Spiel entfernt zählt wie tot (Gast-NPCs gehen dagegen regulär)
		var own := _own_heroes()
		var lost := own_before.filter(func(hero_name: String) -> bool: return not hero_name in own)
		if not lost.is_empty():
			ok = _fail("verloren (nicht mehr im Spiel): %s" % ", ".join(lost))
		own_before = own
		for line in ui.lines.slice(before):
			_log("    " + line)
		_distribute_increases()
		_audit("Schritt %d %s" % [index, JSON.stringify(step)])
		@warning_ignore("integer_division")
		_log("%3d %s  [%s %s, %s]" % [index, JSON.stringify(step), GameState.active().map, GameState.active().field,
			"%02d:%02d" % [World.clock.hour(), World.clock.time_seconds % 3600 / 60]])
		if not ok:
			errors.append("Schritt %d %s fehlgeschlagen" % [index, JSON.stringify(step)])
			return false
		if one_segment and step.has("kontrollpunkt"):
			break
		if reload_each and not step.has("antworten"):
			await _reload(index)
	return errors.is_empty()


## Nach jedem Schritt speichern und sofort wieder laden, wie ein sehr vorsichtiger Spieler (`--reload`): Der Stand danach muss dem
## davor gleichen, und das Kapitel muss sich danach genauso weiterspielen lassen
func _reload(index: int) -> void:
	var before := _comparable()
	var where := "%s, Gebäude %s" % [SceneRouter.current_mode, in_building()]
	if SaveSerializer.save(RELOAD_SAVE) != OK:
		_log("       neu geladen: gerade nicht speicherbar (%s)" % where)
		return
	var dice := GameState.rules.dice.to_save()
	var error := SaveSerializer.load_game(SaveSerializer.file_for(RELOAD_SAVE))
	if error != OK:
		_fail("Schritt %d: Laden scheitert mit Fehler %d (%s)" % [index, error, where])
		return
	GameState.rules.dice.from_save(dice)   # dieselben Würfe wie ohne Laden
	for i in 8:
		await tree.process_frame
	await _idle()
	audit.restart_clock()
	var now := "%s, Gebäude %s" % [SceneRouter.current_mode, in_building()]
	if now != where:
		reload_differences.append("Schritt %d: vor dem Laden %s, danach %s" % [index, where, now])
	var after := _comparable()
	_compare(before, after, "", index)


## Der Spielstand als reine Daten, ohne das, was sich beim Speichern ändern darf (wartende Zeittakte laufen weiter)
func _comparable() -> Dictionary:
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveSerializer.capture(RELOAD_SAVE)))
	for key: String in ["info", "saved_at", "date", "screenshot", "dice", "clock_waiting"]:
		data.erase(key)
	return data


func _compare(a: Variant, b: Variant, path: String, index: int) -> void:
	if a is Dictionary and b is Dictionary:
		for key: String in a.keys() + b.keys().filter(func(other: String) -> bool: return not a.has(other)):
			_compare(a.get(key), b.get(key), path + "/" + key, index)
	elif a is Array and b is Array and a.size() == b.size():
		for i: int in a.size():
			_compare(a[i], b[i], "%s[%d]" % [path, i], index)
	elif str(a) != str(b):
		reload_differences.append("Schritt %d %s: %s → %s" % [index, path, str(a).left(120), str(b).left(120)])


## Einstieg mitten im Kapitel: stehende Schritte vor dem Kontrollpunkt `from` nachholen; liefert, wie viele Schritte entfallen
func _catch_up(steps: Array, from: String) -> int:
	var waiting: Array = []
	for i in steps.size():
		var step: Dictionary = steps[i]
		if step.has("kontrollpunkt"):
			if str(step.kontrollpunkt) == from:
				ui.answers.append_array(waiting)
				return i + 1
		elif step.has("immer") or step.has("netz") or step.has("testhilfe") and String(step.testhilfe).begins_with("win"):
			await _step(step)
		elif step.has("antworten"):
			waiting = step.antworten.duplicate()
		elif not step.has("erwarte") and not step.has("zeige_gepaeck"):
			waiting.clear()   # der Schritt nach den Antworten hat sie verbraucht
	return 0


func _active_names() -> Array:
	return GameState.active_heroes().map(func(hero: Hero) -> String: return hero.character_name)


## Die eigenen Helden (ohne Gast-NPCs) aller Gruppen und des Heldenpools (dorthin gehen Helden, die ein Ereignis
## regulär aus der Gruppe nimmt, etwa Geiseln oder wer im Tempel zurückbleibt)
func _own_heroes() -> Array:
	var heroes: Array = GameState.all_heroes().filter(func(hero: Hero) -> bool:
		return hero.npc_id == 0 and hero != GameState.guest)
	heroes.append_array(GameState.hero_pool)
	return heroes.map(func(hero: Hero) -> String: return hero.character_name)


func _dead_heroes() -> Array:
	return GameState.all_heroes().filter(func(hero: Hero) -> bool: return hero.dead) \
			.map(func(hero: Hero) -> String: return hero.character_name)


## Nach einem Stufenaufstieg (AP aus Kämpfen und Ereignissen, `LevelUpSystem`) verteilt der Spieler die offenen
## Steigerungen im Inventar; der Bot lässt das wie der Computer erledigen (Eigenschaft, LE/AE, Talent- und
## Zauberversuche).
func _distribute_increases() -> void:
	for hero in GameState.all_heroes():
		if hero.open_attribute_raises > 0 or hero.open_negative_lowers > 0 or hero.open_life_astral > 0:
			GameState.rules.advancement.complete_automatically(hero)
			_log("    Steigerungen verteilt: %s (Stufe %d, %d AP)" % [hero.character_name, hero.level, hero.adventure_points])


func _start(start: String) -> bool:
	if start == "neues_spiel":
		GameState.new_game()
		World.clock.reset()
		GameState.rules.dice.set_seed(1 if seed_value < 0 else seed_value)
		GameState.fill_demo_group()
		audit.restart_clock()
		return true
	var path := CHECKPOINTS + start + ".json"
	if not FileAccess.file_exists(path):
		errors.append("Kontrollpunkt %s fehlt (erst das Kapitel davor laufen lassen)" % start)
		return false
	SaveSerializer.apply(JSON.parse_string(FileAccess.get_file_as_string(path)))
	SaveSerializer.enter_world()
	if seed_value >= 0:
		GameState.rules.dice.set_seed(seed_value)
	audit.restart_clock()
	await _idle()
	return true


func _step(step: Dictionary) -> bool:
	if step.has("karte"):
		var options := {"map": step.karte}
		if step.has("feld"):
			options["field"] = Vector2i(step.feld[0], step.feld[1])
			options["facing"] = int(step.get("blick", 0))
		SceneRouter.change_mode(&"exploration", options)
		return await _idle()
	if step.has("kampf"):
		var options := {"auto": true}
		if step.get("schlafend", false):
			options["sleeping_heroes"] = GameState.active_heroes()
		var result: int = await SceneRouter.fight(int(step.kampf), options)
		ui.fights.append([int(step.kampf), FightScreen.Result.keys()[result].to_lower() if result >= 0 else "none"])
		_log("       Kampf %d: %s" % [int(step.kampf), ui.fights.back()[1]])
		return await _idle()
	if step.has("reise"):
		return await travel_to(str(int(step.reise)) if step.reise is float else String(step.reise))
	if step.has("verlasse"):
		if in_building():
			BuildingScreen.current.leave()
		return await _idle()
	if step.has("gehe"):
		if in_building():   # erst hinaus, wie ein Spieler
			BuildingScreen.current.leave()
			await _idle()
		return await walk_to(Vector2i(step.gehe[0], step.gehe[1]))
	if step.has("drehe"):
		return await face(int(step.drehe))
	if step.has("rueckwaerts"):
		return await walk_backward(Vector2i(step.rueckwaerts[0], step.rueckwaerts[1]))
	if step.has("klopfe"):
		if in_building():
			BuildingScreen.current.leave()
			await _idle()
		return await knock(Vector2i(step.klopfe[0], step.klopfe[1]))
	if step.has("truhe"):
		return await open_chest(step.truhe)
	if step.has("antworten"):
		if not ui.answers.is_empty():   # übrig gebliebene Antworten greifen sonst im nächsten Fenster (Fehlersuche)
			_log("       Hinweis: noch offene Antworten %s" % [ui.answers])
		ui.answers.append_array(step.antworten)
		return true
	if step.has("ereignis"):
		var file := EventCatalog.path_of(step.ereignis)
		if file.is_empty():
			return _fail("Ereignis %s unbekannt" % step.ereignis)
		var heroes := GameState.active_heroes()
		await EventRunner.new(load(file), step.ereignis, heroes[0] if not heroes.is_empty() else null).run()
		return await _idle()
	if step.has("gespraech"):
		await DialogRunner.start_dialog(step.gespraech)
		return await _idle()
	if step.has("zeit"):
		if step.zeit is Dictionary:
			var day := 24 * Clock.HOUR_SECONDS
			World.clock.advance(posmod(int(step.zeit.bis) * Clock.HOUR_SECONDS - World.clock.time_seconds, day))
		else:
			World.clock.advance(int(step.zeit) * 60)
		await World.event_clock.flush()   # Tageswechsel u. a. vor dem nächsten Schritt (wie die Herberge)
		return await _idle()
	if step.has("erwarte"):
		return expect(step.erwarte)
	if step.has("kontrollpunkt"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CHECKPOINTS))
		var file := FileAccess.open(CHECKPOINTS + str(step.kontrollpunkt) + ".json", FileAccess.WRITE)
		file.store_string(JSON.stringify(SaveSerializer.capture()))
		return true
	if step.has("testhilfe"):
		return await _debug_command(String(step.testhilfe))
	if step.has("immer"):
		ui.standing.merge(step.immer, true)
		_log("       immer: %s" % JSON.stringify(ui.standing))
		return true
	if step.has("zeige_gepaeck"):
		for hero in GameState.active_heroes():
			var items: PackedStringArray = []
			for slot: String in Hero.BACKPACK_SLOTS:
				if hero.item_at(slot) != null:
					items.append("%d %s×%d" % [hero.item_at(slot).item_index, hero.item_at(slot).item_name, hero.count_at(slot)])
			_log("       Gepäck %s (%d/%d): %s" % [hero.character_name, items.size(), Hero.BACKPACK_SLOTS.size(),
				", ".join(items)])
		return true
	if step.has("netz"):
		ui.net_pending = bool(step.netz)
		return true
	if step.has("verkaufe"):
		return sell(step.verkaufe)
	if step.has("einkauf"):
		return buy(step.einkauf)
	if step.has("heiler"):
		return await visit_healer(int(step.heiler), bool(step.get("wunden", true)))
	if step.has("satt"):
		eat_fill()
		return await _idle()
	if step.has("behandle"):
		await _treat_diseases("Behandlung")
		return await _idle()
	if step.has("heile"):
		return drink_potions(String(step.heile))
	if step.has("rast"):
		return await rest_in_camp(int(step.rast))
	if step.has("kleide"):
		return dress(step.kleide)
	if step.has("notheilung"):
		return await emergency_healing()
	if step.has("teile"):
		return split_group(step.teile)
	if step.has("wiederhole"):
		return await repeat_until(step.wiederhole, step.get("bis", {}), int(step.get("max", 5)), step.get("zwischen", {}))
	if step.has("zeige_karte"):
		return show_map()
	if step.has("ablegen"):
		return drop_items(step.ablegen)
	if step.has("vereine"):
		if step.vereine is String and not await _walk_to_group_of(String(step.vereine)):
			return false
		if not GroupChoices.merge_here():
			return _fail("Vereinen: keine andere Gruppe auf diesem Feld")
		_log("       Gruppen vereint: %s" % ", ".join(GameState.active_heroes().map(func(hero: Hero) -> String:
			return hero.character_name)))
		return true
	if step.has("sammle"):
		return await gather_groups()
	if step.has("hinten"):
		var last := _best_for(step.hinten) if step.hinten is Dictionary else _member(str(step.hinten))
		if last == null or not GameState.active_heroes().has(last):
			return _fail("hinten: %s nicht in der aktiven Gruppe" % step.hinten)
		GameState.move_within_group(last, 6)
		_log("       hinten: %s" % last.character_name)
		return true
	if step.has("vorn"):
		# Name oder Gegenstandsnummer (wer ihn im Rucksack trägt, z. B. das Geschenk für den Kobold)
		var carrier := _find_item(int(step.vorn)) if step.vorn is float else []
		var first: Hero = carrier[0] if not carrier.is_empty() else (
			_best_for(step.vorn) if step.vorn is Dictionary else _member(str(step.vorn)))
		if first == null or not GameState.active_heroes().has(first):
			return _fail("vorn: %s nicht in der aktiven Gruppe" % step.vorn)
		GameState.move_within_group(first, 0)
		_log("       vorn: %s" % first.character_name)
		return true
	if step.has("umpacken"):
		return repack(step.umpacken.von, step.umpacken.an, bool(step.umpacken.get("nur_rucksack", false)))
	if step.has("gib"):
		return hand_over(int(step.gib[0]), String(step.gib[1]))
	if step.has("benutze"):
		return await employ_item(int(step.benutze[0]), String(step.benutze[1]) if step.benutze.size() > 1 else "")
	if step.has("anlegen"):
		return equip(step.anlegen[0], String(step.anlegen[1]))
	if step.has("dienst"):
		return await use_service(step.dienst)
	return _fail("unbekannter Schritt %s" % JSON.stringify(step))


## Verkaufen im offenen Laden wie über den Verkaufsbildschirm, ohne Feilschen: aus allen Rucksäcken der Gruppe, was der
## Laden ankauft – die genannten Nummern bzw. {"alles": true} alles Nichtmagische außer `behalte`
func sell(what: Variant) -> bool:
	var screen := BuildingScreen.current
	var shop: ShopData = screen.data as ShopData if screen != null else null
	if shop == null:
		return _fail("Verkaufen: kein Laden offen")
	var everything: bool = what is Dictionary and bool(what.get("alles", false))
	var numbers: Array = what if what is Array else what.get("behalte", [])
	var trade := GameState.rules.trade
	var gain := 0
	var sold: Array[String] = []
	for hero in GameState.active_heroes():
		for slot: String in Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot)
			if item == null or not trade.buys(item, shop):
				continue
			var listed := float(item.item_index) in numbers or item.item_index in numbers
			if (everything and (listed or item.magic)) or (not everything and not listed):
				continue
			var count := hero.count_at(slot) if item.stackable else 1
			gain += trade.sell_price(item, shop) * count
			trade.record_trade(item, -count)
			hero.set_slot(slot, null)
			sold.append("%s ×%d" % [item.item_name, count])
	if sold.is_empty():
		return _fail("Verkaufen: der Laden kauft nichts davon")
	trade.receive(GameState.active(), gain)
	_log("       verkauft: %s für %d Heller (Kasse %d)" % [", ".join(sold), gain, GameState.active().money_heller])
	return true


## Einkauf ohne Ladenbildschirm: je [Nummer, Anzahl] zum Listenpreis aus der Gruppenkasse an die Gruppe
func buy(list: Array) -> bool:
	var party := GameState.active()
	for entry: Array in list:
		var item := Database.item(int(entry[0]))
		if item == null:
			return _fail("Gegenstand %s unbekannt" % entry[0])
		var cost := _price(item) * int(entry[1])
		if not GameState.rules.trade.pay(party, cost):
			return _fail("Einkauf %s ×%d: Kasse reicht nicht (%d Heller)" % [item.item_name, int(entry[1]), party.money_heller])
		var given := GameState.rules.items.give_group(GameState.active_heroes(), item, int(entry[1]))
		_log("       Einkauf %s ×%d für %d Heller" % [item.item_name, given, cost])
	return true


## Listenpreis in Hellern (Grundpreis mal Preiseinheit, ohne Aufschlag eines Ladens)
static func _price(item: Item) -> int:
	return maxi(1, GameState.rules.trade.list_price(item)) * item.price_unit


## Kleidung und Rüstung anlegen wie ein umsichtiger Spieler: je Gegenstand jeder Held, dessen passender Körperplatz frei
## ist, bekommt ihn (Listenpreis aus der Kasse) und legt ihn an – z. B. Kopfbedeckung und Umhang gegen Dumpfschädel
func dress(list: Array) -> bool:
	var party := GameState.active()
	for number: Variant in list:
		var item := Database.item(int(number))
		if item == null:
			return _fail("Gegenstand %s unbekannt" % number)
		for hero in GameState.active_heroes():
			var slot: String = ""
			for candidate: String in Hero.ENGINE_BODY_SLOTS:
				if candidate != Hero.RIGHT_HAND_SLOT and candidate != "11_HandLSlot" and item.fits_body_slot(candidate):
					slot = candidate
					break
			if slot.is_empty() or hero.item_at(slot) != null:
				continue
			if not GameState.rules.trade.pay(party, _price(item)):
				return _fail("Kleidung %s: Kasse reicht nicht (%d Heller)" % [item.item_name, party.money_heller])
			hero.set_slot(slot, item.duplicate() as Item, 1)
			_log("       %s legt %s an (%d Heller)" % [hero.character_name, item.item_name, _price(item)])
	return true


## Menüpunkte des offenen Gebäudes der Reihe nach wie über die Icon-Leiste (Methoden des Dienstes, z. B. Herberge
## `room`, `sleep`, `eat`); die Antworten kommen aus `antworten`. Will der Dienst hinaus (Lynchmob), verlässt die Gruppe
## das Haus
func use_service(methods: Array) -> bool:
	for method: Variant in methods:
		var screen := BuildingScreen.current
		if screen == null or screen.service == null:
			return _fail("Dienst %s: kein Gebäude mit Diensten offen" % method)
		if String(method) != "talk" and not screen.service.has_method(String(method)):
			return _fail("Dienst %s gibt es in %s nicht" % [method, screen.service.get_script().resource_path.get_file()])
		_log("       Dienst %s" % method)
		# direkt aufrufen: `call()` wartet nicht auf einen Dienst, der selbst wartet
		var service: Variant = screen.service
		match String(method):
			"room": await service.room()
			"sleep": await service.sleep()
			"eat": await service.eat()
			"talk": await screen._handle_icon(BuildingScreen.ICON_TALK)   # „Reden“ wie über das Icon
			_: return _fail("Dienst %s kennt der Bot noch nicht" % method)
		if screen.service != null and screen.service.wants_leave:
			screen.leave()
			break
	return await _idle()


## Einen Schritt wiederholen, bis `until` (wie `erwarte`) gilt, höchstens `limit` Mal – für Proben, die ein Spieler
## einfach noch einmal versucht (Sprung über die Grube, Schloss knacken …)
## (`inner` auch eine Liste von Schritten, z. B. Antworten und Klopfen; `between` vor jedem weiteren Versuch, z. B. bis
## morgen warten); übrige Antworten eines missglückten Versuchs verfallen
func repeat_until(inner: Variant, until: Dictionary, limit: int, between: Variant = {}) -> bool:
	var steps: Array = inner if inner is Array else [inner]
	var between_steps: Array = between if between is Array else ([] if (between as Dictionary).is_empty() else [between])
	for attempt in limit:
		_quiet = true
		var done := expect(until)
		_quiet = false
		if done:
			break
		ui.answers.clear()
		if attempt > 0:
			_log("       noch einmal (%d.): %s" % [attempt + 1, JSON.stringify(inner)])
			_log("       Zustand: %s" % _party_text())
			for between_step: Dictionary in between_steps:   # z. B. bis morgen warten
				if not await _step(between_step):
					return false
		for inner_step: Dictionary in steps:
			if not await _step(inner_step):
				return false
	return expect(until)


## Hilfe beim Schreiben eines Drehbuchs: Karte ins Protokoll – @ Gruppe, . erreichbar, , nur über gemiedene Felder
## erreichbar (Wasser, Ausgang, Wegweiser; die Wegsuche des Bots findet dorthin keinen Weg), ~ gemiedenes Wasserfeld,
## : begehbar, aber nicht erreichbar, # gesperrt, D Tür, T Truhe, S Treppe, O anderes Feldobjekt; Ereignis beim Betreten
## bzw. Blick: e erreichbar, f begehbar, E gesperrt (Geröll, Grube …); Zeilen mit y vorn
func show_map() -> bool:
	var map := _map()
	var player := _player()
	if map == null or player == null:
		return _fail("keine Erkundung")
	var reached := {player.field: true}
	var queue: Array[Vector2i] = [player.field]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for direction in Player.DIRECTION_VECTOR:
			var next: Vector2i = current + direction
			if not reached.has(next) and _passable(map, current, next):
				reached[next] = true
				queue.append(next)
	# wie die Wegsuche: über gemiedene Felder nicht weiter
	var smooth := {player.field: true}
	queue = [player.field]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for direction in Player.DIRECTION_VECTOR:
			var next: Vector2i = current + direction
			if not smooth.has(next) and _passable(map, current, next) and not _detour(map, next):
				smooth[next] = true
				queue.append(next)
	_log("       Karte %s (x 0–%d):" % [map.map, map.width - 1])
	for y in map.height:
		var row := ""
		for x in map.width:
			var field := Vector2i(x, y)
			var mark := ("." if smooth.has(field) else ",") if reached.has(field) 					else (":" if map.walkable(x, y) else "#")
			if reached.has(field) and not map.water_event(field).is_empty():
				mark = "~"
			var events := 0
			for kind in [EventTrigger.ENTER, EventTrigger.LOOK, EventTrigger.BUMP]:
				for facing in 4:
					events += map.event_triggers(kind, field, facing).filter(
						func(trigger: EventTrigger) -> bool: return not trigger.whole_map).size()
			if events > 0:
				mark = {".": "e", ",": "e", "~": "e", ":": "f"}.get(mark, "E")
			for object: Object in map.objects_at(field):
				mark = "S" if object is Stairs else ("O" if mark not in ["e", "f", "E"] else mark)
			if map.chest_at(field) != null:
				mark = "T"
			if map.door_at(field) != null:
				mark = "D"
			if field == player.field:
				mark = "@"
			row += mark
		_log("       %2d %s" % [y, row])
	return true


## Gepäck aufräumen wie ein Spieler, wenn kein Platz mehr ist: {"Nummer": n} – von diesem Gegenstand behält die Gruppe
## höchstens n Stück (aus den Rucksäcken), der Rest wird abgelegt (z. B. erbeutete Säbel); abgelegt wird jeweils bei dem
## Helden, der am meisten davon trägt, damit das Behaltene verteilt bleibt (ein Wasserschlauch je Held)
func drop_items(keep: Dictionary) -> bool:
	var dropped: Array[String] = []
	for key: String in keep:
		var number := int(key)
		while true:
			var total := 0
			var most: Hero = null
			var most_count := 0
			for hero in GameState.active_heroes():
				var count := _backpack_count(hero, number)
				total += count
				if count > most_count:
					most = hero
					most_count = count
			if total <= int(keep[key]) or most == null:
				break
			for slot: String in most.backpack.keys():
				var item := most.item_at(slot)
				if item != null and item.item_index == number:
					dropped.append("%s (%s)" % [item.item_name, most.character_name])
					most.remove_one(slot)
					break
			if _backpack_count(most, number) == most_count:
				return _fail("Ablegen: %s nicht ablegbar" % key)
	_log("       abgelegt: %s" % (", ".join(dropped) if not dropped.is_empty() else "nichts"))
	_log("       Last: %s" % ", ".join(GameState.active_heroes().map(func(hero: Hero) -> String:
		return "%s %d/%d" % [hero.character_name, hero.carried_weight(), GameState.rules.carrying.max_load(hero)])))
	return true


func _backpack_count(hero: Hero, number: int) -> int:
	var count := 0
	for slot: String in hero.backpack.keys():
		var item := hero.item_at(slot)
		if item != null and item.item_index == number:
			count += hero.count_at(slot)
	return count


## Held der aktiven Gruppe nach Namen, sonst null
func _member(hero_name: String) -> Hero:
	for hero in GameState.active_heroes():
		if hero.character_name == hero_name:
			return hero
	return null


## Rucksackplatz eines Gegenstands bei einem Helden der aktiven Gruppe: [Held, Platz], leer, wenn keiner ihn hat
## (Getragenes bleibt, wo es ist)
func _find_item(number: int) -> Array:
	for hero in GameState.active_heroes():
		for slot: String in Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot)
			if item != null and item.item_index == number:
				return [hero, slot]
	return []


## Ein Stück vom Platz nehmen; aus einem Stapel eine eigene Ressource (der Rest bleibt liegen)
static func _take_one(hero: Hero, slot: String) -> Item:
	var item := hero.remove_one(slot)
	return item.duplicate() as Item if hero.item_at(slot) == item else item


## Gegenstand an einen Helden reichen wie im Inventar (ein Stück, in seinen Rucksack)
func hand_over(number: int, hero_name: String) -> bool:
	var target := _member(hero_name)
	if target == null:
		return _fail("Geben: %s ist nicht in der aktiven Gruppe" % hero_name)
	if not target.slot_of(number).is_empty():
		return true
	var found := _find_item(number)
	if found.is_empty():
		return _fail("Geben: niemand hat Gegenstand %d" % number)
	var item := _take_one(found[0], found[1])
	if not target.add_to_backpack(item):
		(found[0] as Hero).add_to_backpack(item)
		return _fail("Geben: %s hat keinen Platz für %s" % [hero_name, item.item_name])
	_log("       %s gibt %s an %s" % [(found[0] as Hero).character_name, item.item_name, hero_name])
	return true


## Nichtmagisches der `givers` in die Rucksäcke der `takers` (ganze Stapel), wie ein Spieler vor dem Orklager; was nicht
## mehr passt, bleibt (im Protokoll)
func repack(givers: Array, takers: Array, backpack_only := false) -> bool:
	var receivers: Array[Hero] = []
	for taker_name: Variant in takers:
		var hero := _member(String(taker_name))
		if hero == null:
			return _fail("Umpacken: %s ist nicht in der aktiven Gruppe" % taker_name)
		receivers.append(hero)
	for giver_name: Variant in givers:
		var giver := _member(String(giver_name))
		if giver == null:
			return _fail("Umpacken: %s ist nicht in der aktiven Gruppe" % giver_name)
		var kept := ["05_LegsSlot", "13_FootSlot"] + (["09_TorsoSlot"] if giver.is_female() else [])
		var moved: PackedStringArray = []
		var left: PackedStringArray = []
		for slot: String in (Hero.BACKPACK_SLOTS if backpack_only else Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS):
			var item := giver.item_at(slot)
			if item == null or item.magic or slot in kept:
				continue
			var count := giver.count_at(slot)
			var receiver: Hero = null
			for hero in receivers:   # erst auf einen gleichen Stapel, dann in einen freien Platz
				var same := hero.slot_of(item.item_index) if item.stackable else ""
				if same in Hero.BACKPACK_SLOTS:
					hero.set_slot(same, hero.item_at(same), hero.count_at(same) + count)
					receiver = hero
					break
			for hero in receivers:
				if receiver == null and hero.add_to_backpack(item, count):
					receiver = hero
			if receiver == null:
				left.append(item.item_name)
				continue
			giver.set_slot(slot, null)
			moved.append("%s → %s" % [item.item_name, receiver.character_name])
		_log("       %s packt um: %s%s" % [giver.character_name, ", ".join(moved),
			"" if left.is_empty() else "; kein Platz mehr für " + ", ".join(left)])
	for hero in receivers:
		var packed: PackedStringArray = []
		for slot in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot) != null:
				packed.append("%s×%d" % [hero.item_at(slot).item_name, hero.count_at(slot)])
		_log("       Rucksack %s: %s" % [hero.character_name, ", ".join(packed)])
	return true


## Gegenstand des Helden benutzen wie im Inventar (Regeln `GameState.rules.items.use`, Fenster über den Bot)
func employ_item(number: int, hero_name: String) -> bool:
	if hero_name.is_empty():
		var found := _find_item(number)
		if found.is_empty():
			return _fail("Benutzen: niemand hat Gegenstand %d im Rucksack" % number)
		hero_name = (found[0] as Hero).character_name
	var hero := _member(hero_name)
	if hero == null:
		return _fail("Benutzen: %s ist nicht in der aktiven Gruppe" % hero_name)
	var slot := hero.slot_of(number)
	if slot.is_empty():
		return _fail("Benutzen: %s hat Gegenstand %d nicht" % [hero_name, number])
	await GameState.rules.items.use(hero, slot)
	return await _settle()


## Gegenstände der Gruppe am Körper des Helden anlegen (passender freier Körperplatz)
func equip(numbers: Array, hero_name: String) -> bool:
	var hero := _member(hero_name)
	if hero == null:
		return _fail("Anlegen: %s ist nicht in der aktiven Gruppe" % hero_name)
	for number: Variant in numbers:
		var own := hero.slot_of(int(number))
		if own in Hero.ENGINE_BODY_SLOTS:
			continue
		# erst der eigene Rucksack, sonst reicht ihn ein anderer Held direkt herüber
		var found := [hero, own] if not own.is_empty() else _find_item(int(number))
		if found.is_empty():
			return _fail("Anlegen: niemand hat Gegenstand %d" % int(number))
		var giver: Hero = found[0]
		var probe := giver.item_at(found[1])
		var slot := ""
		for candidate: String in Hero.ENGINE_BODY_SLOTS:
			if candidate == Hero.RIGHT_HAND_SLOT or candidate == "11_HandLSlot" or not probe.fits_body_slot(candidate):
				continue
			if slot.is_empty() or hero.item_at(candidate) == null:
				slot = candidate
		if slot.is_empty():
			return _fail("Anlegen: %s passt bei %s an keinen Körperplatz" % [probe.item_name, hero_name])
		var item := _take_one(giver, found[1])
		var worn := hero.item_at(slot)
		if worn != null:
			# das Getragene in einen Rucksack (der eigene, sonst der des Gebenden, dessen Platz gerade frei wurde)
			hero.remove_one(slot)
			if not hero.add_to_backpack(worn) and not giver.add_to_backpack(worn):
				_log("       kein Platz: %s bleibt liegen" % worn.item_name)
			_log("       %s legt %s ab" % [hero_name, worn.item_name])
		hero.set_slot(slot, item, 1)
		_log("       %s legt %s an (%s)%s" % [hero_name, item.item_name, slot, "" if giver == hero else ", von %s" % giver.character_name])
	return true


## Zur wartenden Gruppe mit diesem Helden gehen (auf derselben Karte)
## Alle anderen Gruppen mit lebenden Helden auf dieser Karte aufsuchen und mit der aktiven vereinen, wie ein Spieler die
## Zurückgebliebenen einer Verfolgung einsammelt; Gruppen auf anderen Karten bleiben, wo sie sind
func gather_groups() -> bool:
	for attempt in GameState.groups.size():
		var others := GameState.used_groups().filter(func(i: int) -> bool:
			var other: Party = GameState.groups[i]
			return i != GameState.active_group and other.map == GameState.active().map \
				and other.members.any(func(hero: Hero) -> bool: return not hero.dead))
		if others.is_empty():
			return true
		var group: Party = GameState.groups[others[0]]
		if in_building():
			BuildingScreen.current.leave()
			await _idle()
		if not await walk_to(group.field):
			return false
		if not GroupChoices.merge_here():
			return _fail("Sammeln: keine andere Gruppe auf (%d, %d)" % [group.field.x, group.field.y])
		_log("       eingesammelt: %s" % ", ".join(GameState.active_heroes().map(func(hero: Hero) -> String:
			return hero.character_name)))
	return true


## Der Held der aktiven Gruppe (ohne Gast-NPC) mit der besten Chance für die Talentprobe {"talent", "erschwernis"}
func _best_for(check: Dictionary) -> Hero:
	var best: Hero = null
	var best_chance := -1.0
	var notes: Array[String] = []
	for hero in GameState.active_heroes():
		if hero.npc_id != 0 or hero.dead:
			continue
		var chance := GameState.rules.checks.skill_chance(hero, str(check.talent), int(check.get("erschwernis", 0)))
		notes.append("%s %d %%" % [hero.character_name, roundi(chance * 100.0)])
		if chance > best_chance:
			best = hero
			best_chance = chance
	_log("       %s%+d: %s" % [check.talent, int(check.get("erschwernis", 0)), ", ".join(notes)])
	return best


func _walk_to_group_of(hero_name: String) -> bool:
	for i in GameState.used_groups():
		var group: Party = GameState.groups[i]
		if i == GameState.active_group or not group.members.any(func(hero: Hero) -> bool:
				return hero.character_name == hero_name):
			continue
		if group.map != GameState.active().map:
			return _fail("Vereinen: %s wartet auf %s, nicht hier" % [hero_name, group.map])
		if in_building():
			BuildingScreen.current.leave()
			await _idle()
		return await walk_to(group.field)
	return _fail("Vereinen: %s ist in keiner anderen Gruppe" % hero_name)


## Gruppe teilen wie über die Stadt-Optionen: die genannten Helden bilden eine neue Gruppe am selben Ort, die aktive
## Gruppe bleibt aktiv (z. B. die Elfe vor dem Portal von Finsterkoppen)
func split_group(names: Array) -> bool:
	var moved: Array[Hero] = []
	for hero_name: Variant in names:
		var found := GameState.active().members.filter(func(hero: Hero) -> bool:
			return hero.character_name == String(hero_name))
		if found.is_empty():
			return _fail("Teilen: %s ist nicht in der aktiven Gruppe" % hero_name)
		moved.append(found[0])
	var index := GameState.split_off(moved)
	if index < 0:
		return _fail("Teilen: keine neue Gruppe möglich")
	_log("       Gruppe geteilt: %s bleiben als Gruppe %d zurück; aktiv: %s" % [", ".join(names), index + 1,
		", ".join(GameState.active_heroes().map(func(hero: Hero) -> String: return hero.character_name))])
	return true


## Notfall (Nutzerentscheidung 04.12.2026): erst wenn die normalen Wege erschöpft sind (Heilkunde im Lager, Heiler),
## heilt die Testhilfe Kranke und Vergiftete; jeder Fall steht im Protokoll
func emergency_healing() -> bool:
	for hero in GameState.active_heroes():
		if not hero.dead and (hero.active_disease() != 0 or hero.active_poison() != 0):
			_log("       Notfall-Testhilfe: %s (Krankheit %d, Gift %d)" % [hero.character_name, hero.active_disease(),
				hero.active_poison()])
			if not await _debug_command("status %s heal" % hero.character_name):
				return false
	return true


## Beim Heiler (Nummer der Heilerdaten, z. B. 2 = Gashok) ohne Gebäudebildschirm, nach seinen Regeln und Preisen: je Held
## Krankheit und Gift behandeln (bis zu drei Versuche, misslungen zum halben Preis), dann die Wunden
func visit_healer(index: int, wounds_too := true) -> bool:
	var healer := Database.building("healer", index) as HealerData
	if healer == null:
		return _fail("Heiler %d unbekannt" % index)
	var rules := GameState.rules.healer
	var party := GameState.active()
	for hero in GameState.active_heroes():
		if hero.dead:
			continue
		for attempt in 3:
			var late := rules.is_late(World.clock.time_seconds)
			var disease := rules.disease_price(healer, hero, late)
			var poison := rules.poison_price(healer, hero, late)
			if disease == 0 and poison == 0:
				break
			var price := disease if disease > 0 else poison
			if party.money_heller < price:
				return _fail("Heiler: Kasse reicht nicht für %s (%d Heller, %d in der Kasse)" % [hero.character_name,
					price, party.money_heller])
			var cured := rules.treat_disease(healer, hero) if disease > 0 else rules.treat_poison(healer, hero)
			GameState.rules.trade.pay(party, price if cured else rules.failed_price(price))
			World.clock.advance(rules.treatment_seconds())
			_log("       Heiler: %s %s %s" % [hero.character_name, "Krankheit" if disease > 0 else "Gift",
				"geheilt" if cured else "nicht geheilt"])
		var wounds := rules.wound_price(healer, hero, rules.is_late(World.clock.time_seconds)) if wounds_too else 0
		if wounds > 0 and party.money_heller >= wounds:
			GameState.rules.trade.pay(party, wounds)
			World.clock.advance(rules.heal_wounds(hero))
			_log("       Heiler: %s Wunden versorgt (%d Heller)" % [hero.character_name, wounds])
	return await _idle()


## Testhilfe: einen Befehl der Debug-Konsole ausführen, die Ausgabe ins Protokoll
func _debug_command(line: String, wait := true) -> bool:
	if _commands == null:
		_commands = CommandSink.new()
		var game_commands := DebugCommands.new()
		game_commands.console = _commands
		_commands.add_child(game_commands)
		tree.root.add_child(_commands)
		game_commands.register_all()
	var parts := line.strip_edges().split(" ", false, 1)
	if parts.is_empty() or not _commands.commands.has(parts[0]):
		return _fail("Testhilfe: unbekannter Befehl %s" % line)
	var output: Variant = await _commands.commands[parts[0]].call(parts[1] if parts.size() > 1 else "")
	if not wait:   # mitten in einem Ablauf (Lager): nicht auf Ruhe warten
		_log("       Testhilfe %s: %s" % [line, str(output)])
		return true
	_log("       Testhilfe %s: %s" % [line, str(output).replace("
", " · ")])
	return await _idle()


func expect(what: Dictionary) -> bool:
	var party := GameState.active()
	var ok := true
	if what.has("merker"):
		ok = ok and _check(GameState.world.flag(StringName(what.merker)) == int(what.get("wert", 1)),
			"Merker %s = %d (erwartet %s)" % [what.merker, GameState.world.flag(StringName(what.merker)), what.get("wert", 1)])
	if what.has("gegenstand"):
		var found := party.members.any(func(hero: Hero) -> bool: return hero.has_item(int(what.gegenstand)))
		ok = ok and _check(found, "Gegenstand %s bei einem Helden" % what.gegenstand)
	if what.has("held"):
		var present := GameState.active_heroes().any(func(hero: Hero) -> bool:
			return hero.character_name == String(what.held))
		ok = ok and _check(present, "%s in der Gruppe" % what.held)
	if what.has("ohne_gegenstand"):
		var held := party.members.any(func(hero: Hero) -> bool: return hero.has_item(int(what.ohne_gegenstand)))
		ok = ok and _check(not held, "Gegenstand %s bei keinem Helden" % what.ohne_gegenstand)
	if what.has("karte"):
		ok = ok and _check(party.map.to_upper() == String(what.karte).to_upper(), "Karte %s (ist %s)" % [what.karte, party.map])
	if what.has("feld"):
		var target := Vector2i(what.feld[0], what.feld[1])
		ok = ok and _check(party.field == target, "Feld %s (ist %s)" % [target, party.field])
	if what.has("begehbar"):
		var field := Vector2i(what.begehbar[0], what.begehbar[1])
		ok = ok and _check(_map() != null and _map().walkable(field.x, field.y), "Feld %s begehbar" % field)
	if what.has("kasse_min"):
		ok = ok and _check(party.money_heller >= int(what.kasse_min), "Kasse ≥ %s (ist %d)" % [what.kasse_min, party.money_heller])
	if what.has("kampf"):
		var last: String = ui.fights.back()[1] if not ui.fights.is_empty() else ""
		ok = ok and _check(last == what.kampf, "letzter Kampf %s (ist %s)" % [what.kampf, last])
	if what.has("uhr"):
		ok = ok and _check(World.clock.hour() == int(what.uhr), "Uhr %s (ist %d)" % [what.uhr, World.clock.hour()])
	return ok


# --- Bewegung ------------------------------------------------------------------------------------------------------

## Zu Fuß zu `target`: kürzester Weg über begehbare Felder (Breitensuche, `MapLoader.can_move`, ohne Wasser und
## Wegweiser unterwegs), Schritt für Schritt;
## hält ein Ereignis die Gruppe an oder versetzt sie, plant der Bot neu (höchstens 20 Mal ohne Fortschritt)
func walk_to(target: Vector2i) -> bool:
	var stuck := 0   # Neuplanungen ohne Fortschritt (eine Tür öffnet sich erst nach ihrer Animation)
	var last_field := Vector2i(-1, -1)
	for attempt in 400:
		var player := _player()
		var map := _map()
		if player == null or map == null:
			return _fail("keine Erkundung")
		if player.field == target:
			return true
		var path := find_path(map, player.field, target)
		if path.is_empty():
			return _fail("kein Weg von %s nach %s" % [player.field, target])
		stuck = stuck + 1 if player.field == last_field else 0
		last_field = player.field
		if stuck >= 20:
			break
		var previous := player.field
		var walked_map := GameState.active().map
		for field in path:
			# unterwegs geht der Bot an Häusern und Brettern vorbei wie ein Spieler (Menüs ohne Vorgabe abbrechen); der
			# letzte Schritt gilt dem Ziel (Blick auf das Haus, das `klopfe` meint)
			ui.passing_by = field != target
			if not map.water_event(field).is_empty():
				_drink_before_swimming()
			var reached := await _step_to(field)
			ui.passing_by = false
			if not errors.is_empty():
				return false   # hängt (siehe `_idle`)
			var now := _player()
			# Ein Ereignis hat die Gruppe versetzt (anderer Ort, anderes Feld, Gebäude): Der Schritt endet hier wie
			# für einen Spieler, der danach neu entscheidet; das Drehbuch prüft den Ort mit `erwarte`
			var moved := now == null or not is_instance_valid(map) or GameState.active().map != map.map or in_building()
			# Laden oder Kampf aus einem Ereignis: Die Karte ist neu geladen, die Gruppe steht aber, wo sie hinwollte
			if reached and in_building() and LocationEvents.whole_map_event:
				LocationEvents.whole_map_event = false
				BuildingScreen.current.leave()   # Laden eines Straßenereignisses (Hehler): weitergehen
				await _idle()
			if reached and moved and not in_building() and _map() != null and GameState.active().map == walked_map:
				break   # mit der neuen Karte weiter planen
			if moved or (not reached and now.field != previous):
				_log("       ein Ereignis hat die Gruppe versetzt: %s %s (vorher %s, Ziel des Schritts %s)" % [
					GameState.active().map, GameState.active().field, previous, field])
				return true
			if not reached:
				break   # versperrt: neu planen
			previous = field
	return _check(_player() != null and _player().field == target, "Weg nach %s (steht auf %s)" % [target,
		_player().field if _player() != null else Vector2i(-1, -1)])


## Felder, die ein umsichtiger Spieler unterwegs meidet: Wasser (Schwimmprobe, Ertrinken), Wegweiser (Stadt
## verlassen?) und Ausgänge bzw. Treppen (Sumpf verlassen?, Ebenenwechsel); als Ziel sind sie erlaubt
static func _detour(map: MapLoader, field: Vector2i) -> bool:
	var entrance := map.entrance_at(field)
	return not map.water_event(field).is_empty() or (entrance != null
		and entrance.building_type == BuildingEntrance.Type.SIGNPOST) 		or map.objects_at(field).any(func(object: Object) -> bool: return object is Stairs)


## Begehbar oder eine geschlossene Tür, die sich übers Menü öffnen lässt (Schlüssel, Gewalt, Schloss knacken): der
## Schritt dagegen öffnet sie wie für einen Spieler (`DoorLock.try_open`); Türen „nur per Auslöser“ bleiben zu, ebenso
## unüberwindliche Schlösser (ab UNBREAKABLE_LOCK) ohne passenden Schlüssel – ein Spieler rennt nicht endlos dagegen
static func _passable(map: MapLoader, from: Vector2i, to: Vector2i) -> bool:
	if map.can_move(from, to):
		return true
	var door := map.door_at(to)
	if door == null or door.trigger_only:
		return false
	if door.is_open() or door.lock_type < UNBREAKABLE_LOCK:
		return true   # auch eben geöffnet: die offene Kachel kommt nach der Animation
	return door.keys.any(func(key: Item) -> bool: return key != null and GameState.active_heroes().any(
		func(hero: Hero) -> bool: return GameState.rules.items.carries(hero, key.item_index)))


static func find_path(map: MapLoader, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path := _search(map, from, to, false)
	# Kein trockener Weg (Insel im Sumpfsee): wie ein Spieler schwimmen, über möglichst wenige Wasserfelder
	return path if not path.is_empty() else _search(map, from, to, true)


## Wegsuche; mit `swim` sind Wasserfelder erlaubt, kosten aber viel (die Gruppe nimmt den Weg mit den wenigsten)
static func _search(map: MapLoader, from: Vector2i, to: Vector2i, swim: bool) -> Array[Vector2i]:
	const WATER_COST := 50
	var previous := {from: from}
	var cost := {from: 0}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var best := 0
		for k in open.size():
			if cost[open[k]] < cost[open[best]]:
				best = k
		var current: Vector2i = open[best]
		open.remove_at(best)
		if current == to:
			break
		for direction in Player.DIRECTION_VECTOR:
			var next: Vector2i = current + direction
			if not _passable(map, current, next):
				continue
			var step := 1
			if next != to and _detour(map, next):
				if not swim or map.water_event(next).is_empty() or _blocked_detour(map, next):
					continue
				step = WATER_COST
			var total: int = cost[current] + step
			if not cost.has(next) or total < cost[next]:
				cost[next] = total
				previous[next] = current
				if next not in open:
					open.append(next)
	var path: Array[Vector2i] = []
	if not previous.has(to):
		return path
	var field := to
	while field != from:
		path.push_front(field)
		field = previous[field]
	return path


## Gemiedene Felder, die auch beim Schwimmen gesperrt bleiben: Wegweiser und Ausgänge bzw. Treppen
static func _blocked_detour(map: MapLoader, field: Vector2i) -> bool:
	var entrance := map.entrance_at(field)
	return (entrance != null and entrance.building_type == BuildingEntrance.Type.SIGNPOST) 		or map.objects_at(field).any(func(object: Object) -> bool: return object is Stairs)


## Verschlossene Truhe wie ein Spieler öffnen: {"feld": [x, y], "wahl": Menüpunkt (0 Gewalt, 1 Dietriche, 2 Foramen),
## "versuche": n} – nach einem Fehlschlag erneut, höchstens n Mal; danach wird sie wie üblich geplündert
func open_chest(spec: Dictionary) -> bool:
	var field := Vector2i(spec.feld[0], spec.feld[1])
	if _chest_at(field) == null:
		return _fail("keine Truhe auf %s" % field)
	# Die Truhe jedes Mal neu holen: ein Kampf unterwegs lädt die Karte neu. Eine offene Truhe einmal plündern
	for attempt in int(spec.get("versuche", 1)):
		var locked := _chest_at(field) != null and _chest_at(field).locked
		var count := ui.answers.size()
		if locked:
			ui.answers.push_front(int(spec.get("wahl", 0)))
			count += 1
		if not await knock(field):
			return false
		if locked and ui.answers.size() == count:   # kein Menü gekommen (Schlüssel o. ä.): Vorgabe zurücknehmen
			ui.answers.pop_front()
		var chest := _chest_at(field)
		_log("       Truhe %s: Versuch %d, %s" % [field, attempt + 1, "verschlossen" if chest != null and chest.locked else "offen"])
		if chest != null and not chest.locked and _map() != null and _player() != null 				and _player().field.distance_to(field) <= 1.0:
			break
	var last := _chest_at(field)
	return true if last != null and not last.locked else _fail("Truhe %s bleibt verschlossen" % field)


func _chest_at(field: Vector2i) -> Chest:
	var map := _map()
	return map.chest_at(field) if map != null else null


## Vor das Feld `target` gehen (nächstes erreichbares Nachbarfeld), sich ihm zuwenden und dagegen laufen
func knock(target: Vector2i) -> bool:
	var map := _map()
	var player := _player()
	var start_map := GameState.active().map
	if map == null or player == null:
		return _fail("keine Erkundung")
	# Seiten nach Weglänge; bleibt eine ohne Wirkung (keine Eingangsseite), kommt die nächste
	var sides: Array = []
	for direction in Player.DIRECTION_VECTOR:
		var from: Vector2i = target - direction
		var path := [] if from == player.field else find_path(map, player.field, from)
		if from == player.field or not path.is_empty():
			sides.append([path.size(), from])
	if sides.is_empty():
		return _fail("kein Weg vor %s" % target)
	sides.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for side: Array in sides:
		var from: Vector2i = side[1]
		var seen := ui.lines.size()
		if not await walk_to(from):
			return false
		if _moved(from, start_map):
			return true   # unterwegs versetzt (siehe walk_to)
		var direction := Player.DIRECTION_VECTOR.find(target - from)
		# Eine Treppe nimmt die Gruppe erst beim Schritt auf sie zu (19.12.2026), nicht schon beim Hinschauen
		var stairs := _map().objects_at(target).any(func(object: Object) -> bool: return object is Stairs)
		if _player().facing == direction and not stairs:
			# Ein Fenster unterwegs kann auch ein Straßenereignis gewesen sein: Nur wenn am Ziel überhaupt etwas beim
			# Hinschauen auslöst, ist es erledigt
			if ui.lines.size() > seen and _look_target(target, direction):
				return await _settle()   # beim Ankommen schon ausgelöst (Blick auf Truhe, Hebel …)
			await face((direction + 1) % 4)   # Blickauslöser melden sich nur beim Hinwenden: kurz abwenden
		var before := ui.lines.size()
		if not await face(direction):
			if _moved(from, start_map):
				return await _settle()   # der Blick hat schon ausgelöst und die Gruppe versetzt
			return _fail("kann sich nicht nach %s wenden" % target)
		if _moved(from, start_map):
			return await _settle()   # Blickauslöser (z. B. die Portalwachen FK1) hat die Gruppe schon versetzt
		LocationEvents.whole_map_event = false   # ab hier antwortet das Ziel, nicht mehr die Straße
		_player().command(&"ui_up")
		if not await _idle():
			return false
		if ui.lines.size() > before or _moved(from, start_map):
			return await _settle()
		_log("       klopfe %s von %s: nichts, nächste Seite" % [target, from])
	return true


## Löst auf `target` schon der Blick etwas aus (Ereignis, Truhe, Feldobjekt)?
func _look_target(target: Vector2i, direction: int) -> bool:
	var map := _map()
	return map != null and (map.chest_at(target) != null or not map.objects_at(target).is_empty()
		or not map.event_triggers(EventTrigger.LOOK, target, direction).is_empty())


## Steht die Gruppe nicht mehr auf `from` in der Karte `start_map` (Treppe, Ereignis, Gebäude)? Nach einer Treppe kann
## sie in der neuen Karte zufällig auf denselben Koordinaten stehen
func _moved(from: Vector2i, start_map: String) -> bool:
	return _player() == null or _player().field != from or GameState.active().map != start_map or in_building()


## Wartet, bis eine halbe Sekunde lang kein neues Fenster kommt (Ereignisse mit mehreren Fenstern, z. B. die Portalwachen,
## melden zwischen zwei Fenstern kurz Leerlauf)
func _settle() -> bool:
	var quiet := 0
	while quiet < 15:
		var seen := ui.lines.size()
		if not await _idle():
			return false
		quiet = quiet + 1 if ui.lines.size() == seen else 0
	return true


func face(direction: int) -> bool:
	var player := _player()
	for i in 4:
		if player == null or player.facing == direction:
			break
		player.command(&"ui_right" if (direction - player.facing + 4) % 4 <= 2 else &"ui_left")
		await _idle()
		player = _player()
	return player != null and player.facing == direction


## Rückwärts in gerader Linie zum Feld (Pfeiltaste zurück, Blick vom Ziel weg), z. B. durch eine Falle, die Vorwärtsgehende
## härter trifft; endet, wenn ein Ereignis die Gruppe versetzt
func walk_backward(target: Vector2i) -> bool:
	var player := _player()
	if player == null:
		return _fail("keine Erkundung")
	var delta := target - player.field
	if delta != Vector2i.ZERO and delta.x != 0 and delta.y != 0:
		return _fail("%s liegt nicht in gerader Linie von %s" % [target, player.field])
	var direction := Player.DIRECTION_VECTOR.find(-delta.sign())
	if delta != Vector2i.ZERO and not await face(direction):
		return false
	var map_name := GameState.active().map
	while _player() != null and _player().field != target:
		var before := _player().field
		_player().command(&"ui_down")
		await _idle()
		if _player() == null or GameState.active().map != map_name:
			return true
		if _player().field == before:
			return _fail("rückwärts von %s nach %s blockiert" % [before, target])
		if (target - _player().field).sign() != delta.sign():
			return true   # ein Ereignis hat die Gruppe versetzt
	return true


func _step_to(field: Vector2i) -> bool:
	var player := _player()
	var direction := Player.DIRECTION_VECTOR.find(field - player.field)
	if direction < 0 or not await face(direction):
		return false
	player = _player()
	player.command(&"ui_up")
	await _idle()
	return _player() != null and _player().field == field


# --- Reise ---------------------------------------------------------------------------------------------------------

## Über die Weltkarte zu einem Ort (Anzeigename, Abkürzung, Kartenname oder Nummer einer Kreuzung): aus der Stadt auf ihre Kreuzung, kürzester
## Weg (auch unbekannte Strecken – der Bot kennt die Karte), Reise mit allen Ereignissen, Lagern und Kämpfen; endet,
## wenn die Gruppe im Zielort steht (die Frage „Stadt betreten?“ beantwortet `BotUi` mit Ja) bzw. an der Zielkreuzung
## eines Orts ohne Karte. Ein Spieltag dauert dabei `TRAVEL_DAY_MS`.
func travel_to(target: String) -> bool:
	_dress_for_season()
	var world_map: WorldMap = load(TravelMode.WORLD_MAP).instantiate()
	var place: TravelPlace = null
	var home_junction := -1
	var home_exits := PackedInt32Array()
	var names := PackedStringArray()
	for candidate in world_map.places():
		names.append(candidate.display_name)
		var maps := Array(candidate.junctions).map(func(id: int) -> String:
			return world_map.junction(id).arrival_map.to_upper() if world_map.junction(id) != null else "")
		if target.to_upper() in [candidate.display_name.to_upper(), candidate.abbreviation.to_upper()] \
				or target.to_upper() in maps:
			place = candidate
		if GameState.active().map.to_upper() in maps and home_junction < 0:
			home_junction = candidate.junctions[0]
			home_exits = candidate.junctions
	var targets: PackedInt32Array = place.junctions if place != null else PackedInt32Array()
	# Lowangen: die Burgruine (103) führt nur mit dem Schlüssel durch den Geheimgang hinein, sonst die Tore (7, 9)
	if targets.size() > 1 and TravelPlaces.TUNNEL_JUNCTION in targets:
		targets.remove_at(targets.find(TravelPlaces.TUNNEL_JUNCTION))
	# Kreuzung ohne Ort (Punktereignis wie Artherions Hütte, P87): Nummer statt Name
	if place == null and target.is_valid_int() and world_map.junction(int(target)) != null:
		targets = PackedInt32Array([int(target)])
	var arrival := ""
	for id in targets:
		if world_map.junction(id) != null and not world_map.junction(id).arrival_map.is_empty():
			arrival = world_map.junction(id).arrival_map.to_upper()
	# Mehrere Ausgänge (Sumpf): den mit dem kürzesten Weg, der nicht durch das Orklager vor Lowangen führt
	if home_exits.size() > 1 and home_exits.has(SWAMP_EXIT) and not targets.is_empty():
		var shortest := 0
		for exit_id in home_exits:
			var way := world_map.graph().shortest_path(exit_id, targets, func(route: TravelRoute) -> bool:
				return route.landscape != TravelRoute.Landscape.SWAMP and not route.from_junction in ORC_CAMP and not route.to_junction in ORC_CAMP)
			if not way.is_empty() and (shortest == 0 or way.size() < shortest):
				shortest = way.size()
				home_junction = exit_id
	# Name merken: mit der Weltkarte werden auch ihre Orte freigegeben
	var place_name := place.display_name if place != null else ("Kreuzung " + target if not targets.is_empty() else "")
	world_map.free()
	if place_name.is_empty():
		return _fail("Reiseziel %s unbekannt (Orte: %s)" % [target, ", ".join(names)])
	var day_ms := Settings.travel_day_ms
	Settings.travel_day_ms = TRAVEL_DAY_MS
	if SceneRouter.current_mode == &"exploration":
		if home_junction < 0:
			return _fail("die Karte %s hat keine Kreuzung auf der Weltkarte" % GameState.active().map)
		TravelPlaces.leave_to(home_junction)
		await tree.process_frame
	var mode := SceneRouter.current as TravelMode
	if mode == null:
		Settings.travel_day_ms = day_ms
		return _fail("nicht auf der Reise (%s)" % SceneRouter.current_mode)
	mode.apply_debug()
	var here: int = GameState.active().travel.junction
	# Sumpf (44) und Burgruine (103) nur als Ziel: dort endet die Route bzw. die Gruppe betritt den Sumpf
	var allowed := func(route: TravelRoute, swamp: bool) -> bool:
		if route.landscape == TravelRoute.Landscape.SWAMP and not swamp:
			return false
		for end in [route.from_junction, route.to_junction]:
			if end in JunctionGraph.STOP_IDS and end != here and not end in targets:
				return false
		return true
	# Wie ein Spieler, der die Sumpflöcher kennt (G-Sumpf: wer vorn geht, kann versinken): Sumpfstrecken nur, wenn es
	# keinen anderen Weg gibt
	var exits := mode.world_map.graph().shortest_path(here, targets, allowed.bind(false))
	if exits.is_empty():
		exits = mode.world_map.graph().shortest_path(here, targets, allowed.bind(true))
	var junctions := PackedInt32Array([here])
	for exit in exits:
		junctions.append(exit.target)
	_log("       Reise %s → %s über %s" % [here, place_name, junctions])
	# Wie ein Spieler: im Gebirge angeseilt (Reiseoption „anseilen“; A257 – wer stürzt, stürzt sonst zu Tode)
	if exits.any(func(exit: JunctionGraph.Exit) -> bool:
			return exit.route.landscape == TravelRoute.Landscape.MOUNTAINS) and not GameState.world.is_set(TravelMenus.ROPE_FLAG):
		GameState.world.set_flag(TravelMenus.ROPE_FLAG, 1)
		_log("       Reiseoption: im Gebirge anseilen")
	if exits.is_empty() or not mode.controller.walk_path(junctions):
		Settings.travel_day_ms = day_ms
		return _fail("kein Weg von Kreuzung %d nach %s" % [here, place_name])
	var waited := 0.0
	var ok := false
	var replans := 0
	var slept_in: CampMode = null
	var rest_nights := 0
	var stalled := 0.0
	var camp_place := ""
	var camps_here := 0
	while waited < TRAVEL_TIMEOUT:
		await tree.create_timer(0.25).timeout
		waited += 0.25
		if fmod(waited, 60.0) < 0.25:
			_log("       %d s: %s, %s" % [waited, SceneRouter.current_mode, _state_text()])
		var screen := SceneRouter.current as FightScreen
		if screen != null and not screen.auto_play:
			_take_over(screen)
		if SceneRouter.current_mode == &"exploration" and (arrival.is_empty()
				or GameState.active().map.to_upper() == arrival):
			ok = await _idle()
			break
		# Unterwegs zurück in einen anderen Ort (Flucht vor einer Patrouille, Ereignis): die Reise ist zu Ende
		if SceneRouter.current_mode == &"exploration" and waited > 2.0 and await _idle() 				and SceneRouter.current_mode == &"exploration":
			Settings.travel_day_ms = day_ms
			return _fail("Reise nach %s abgebrochen: Gruppe steht in %s (zuletzt: %s)" % [place_name,
				GameState.active().map, " | ".join(ui.lines.slice(-3))])
		# Am Ziel angekommen, aber nicht im Ort (kein Ende der Route, z. B. Burgruine ohne Schlüssel): nicht ewig warten
		var standing := SceneRouter.current as TravelMode
		if standing != null and not standing.controller.walking and GameState.active().travel.is_at_junction() \
				and GameState.active().travel.junction == junctions[-1]:
			stalled += 0.25
			if stalled >= 30.0:
				Settings.travel_day_ms = day_ms
				return _fail("Reise nach %s: an Kreuzung %d angekommen, aber nicht im Ort" % [place_name, junctions[-1]])
		else:
			stalled = 0.0
		if _game_over():
			Settings.travel_day_ms = day_ms
			return _fail("Spielende auf der Reise nach %s (Gruppe kampfunfähig; zuletzt: %s)" % [place_name,
				" | ".join(ui.lines.slice(-3))])
		_close_game_menu()
		# Gebäude unterwegs (Dorfherberge über ein Reiseereignis): wieder hinaus, die Reise geht weiter; an der
		# Zielkreuzung ist die Reise zu Ende (vorgegebene Antwort, z. B. die Herberge in Neulowangen)
		if in_building():
			var at := GameState.active().travel
			if arrival.is_empty() and at != null and at.is_at_junction() and at.junction in targets:
				_log("       Gebäude am Ziel: %s" % BuildingScreen.current.name)
				ok = true
				break
			_log("       Gebäude unterwegs: verlassen")
			BuildingScreen.current.leave()
			continue
		# Lager unterwegs (Dunkelheit, Erschöpfung): schlafen, danach geht die Reise weiter; ist die Gruppe nach der
		# Nacht noch erschöpft, bleibt das Lager offen und sie rastet weiter (höchstens MAX_REST_NIGHTS Nächte)
		var camp := SceneRouter.current as CampMode
		if camp != null and not _camp_busy:
			if camp != slept_in:
				slept_in = camp
				rest_nights = 0
				# Jeden Abend an derselben Stelle: ein Ereignis schickt die Gruppe immer wieder zurück (falsche Antwort)
				var at_camp := GameState.active().travel
				var stop := "%s %s %s" % [at_camp.junction, at_camp.section, at_camp.progress] if at_camp != null else ""
				camps_here = camps_here + 1 if stop == camp_place else 0
				camp_place = stop
				if camps_here >= 4:
					Settings.travel_day_ms = day_ms
					return _fail("Reise nach %s: %d Abende an derselben Stelle; zuletzt: %s" % [place_name, camps_here + 1,
						" | ".join(ui.lines.slice(-4))])
				_camp_night.call_deferred(camp)
			elif rest_nights < MAX_REST_NIGHTS:
				rest_nights += 1
				_log("       Lager: Gruppe erschöpft, weiter rasten (%d)" % rest_nights)
				_camp_night.call_deferred(camp)
			else:   # früher wartete der Bot hier bis zum Zeitlimit
				Settings.travel_day_ms = day_ms
				return _fail("Reise nach %s: Gruppe nach %d Rastnächten noch erschöpft (%s)" % [place_name, rest_nights,
					_party_text()])
		var travel := SceneRouter.current as TravelMode
		if travel == null or travel.controller.walking or travel.controller.is_held():
			continue
		var position := GameState.active().travel
		if not position.is_at_junction():
			continue
		if position.junction in targets:
			ok = arrival.is_empty()
			if ok:
				ok = await _idle()   # Punktereignis der Zielkreuzung zu Ende
				break
			continue   # wartet auf die Frage „Stadt betreten?“
		# steht unterwegs an einer Kreuzung (nach dem Lager, nach einem Ereignis): neu planen
		replans += 1
		if replans > 30:
			break
		var rest := travel.world_map.graph().shortest_path(position.junction, targets,
			func(_route: TravelRoute) -> bool: return true)
		var path := PackedInt32Array([position.junction])
		for exit in rest:
			path.append(exit.target)
		travel.controller.walk_path(path)
	Settings.travel_day_ms = day_ms
	return ok if waited < TRAVEL_TIMEOUT else _fail("Reise nach %s nach %d s nicht angekommen (%s, %s; %s)" % [
		place_name, TRAVEL_TIMEOUT, SceneRouter.current_mode, GameState.active().map, _state_text()])


# --- Zufallslauf ---------------------------------------------------------------------------------------------------

## Zufallslauf (Stufe 5): `steps` zufällige Handlungen auf der aktuellen Karte (drehen, gehen, Zeit), Antworten nach
## Zufall; nach jeder die Invarianten, am Ende der Speichern-Laden-Vergleich. Liefert, ob alles stimmt.
func monkey(seed_value: int, steps: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	ui.strategy = "random"
	ui.rng.seed = seed_value
	GameState.rules.dice.set_seed(seed_value)
	var home := GameState.active().map
	_log("== Zufallslauf Seed %d, %d Schritte, %s" % [seed_value, steps, home])
	var returns := 0
	for i in steps:
		if not errors.is_empty():
			break
		if in_building():
			BuildingScreen.current.leave()
			await _idle()
		var player := _player()
		if player == null:
			# hinaus auf die Reise (Wegweiser) oder an einen anderen Ort: zurück auf die Karte des Laufs
			returns += 1
			var info := MapLoader.info(home)
			SceneRouter.change_mode(&"exploration", {"map": home, "field": info.start_field, "facing": info.start_facing})
			await _idle()
			continue
		match rng.randi_range(0, 9):
			0, 1:
				player.command(&"ui_left" if rng.randi_range(0, 1) == 0 else &"ui_right")
			9:
				World.clock.advance(rng.randi_range(5, 60) * 60)
			_:
				player.command(&"ui_up")
		await _idle()
		_audit("Zufallsschritt %d" % i)
	var diffs := StateAudit.roundtrip()
	_check(diffs.is_empty(), "Speichern-Laden-Vergleich am Ende: %s" % ", ".join(diffs))
	_log("Ende: %s %s, %d Kämpfe, %d-mal die Karte verlassen, %d Fensterzeilen" % [GameState.active().map,
		GameState.active().field, ui.fights.size(), returns, ui.lines.size()])
	return errors.is_empty()


# --- Hilfen --------------------------------------------------------------------------------------------------------

func _player() -> Player:
	var mode := SceneRouter.current
	return mode.get_node_or_null("Screen/View3D/Player") as Player if mode != null else null


func _map() -> MapLoader:
	var mode := SceneRouter.current
	return mode.get_node_or_null("Screen/View3D/Map") as MapLoader if mode != null else null


## Warten, bis nichts mehr läuft: Gruppe steht, kein Ereignis, Erkundung (nach Kämpfen und Ortswechseln)
func _idle() -> bool:
	var waited := 0.0
	var fight_waited := 0.0
	while waited < STEP_TIMEOUT:
		await tree.process_frame
		await tree.process_frame
		waited += 2.0 / 60.0
		var mode := SceneRouter.current
		var player := _player()
		if player != null:
			player.move_duration = MOVE_SECONDS
			player.turn_duration = MOVE_SECONDS
		# Kämpfe ohne Ereignis (Begegnungen, Lager) kommen nicht über `BotUi.fight`: auch hier der Computerkampf; ein
		# Kampf darf länger dauern als ein Schritt
		var screen := mode as FightScreen
		if screen != null:
			if not screen.auto_play:
				_take_over(screen)
			fight_waited += 2.0 / 60.0
			waited = 0.0 if fight_waited < FIGHT_TIMEOUT else STEP_TIMEOUT
			continue
		var events: Node = mode.get_node_or_null("LocationEvents") if mode != null else null
		if SceneRouter.current_mode == &"exploration" and player != null and not player._animating \
				and (events == null or not events.busy):
			return true
		_close_game_menu()
		# Im Gebäude bzw. auf der Reise wartet das Spiel auf den Spieler: das ist Ruhe, das Drehbuch handelt
		if in_building() or SceneRouter.current_mode == &"travel":
			return true
	return _fail("nach %d s noch nicht zur Ruhe gekommen (%s)" % [STEP_TIMEOUT, _state_text()])


## Nacht im Lager wie ein umsichtiger Spieler: drei verschiedene Wachen (die ersten handlungsfähigen Helden), bei Bedarf
## Vorräte suchen und Kranke behandeln, dann schlafen
## Wie ein Spieler: den Wintermantel nur im Winter tragen (sonst Hitze und Durst), sonst im Gepäck mitnehmen
func _dress_for_season() -> void:
	var winter := GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER
	for hero in GameState.active_heroes():
		var worn := hero.item_at(TravelDSA2.CLOAK_SLOT)
		if not winter and worn != null and worn.item_index == TravelDSA2.WINTER_COAT:
			if hero.add_to_backpack(worn):
				hero.set_slot(TravelDSA2.CLOAK_SLOT, null, 0)
				_log("       %s packt den Wintermantel ein" % hero.character_name)
			else:
				_log("       %s behält den Wintermantel an (Gepäck voll)" % hero.character_name)
		elif winter and worn == null:
			var slot := hero.slot_of(TravelDSA2.WINTER_COAT)
			if not slot.is_empty():
				hero.set_slot(TravelDSA2.CLOAK_SLOT, hero.remove_one(slot), 1)
				_log("       %s zieht den Wintermantel an" % hero.character_name)


func _camp_night(camp: CampMode) -> void:
	_camp_busy = true
	_close_inventory_in(camp)
	_dress_for_season()
	var awake: Array = GameState.active_heroes().filter(func(hero: Hero) -> bool: return hero.can_act())
	var names: Array = awake.slice(0, CampMode.SHIFTS).map(func(hero: Hero) -> String: return hero.character_name)
	while names.size() < CampMode.SHIFTS:
		names.append("")
	var travel := GameState.active().travel
	_log("       Lager %d.%d.: Kreuzung %d, Abschnitt %d (%d), Plan %s; Wachen %s, schlafen; %s" % [World.clock.day,
		World.clock.month, travel.junction, travel.section, travel.progress, travel.plan, ", ".join(names), _party_text()])
	await camp.assign_guards(names)
	# Durst oder Hunger: wie ein Spieler „Vorräte suchen“ (Wasser, Jagd), die beiden Besten in Wildnisleben; bei Regen
	# nur in der Not (der Suchende holt sich dabei leicht einen Dumpfschädel, KRANKHEITEN.md)
	var need := SUPPLY_NEED if World.weather.level() not in CampDSA2.RAIN_LEVELS else SUPPLY_NEED_RAIN
	if GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.thirst >= need or hero.hunger >= need):
		var wilderness := Database.talent_by_index(CampDSA2.SKILL_WILDERNESS).talent_name
		awake.sort_custom(func(a: Hero, b: Hero) -> bool: return a.skill(wilderness) > b.skill(wilderness))
		for hero: Hero in awake.slice(0, CampMode.SUPPLY_TRIES):
			await camp.supplies(hero)
			_log("       Lager: %s sucht Vorräte" % hero.character_name)
			if not GameState.active_heroes().any(func(other: Hero) -> bool: return other.thirst >= SUPPLY_NEED):
				break
	await _treat_diseases("Lager")
	await camp.sleep()
	_camp_busy = false


## Ist nach der Jagd kein Platz im Gepäck, öffnet das Lager das Inventar des Finders und wartet: gleich wieder schließen
func _close_inventory_in(camp: CampMode) -> void:
	while _camp_busy and is_instance_valid(camp) and camp.is_inside_tree():
		var screen := camp.get_node_or_null(^"CharacterScreen") as CharacterScreen
		if screen != null and screen.visible:
			screen.close(true)
		await tree.process_frame


## Heiltränke wie ein Spieler über das Inventar: `hero_name` trinkt aus dem Gepäck der Gruppe, solange ihm mindestens
## HEAL_MISSING LE fehlen (erst starke, dann einfache Tränke)
func drink_potions(hero_name: String) -> bool:
	var heroes := GameState.active_heroes()
	var found := heroes.filter(func(member: Hero) -> bool: return member.character_name == hero_name)
	if found.is_empty():
		return _fail("heile: %s ist nicht in der aktiven Gruppe" % hero_name)
	var hero: Hero = found[0]
	for index: int in HEALING_POTIONS:
		while not hero.dead and hero.missing_life() >= HEAL_MISSING and _drink_one(heroes, hero, index):
			pass
	_log("       heile: %s" % _party_text())
	return true


## Vor einem Wasserfeld wie ein Spieler: Wer höchstens SWIM_SAFE_LIFE LE hat, den könnte ein misslungenes Schwimmen
## (bis 1W20 LE, Sumpf SU-15) bewusstlos machen – er trinkt vorher Heiltränke aus dem Gepäck der Gruppe
func _drink_before_swimming() -> void:
	var heroes := GameState.active_heroes()
	for hero in heroes:
		for index: int in HEALING_POTIONS:
			while not hero.dead and hero.life <= SWIM_SAFE_LIFE and _drink_one(heroes, hero, index):
				pass


func _drink_one(heroes: Array[Hero], hero: Hero, index: int) -> bool:
	for owner in heroes:
		for slot: String in owner.backpack.keys():
			var item := owner.item_at(slot)
			if item != null and item.item_index == index:
				var before := [item, owner.count_at(slot)]
				var answer: String = GameState.rules.items.consume(hero, slot, owner)
				if before == [owner.item_at(slot), owner.count_at(slot)]:   # nichts getrunken: sonst Endlosschleife
					_log("       %s kann %s nicht trinken: %s" % [hero.character_name, item.item_name, answer])
					return false
				_log("       %s trinkt %s" % [hero.character_name, item.item_name])
				return true
	return false


## Rasten wie ein Spieler über „Lager aufschlagen“ im Ortsmenü: Nacht für Nacht (Wachen, Vorräte, Kranke behandeln,
## schlafen), bis alle lebenden Helden volle LE haben oder `nights` Nächte vorbei sind; danach das Lager verlassen
func rest_in_camp(nights: int) -> bool:
	for night in nights:
		if GameState.active_heroes().all(func(hero: Hero) -> bool: return hero.dead or hero.life >= hero.max_life):
			break
		var explore := SceneRouter.current as ExplorationMode
		if explore == null:
			return _fail("rast: nicht in der Erkundung (%s)" % _state_text())
		var menu := explore.get_node_or_null("LocationMenu") as LocationMenu
		if menu == null:
			return _fail("rast: kein Ortsmenü")
		menu._camp()
		var camp: CampMode = null
		for i in 120:
			await tree.process_frame
			camp = SceneRouter.current as CampMode
			if camp != null and camp.is_node_ready():
				break
		if camp == null:
			return _fail("rast: kein Lager (%s)" % _state_text())
		await _camp_night(camp)
		# nach einem Lagergefecht steht die Gruppe schon wieder auf dem Feld
		camp = SceneRouter.current as CampMode
		if camp != null:
			camp.leave_camp()
		if not await _idle():
			return false
	_log("       rast: %s" % _party_text())
	return true


## Satt essen und trinken wie ein Spieler über das Inventar: Proviant gegen Hunger, Wasser gegen Durst, aus dem Gepäck
## der ganzen aktiven Gruppe (kein Alkohol)
func eat_fill() -> void:
	var heroes := GameState.active_heroes()
	for hero in heroes:
		if hero.dead or not hero.can_act():
			continue
		while hero.hunger > 0 and _eat_one(heroes, hero, FOOD_RATION):
			pass
		while hero.thirst > 0 and _eat_one(heroes, hero, FOOD_WATERSKIN):
			pass
	_log("       satt: %s" % _party_text())


## Ein Stück Gegenstand `index` aus dem Gepäck der Gruppe für `hero` (bei Wasserschläuchen nur nicht leere)
func _eat_one(heroes: Array[Hero], hero: Hero, index: int) -> bool:
	for owner in heroes:
		for slot: String in owner.backpack.keys():
			var food := owner.item_at(slot) as Food
			if food != null and food.item_index == index and food.fill != Food.Fill.EMPTY:
				GameState.rules.items.consume(hero, slot, owner)
				return true
	return false


## Heilkunde Krankheiten im Lager: jeden Kranken behandelt der beste andere handlungsfähige Held mit passenden Kräutern
## (wie ein Spieler über „Talent anwenden“), bevor die Krankheit die Gruppe ansteckt
func _treat_diseases(where: String) -> void:
	var heroes := GameState.active_heroes()
	for patient in heroes:
		var kind := patient.active_disease()
		if patient.dead or kind == 0 or patient.heal_block_seconds > 0:
			continue
		var healers: Array = heroes.filter(func(hero: Hero) -> bool:
			return hero != patient and hero.can_act() and not HealingSkills.find_herbs(hero, kind).is_empty())
		if healers.is_empty():
			# wie ein Spieler: das Kraut aus einem anderen Rucksack (auch dem des Kranken) dem besten Heiler reichen
			var best := _best_healer(heroes, patient)
			if best != null and _pass_herb(heroes, best, kind):
				healers = [best]
		if healers.is_empty():
			_log("       %s: niemand kann %s behandeln (Krankheit %d, Kräuter fehlen)" % [where, patient.character_name, kind])
			# Unterwegs ohne Kräuter und Heiler (Nutzerentscheidung 04.12.2026): bevor die Krankheit tötet, die Testhilfe
			if patient.life * 3 < patient.max_life:
				_log("       Notfall-Testhilfe: %s (Krankheit %d, LE %d/%d)" % [patient.character_name, kind, patient.life,
					patient.max_life])
				await _debug_command("status %s heal" % patient.character_name, false)
			continue
		healers.sort_custom(func(a: Hero, b: Hero) -> bool:
			return a.skill(HealingSkills.DISEASE) > b.skill(HealingSkills.DISEASE))
		var cured := await HealingSkills.heal_disease(healers[0], patient)
		_log("       %s: %s behandelt %s (Krankheit %d): %s" % [where, healers[0].character_name, patient.character_name,
			kind, "geheilt" if cured else "misslungen"])


func _best_healer(heroes: Array[Hero], patient: Hero) -> Hero:
	var best: Hero = null
	for hero in heroes:
		if hero != patient and hero.can_act() and (best == null
				or hero.skill(HealingSkills.DISEASE) > best.skill(HealingSkills.DISEASE)):
			best = hero
	return best


## Je ein Stück der Kräuter einer Wahl für die Krankheit `kind` aus der Gruppe an den Heiler; false = nicht vorhanden
func _pass_herb(heroes: Array[Hero], healer: Hero, kind: int) -> bool:
	for choice: Variant in HealingSkills.HERBS.get(kind, []):
		var needed: Array = choice if choice is Array else [choice]
		var holders: Array = needed.map(func(index: int) -> Variant:
			for hero in heroes:
				if not hero.slot_of(index).is_empty():
					return hero
			return null)
		if holders.has(null):
			continue
		for i in needed.size():
			var holder: Hero = holders[i]
			if holder == healer:
				continue
			var slot := holder.slot_of(needed[i])
			var item := _take_one(holder, slot)
			if not healer.add_to_backpack(item):
				holder.add_to_backpack(item)
				return false
			_log("       %s reicht %s %s" % [holder.character_name, healer.character_name, item.item_name])
		return true
	return false


## Zustand der Helden fürs Protokoll: tot/bewusstlos, LE, Hunger/Durst, Krankheiten und Gifte (Nummern), Proviant und Wasser
func _party_text() -> String:
	return " | ".join(GameState.active_heroes().map(func(hero: Hero) -> String:
		return "%s%s LE %d/%d H%d D%d%s%s P%d W%d" % [hero.character_name,
			" (tot)" if hero.dead else (" (bewusstlos)" if hero.unconscious else ""), hero.life, hero.max_life, hero.hunger, hero.thirst,
			_afflictions(" K", hero.diseases), _afflictions(" G", hero.poisons),
			hero.carried_count(45), hero.carried_count(30)]))


## Aktive Krankheiten bzw. Gifte als „ K[5]“ (in der Genesung nicht mehr; leer, wenn keine)
static func _afflictions(prefix: String, afflictions: Dictionary) -> String:
	var active := afflictions.keys().filter(func(kind: int) -> bool:
		return (afflictions[kind] as Affliction).state == Affliction.State.ACTIVE)
	return prefix + str(active) if not active.is_empty() else ""


## Spielende: kein Held der Gruppe mehr handlungsfähig (verlorener Kampf, Reise) bzw. Spielende-Zustand der Reise
func _game_over() -> bool:
	return TravelPlaces.is_game_over() or not GameState.active_heroes().any(func(hero: Hero) -> bool:
		return hero != null and hero.can_act())


## Das Spielmenü (Diskette) wieder schließen, falls eine Auswahl des Bots es geöffnet hat; die Fensterzeilen davor ins
## Protokoll (welche Auswahl dahin führte)
func _close_game_menu() -> void:
	var menu := tree.root.find_child("GameMenu", true, false) as GameMenu
	if menu != null and menu.visible:
		_log("       Spielmenü offen – geschlossen; davor: %s" % " | ".join(ui.lines.slice(-4)))
		menu.close()


## Einen Kampf ohne Ereignis (Begegnung, Lager) übernehmen: Computerkampf, im Protokoll vermerkt
func _take_over(screen: FightScreen) -> void:
	if ui.net_watching:
		return   # der Netzwächter führt diesen Kampf (`BotUi._watch_for_net`)
	screen.auto_play = true
	screen._auto_play.call_deferred()
	_log("       Kampf ohne Ereignis übernommen: %s" % (screen.fight.resource_path.get_file() if screen.fight != null else "?"))


## Was gerade läuft (Fehlersuche, wenn ein Schritt nicht zur Ruhe kommt)
func _state_text() -> String:
	var travel := SceneRouter.current as TravelMode
	if travel != null:
		var here := GameState.active().travel
		return "Reise: Kreuzung %d, Abschnitt %d, an Kreuzung %s, läuft %s, angehalten %s (%s, beschäftigt %s), Eingabe %s" % [
			here.junction, here.section, here.is_at_junction(), travel.controller.walking, travel.controller.is_held(),
			", ".join(travel.controller._holds.keys()), travel.controller._busy,
			InputManager._stack.map(func(c: int) -> String: return InputManager.Context.keys()[c])] 			+ ", Ereignissperre %d %s" % [InputManager.event_lock, EventRunner._active.map(
				func(runner: EventRunner) -> String: return "%s@%s" % [runner.flow.id if runner.flow != null else "?", runner._current_node])]
	var fight := SceneRouter.current as FightScreen
	if fight != null:
		return "Kampf %s, Runde %d, Menü %s, berechnet %s, am Zug %s" % [
			fight.fight.resource_path.get_file() if fight.fight != null else "?", fight.round_number,
			fight._menu.visible, fight.calculating, fight.active_slot.hero.character_name if fight.active_slot != null else "-"]
	var mode := SceneRouter.current
	var player := _player()
	var location_events: Node = mode.get_node_or_null("LocationEvents") if mode != null else null
	var windows: Array = Ui.get_children().filter(func(node: Node) -> bool: return node is CanvasItem and node.visible)
	return "Modus %s, Gruppe bewegt sich %s, Ereignis läuft %s, offene Fenster %d: %s" % [SceneRouter.current_mode,
		str(player._animating) if player != null else "-", str(location_events.busy) if location_events != null else "-",
		Ui.open_windows, ", ".join(windows.map(func(node: Node) -> String: return node.name))]


## Steht die Gruppe in einem Gebäude (Gebäudebildschirm offen)?
func in_building() -> bool:
	return BuildingScreen.current != null and is_instance_valid(BuildingScreen.current) and BuildingScreen.current.visible


func _audit(where: String) -> void:
	for problem in audit.check():
		errors.append("%s: %s" % [where, problem])


func _check(condition: bool, text: String) -> bool:
	if _quiet:
		return condition
	_log(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		errors.append(text)
	return condition


func _fail(text: String) -> bool:
	return _check(false, text)


func _log(line: String) -> void:
	protocol.append(line)
	print(line)
