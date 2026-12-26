extends Node
## Autoload `SceneRouter`: haengt genau einen Spielmodus in den `ModeSlot` der Hauptszene
## (`docs/GODOT_FAHRPLAN.md` 2.2/2.3): Erkundung, Kampf, Reise, Lager und Gebaeude (`MODES`). Nach einem Kampf
## kehrt er an Ort und Stelle zurueck (`fight`). Zwischensequenzen laufen nicht als Modus, sondern ueber `Ui`.

## Modusname -> Szene
const MODES := {
	&"exploration": "res://locations/ExplorationMode.tscn",
	&"fight": "res://combat/FightScreen.tscn",
	&"travel": "res://travel/TravelMode.tscn",
	&"camp": "res://camp/CampMode.tscn",
	&"building": "res://locations/buildings/BuildingMode.tscn",
}
## Eingabekontext je Modus (sonst Erkundung)
const BASE_CONTEXTS := {&"fight": InputManager.Context.FIGHT, &"travel": InputManager.Context.TRAVEL,
	&"camp": InputManager.Context.CAMP}
## Modi, in die ein Kampf zurückführt, so wie sie waren (die Lage steht in `Party.travel`, das Lager in
## `Party.building`); sonst die Erkundung an Ort und Stelle
const FIGHT_RETURN_MODES: Array[StringName] = [&"travel", &"camp"]
## Die Kampfszenen des Originals (`tools/build_fight_assets.gd`), Dateiname fight_NNN_<name>.tscn
const FIGHTS_DIR := "res://combat/fights/dsa/"
## So lange steht das Ergebnis eines Kampfs, bevor es zurueck in die Erkundung geht
const FIGHT_RESULT_SECONDS := 2.0

## Ein anderer Modus ist jetzt aktiv.
signal mode_changed(mode: StringName, node: Node)

## Der Knoten, in den die Modi gehaengt werden (`Main/ModeSlot`)
var slot: Node
## Name und Knoten des aktiven Modus
var current_mode: StringName
var current: Node
## Ergebnis des letzten Kampfs (`FightScreen.Result`); ein Modus, in den der Kampf zurückführt, liest es
var last_fight_result := -1
## Laufender Kampf (Speichern im Kampf, `FightSave`): wohin es danach geht, wie das Ereignis weiterläuft, das ihn begann
## (`EventRunner.continuation`), und ob sich überhaupt speichern lässt (nicht bei einem nicht fortsetzbaren Ereignis)
var fight_return := {}
var fight_continuation := {}
var fight_saveable := true
## Ausgänge des Kampfknotens je Ergebnis (wie `EventUi.fight`)
const RESULT_PORTS := {0: "won", 1: "fled", 2: "lost", 3: "unseen"}


## Den aktiven Modus durch `mode` ersetzen; liefert den neuen Modus-Knoten. `options` gehen vor
## dem Einhaengen an `configure(options)` des Modus, falls er eine hat (z. B. die Karte der
## Erkundung, der Kampf des Kampfbildschirms).
func change_mode(mode: StringName, options := {}) -> Node:
	assert(slot != null, "SceneRouter: kein ModeSlot gesetzt (Main.tscn starten)")
	assert(MODES.has(mode), "SceneRouter: unbekannter Modus %s" % mode)
	if current != null:
		current.queue_free()
		slot.remove_child(current)
		_stop_listening(current)
	current = (load(MODES[mode]) as PackedScene).instantiate()
	current_mode = mode
	InputManager.set_base_context(BASE_CONTEXTS.get(mode, InputManager.Context.EXPLORATION))
	if current.has_method("configure"):
		current.configure(options)
	slot.add_child(current)
	mode_changed.emit(mode, current)
	# erst beim Aufruf geladen: StateAudit greift auf GameState, World und den Spielstand zu (sonst Ladezyklus)
	load("res://core/state_audit.gd").debug_check("Moduswechsel zu %s" % mode)
	return current


## Der alte Modus lebt noch bis zum Ende des Bilds: Bis dahin darf er keine Taste mehr annehmen, sonst legte etwa seine
## Automap ihren Kontext auf den Stapel, wo ihn niemand mehr wegnimmt (F171)
func _stop_listening(old: Node) -> void:
	for connection in InputManager.action_pressed.get_connections():
		var listener := (connection.callable as Callable).get_object() as Node
		if listener != null and (listener == old or old.is_ancestor_of(listener)):
			InputManager.action_pressed.disconnect(connection.callable)


## Kampf `number` des Originals (0-170) starten (Debug-Konsole); wie `fight`, ohne auf das Ende zu
## warten. Liefert false, wenn es den Kampf nicht gibt.
func start_fight(number: int) -> bool:
	if fight_scene(number).is_empty():
		return false
	fight(number)
	return true


