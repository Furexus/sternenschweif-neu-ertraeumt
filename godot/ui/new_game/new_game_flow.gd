class_name NewGameFlow
extends RefCounted
## Ablauf „Neues Spiel“ (G13.1): Startbildschirm (`NewGameSetup`), dann je nach Wahl die vorgefertigte Gruppe, der
## Import aus der Schicksalsklinge (`Dsa1ImportScreen`, G13.1c) oder die Charaktererschaffung (`CharacterGeneration`),
## danach das Spiel. Dazu die Erschaffung im Tempel (Icon 64,
## `TempleService`). Beide Bildschirme laufen über `Ui.run_scene` (über allem, Tastatur beim Fenster).
##
## **Startzustand** (G13.1a, wie das Original und `START.GAM`): Uhr 8:00, Rohalstag 15. Rahja 17 Hal (`Clock.reset`), Merker
## mit den Startwerten (`WorldState.START_COUNTERS`), die Gruppe in Kvirasim auf Feld (15, 8) mit Blick nach Westen –
## **im** Peraine-Tempel (Ort Tempel). Wer ihn verlässt, steht davor; der erste Schritt auf den
## Marktplatz bringt Elsurion (K1). Der Tempel schreibt beim Betreten den Spielbeginn ins Tagebuch.

const SETUP := "res://ui/new_game/NewGameSetup.tscn"
const GENERATION := "res://ui/character_generation/CharacterGeneration.tscn"
const DSA1_IMPORT := "res://ui/new_game/Dsa1ImportScreen.tscn"
const TEXT_NO_PREMADE := "Die vorgefertigte Gruppe lässt sich nicht laden. Was fehlt, steht in der Datei helden.txt im Benutzerordner des Spiels."


## Startbildschirm und, bei „Neue Gruppe“, die Erschaffung. true, wenn ein Spiel begonnen hat; false = zurück ins
## Hauptmenü (nichts verändert)
static func run() -> bool:
	while true:
		var setup: Node = load(SETUP).instantiate()
		var choice: Variant = await Ui.run_scene(setup)
		if not choice is Dictionary or (choice as Dictionary).is_empty():
			return false
		var automatic: bool = choice.get("automatic", false)
		var difficulty: Difficulty = choice.get("difficulty", Difficulty.of(Difficulty.Level.NORMAL))
		if choice.get("group", 0) == NewGameSetup.Group.PREMADE:
			_start_world(automatic, difficulty)
			GameState.fill_demo_group()
			HeroReport.note("Neues Spiel, „Vorgefertigte Gruppe“: %d Helden in der Gruppe" % GameState.active().members.size())
			if GameState.active().members.is_empty():
				# nie mit einer leeren Gruppe im Tempel stehen, ohne dass jemand weiß, warum
				await Ui.choose(I18n.t(TEXT_NO_PREMADE), [I18n.t("Verstanden")])
				continue
			_enter()   # läuft weiter, bis die Gruppe im Tempel steht
			return true
		if choice.get("group", 0) == NewGameSetup.Group.DSA1_IMPORT:
			# Den Spielmodus wählt der Startbildschirm (Forum B-57: das Original setzt immer Anfänger)
			var imported: Variant = await Ui.run_scene(load(DSA1_IMPORT).instantiate())
			if not imported is Dictionary or (imported as Dictionary).is_empty():
				continue   # zurück zum Startbildschirm
			_start_world(automatic, difficulty)
			for hero: Hero in imported.heroes:
				GameState.add_hero(hero, GameState.active_group)
			GameState.active().money_heller = int(imported.purse)
			_enter()
			return true
		# Die Erschaffung fragt den Spielmodus (Computer verteilt), deshalb steht er vorher
		var previous_mode := GameState.game_mode
		GameState.game_mode = GameState.GameMode.BEGINNER if automatic else GameState.GameMode.ADVANCED
		HeroReport.note("Neues Spiel, „Neue Gruppe“: Heldenerschaffung geöffnet")
		var heroes := await create_heroes([])
		if heroes.is_empty():
			GameState.game_mode = previous_mode
			if CharacterGeneration.main_menu_requested:
				CharacterGeneration.main_menu_requested = false
				return false   # „Zurück zum Hauptmenü“ in der Erschaffung
			continue   # abgebrochen: zurück zum Startbildschirm
		_start_world(automatic, difficulty)
		for hero: Hero in heroes:
			GameState.rules.creation.give_starting_gear(hero)
			GameState.add_hero(hero, GameState.active_group)
		_enter()
		return true
	return false


## Die Erschaffung zeigen; `existing` = Helden, die schon in der Gruppe sind; `for_new_game` = beim Spielbeginn (Hinweis,
## wenn nicht alle sechs Plätze belegt sind). Liefert die neuen, fertigen Helden.
static func create_heroes(existing: Array[Hero], for_new_game := true) -> Array[Hero]:
	var generation: CharacterGeneration = load(GENERATION).instantiate()
	generation.setup(existing, for_new_game)
	var created: Variant = await Ui.run_scene(generation)
	var result: Array[Hero] = []
	if created is Array:
		for hero: Variant in created:
			if hero is Hero:
				result.append(hero)
	return result


static func _start_world(automatic: bool, difficulty: Difficulty = null) -> void:
	GameState.new_game()
	if difficulty != null:
		GameState.difficulty = difficulty
	# Jedes neue Spiel würfelt anders, außer mit festem Seed (Optionen, Seite „Spiel“); der Spielstand behält danach
	# Seed und Zustand
	if Settings.dice_seed_mode == Settings.DiceSeed.FIXED:
		GameState.rules.dice.set_seed(Settings.dice_seed)
	else:
		GameState.rules.dice.new_seed()
	GameState.game_mode = GameState.GameMode.BEGINNER if automatic else GameState.GameMode.ADVANCED
	World.clock.reset()
	World.event_clock.restore_waiting([])   # was im vorigen Spiel noch wartete, gehört nicht hierher


## Karte, Feld und Blick des Spielbeginns und das Feld des Tempels, in
## dem die Gruppe steht (Peraine-Tempel, Eingang von Westen)
const START_MAP := "KVIRASIM"
const START_FIELD := Vector2i(15, 8)
const START_FACING := 3
const START_TEMPLE_FIELD := Vector2i(16, 8)


static func _enter() -> void:
	var party := GameState.active()
	party.map = START_MAP
	party.field = START_FIELD
	party.facing = START_FACING
	SceneRouter.change_mode(&"exploration", {"map": START_MAP, "field": START_FIELD, "facing": START_FACING})
	await enter_start_temple()


## Die Gruppe in den Tempel des Spielbeginns stellen (sobald die Erkundung steht); false, wenn er fehlt
static func enter_start_temple() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	for i in 30:
		var map := EventLocation.map()
		var screen := EventLocation.building_screen()
		if map != null and map.entrance_at(START_TEMPLE_FIELD) != null and screen != null and screen.is_node_ready():
			return await screen.enter_entrance(map.entrance_at(START_TEMPLE_FIELD))
		await tree.process_frame
	push_warning("NewGameFlow: Starttempel in %s nicht gefunden" % START_MAP)
	return false
