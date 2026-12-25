class_name EventUi
extends Dialogs
## Fenster und Eingaben des Ereignisläufers (`EventRunner.ui`). Diese Umsetzung zeigt die Fenster des
## Spiels (`Ui.event_window`, `Ui.number`, `Ui.choose`); Prüfläufe setzen eine Unterklasse mit
## vorgegebenen Antworten ein (`Ui.event_ui_override`). Die einfachen Rückfragen erbt sie von `Dialogs`.

const TEXT_HIDDEN_CHECK := "Verdeckte Probe"

## Der nächste Kampf nur mit diesem Helden (Engine `solo_fighter`, Waldschrat und Baron; die übrigen stehen abseits)
var solo: Hero = null
## Offene Szene mit großem Bild (`open_scene`): Texte und Antworten erscheinen darin statt in Fenstern
var _scene: EventScene = null


## Text mit Titel, Bild (Textknoten mit `image`) und Antworten [{"text", "disabled", "tooltip"}];
## liefert den Index der Antwort, −1 ohne Antworten bzw. bei Abbruch
func show_text(title: String, text: String, image: Dictionary, options: Array, cancelable: bool) -> int:
	if is_instance_valid(_scene):
		return await _scene.show_text(text, options, cancelable, image.has("voice"))
	return await Ui.event_window(title, text, image, options, cancelable)


## Die Animation `bob_file` bildfüllend zeigen (`EventScene`), bis `close_scene` oder zum nächsten Kampf; in Prüfläufen
## ohne Hauptszene nichts
func open_scene(bob_file: String) -> void:
	if SceneRouter.slot != null:
		_scene = await Ui.open_event_scene(bob_file)


func close_scene() -> void:
	if is_instance_valid(_scene):
		Ui.close_event_scene(_scene)
	_scene = null


## Zahl von `minimum` bis `maximum`; `Ui.CANCELLED` bei Abbruch
func ask_number(text: String, minimum: int, maximum: int) -> int:
	return await Ui.number(text, minimum, maximum)


## Texteingabe; null bei Abbruch
func ask_text(text: String, max_length: int) -> Variant:
	return await Ui.event_window("", text, {}, [], true, max_length)


## Bis zu `maximum` Helden wählen lassen (nacheinander); leer bei Abbruch
func choose_heroes(title: String, candidates: Array[Hero], maximum: int) -> Array[Hero]:
	var chosen: Array[Hero] = []
	var left := candidates.duplicate()
	while chosen.size() < maximum and not left.is_empty():
		var names: Array = left.map(func(hero: Hero) -> String: return hero.character_name)
		var index := await Ui.choose(title, names)
		if index < 0:
			break
		chosen.append(left[index])
		left.remove_at(index)
	return chosen


## Probe zeigen (Optionen `Settings.check_dice`, `check_dice_sound`, `hidden_checks_open`): offen das
## Würfelfenster, verdeckt nur Würfelgeräusch und Hinweis „Verdeckte Probe“; `corner` aus
## `Ui.CORNERS` (Feld `dice_position` des Knotens)
func show_check(title: String, sides: int, values: Array[int], success: bool, hidden: bool, corner: String) -> void:
	if hidden and not Settings.hidden_checks_open:
		if Settings.check_dice_sound:
			Audio.play_sound(DiceWindow.ROLL_SOUND, 1.0, DiceWindow.ROLL_SOUND_GAP)
		if Settings.check_dice:
			await Ui.corner_notice(I18n.t(TEXT_HIDDEN_CHECK), corner)
		return
	if not Settings.check_dice:
		if Settings.check_dice_sound:
			Audio.play_sound(DiceWindow.ROLL_SOUND, 1.0, DiceWindow.ROLL_SOUND_GAP)
		return
	await Ui.check_roll(title, sides, values, success, corner, Settings.check_dice_sound)


## Proben mehrerer Helden zugleich (`entries`: [{"title", "values", "success"}]): alle Würfelfenster gleichzeitig,
## neben- und untereinander von der Ecke aus
func show_checks(entries: Array, sides: int, hidden: bool, corner: String) -> void:
	if entries.size() == 1:
		await show_check(entries[0].title, sides, entries[0].values, entries[0].success, hidden, corner)
		return
	if not Settings.check_dice:
		if Settings.check_dice_sound:
			Audio.play_sound(DiceWindow.ROLL_SOUND, 1.0, DiceWindow.ROLL_SOUND_GAP)
		return
	await Ui.check_rolls(entries, sides, corner, Settings.check_dice_sound)


## Hinweis, wer eine Probe nicht bestanden hat (eine Zeile je Held), in der Ecke; ohne Zeilen nichts
func show_failed(lines: PackedStringArray, corner: String) -> void:
	if not lines.is_empty():
		await Ui.corner_notice("\n".join(lines), corner)


## Kampf `number` des Originals (Knoten `combat`, `SceneRouter.fight`); Ausgang „won“, „fled“ oder
## „lost“, "" = es gibt keine Kampfszene (Pipeline) oder kein Hauptszene (Prüfläufe)
func fight(fight_number: int, enemy_limit := 0, extra := {}) -> String:
	if SceneRouter.slot == null:
		return ""
	close_scene()
	# Dynamischer Kampf (171): die Szene entsteht aus der Dungeonkarte um die Gruppe (DynamicFight)
	if fight_number == DynamicFight.NUMBER:
		var scene := DynamicFight.scene_here(extra.get("groups", []))
		if scene == null:
			return ""
		extra = extra.duplicate()
		extra["scene"] = scene
	var options := {"enemy_limit": enemy_limit}
	options.merge(extra)
	if solo != null:
		options["only_heroes"] = [solo]
		solo = null
	match await SceneRouter.fight(fight_number, options):
		FightScreen.Result.VICTORY:
			return "driven_off" if FightScreen.driven_off else "won"
		FightScreen.Result.FLED:
			return "fled"
		FightScreen.Result.DEFEAT:
			return "lost"
		FightScreen.Result.UNSEEN:
			return "unseen"
	return ""


## Heldenansicht von `hero` öffnen und warten, bis sie zu ist (A78, Engine `hero_screen`); ohne Bildschirm nichts
func hero_screen(hero: Hero) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen := tree.root.find_child("CharacterScreen", true, false) as CharacterScreen
	if screen == null:
		return
	screen.open_for(hero)
	await screen.closed


## Godot-Szene (Knoten „Godot-Szene“) zeigen; liefert, was sie mit `finished` meldet. Ohne Hauptszene (Prüfläufe) null.
func run_scene(scene: PackedScene) -> Variant:
	if SceneRouter.slot == null:
		return null
	return await Ui.run_scene(scene.instantiate())


## Echtzeit warten; true, wenn der Spieler mit Klick oder Taste unterbricht
func wait(seconds: float) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_just_pressed(&"ui_accept"):
			return true
	return false