## Kampf `number` des Originals austragen und danach zurück in die Erkundung: dieselbe Karte, dasselbe
## Feld, derselbe Blick wie vor dem Kampf; von der Reise aus zurück auf die Reise (die Lage steht in
## `Party.travel`). `options` gehen mit an den Kampfbildschirm (z. B. `enemy_limit`). Liefert das Ergebnis
## (`FightScreen.Result`, auch in `last_fight_result`), −1 wenn es den Kampf nicht gibt. Beute und AP verteilt der
## Kampf beim Sieg selbst (G11.8, zusätzliche Beute über `options.loot`/`money`); die Folgen regelt das Ereignis.
func fight(number: int, options := {}) -> int:
	# Ein schon gebauter Kampf (dynamischer Kampf 171, `DynamicFight`) kommt als `scene` mit
	var scene: PackedScene = options.get("scene")
	var path := fight_scene(number) if scene == null else ""
	if scene == null and path.is_empty():
		return -1
	var map: String = current.map_name() if current != null and current.has_method("map_name") else ""
	var back_mode := current_mode if current_mode in FIGHT_RETURN_MODES else &"exploration"
	var party := GameState.active()
	var back := {"map": map}
	if back_mode != &"exploration":
		back = {}
	elif not party.map.is_empty():
		back.merge({"field": party.field, "facing": party.facing})
	# Visibili: Eine Gruppe aus einem einzigen unsichtbaren Helden bemerkt niemand – der Kampf
	# findet nicht statt (Rückgabe 3). Zurück in den Modus wie nach einem Kampf, damit Lager und Reise weiterlaufen
	if unseen(party):
		last_fight_result = FightScreen.Result.UNSEEN
		change_mode(back_mode, back)
		return FightScreen.Result.UNSEEN
	fight_return = {"mode": String(back_mode), "map": back.get("map", ""),
		"field": [back.field.x, back.field.y] if back.has("field") else [], "facing": back.get("facing", 0)}
	fight_continuation = options.get("continuation", {})
	fight_saveable = options.get("saveable", true)
	var screen: FightScreen = change_mode(&"fight", options.merged({"fight": scene if scene != null else load(path), "map": map,
		"number": number}))
	return await _after_fight(screen)


## Den Kampf abwarten, das Ergebnis zeigen, zurück in den Modus davor
func _after_fight(screen: FightScreen) -> int:
	var back_mode := StringName(fight_return.get("mode", "exploration"))
	var back := {}
	if back_mode == &"exploration":
		back = {"map": fight_return.get("map", "")}
		var field: Array = fight_return.get("field", [])
		if field.size() == 2:
			back.merge({"field": Vector2i(int(field[0]), int(field[1])), "facing": int(fight_return.get("facing", 0))})
	var brawl := screen.brawl != null   # jetzt merken: nach dem Ende kann der Bildschirm schon weg sein
	# Schon beim Aufbau zu Ende (kein Held kann handeln)? Dann kommt kein Signal mehr
	var result: FightScreen.Result = (screen.final_result if screen.final_result >= 0 else await screen.finished) as FightScreen.Result
	last_fight_result = result
	await get_tree().create_timer(FIGHT_RESULT_SECONDS).timeout
	fight_return = {}
	fight_saveable = true
	var beaten := not brawl and result in [FightScreen.Result.DEFEAT, FightScreen.Result.FLED]
	# Außerhalb eines Ereignisses (Lagergefecht, Überfall unterwegs) schaltet niemand sonst auf eine andere Gruppe um
	# erst beim Aufruf geladen (Ladezyklus über GameState)
	var aftermath: Script = load("res://combat/fight_aftermath.gd")
	if beaten and fight_continuation.is_empty() and not (load("res://events/event_runner.gd") as Script).call("is_any_running") \
			and await aftermath.call("next_group"):
		return result
	change_mode(back_mode, back)
	if beaten:
		if result == FightScreen.Result.FLED:
			await aftermath.call("scatter_with_text", FightScreen.escaped)
		await aftermath.call("dismiss_lonely_guest")
	return result


## Einen gespeicherten Kampf fortsetzen (Laden, `SaveSerializer.load_game`): Szene aus Nummer bzw. Bauplan, Zustand
## einsetzen; nach dem Kampf zurück wie gespeichert und das Ereignis fortsetzen, das ihn begonnen hat
func resume_saved_fight(data: Dictionary) -> void:
	var save_script: Script = load("res://combat/fight_save.gd")   # erst beim Aufruf (Ladezyklus über FightScreen)
	var scene: PackedScene = save_script.call("scene_for", data)
	fight_return = data.get("return", {})
	var continuation: Dictionary = data.get("continuation", {})
	fight_continuation = continuation
	fight_saveable = true
	if scene == null:
		push_error("SceneRouter: gespeicherter Kampf %s fehlt" % data.get("number"))
		return
	var options: Dictionary = data.get("options", {}).duplicate()
	options.merge({"fight": scene, "map": data.get("map", ""), "number": int(data.get("number", -1)), "restore": data})
	var screen: FightScreen = change_mode(&"fight", options)
	var result := await _after_fight(screen)
	fight_continuation = {}
	if not continuation.is_empty():
		await (load("res://events/event_runner.gd") as Script).call("resume", continuation,
			"driven_off" if result == 0 and FightScreen.driven_off else RESULT_PORTS.get(result, "won"))


## Gruppe aus genau einem Helden, der unsichtbar ist (Zeittyp 11)
static func unseen(party: Party) -> bool:
	var members := party.members.filter(func(hero: Hero) -> bool: return hero != null)
	return members.size() == 1 and (members[0] as Hero).has_spell_state(TimedEffect.Kind.INVISIBLE)


## Pfad der Kampfszene `number`, "" wenn es sie nicht gibt
func fight_scene(number: int) -> String:
	return Database.fight_scene_path(number)
