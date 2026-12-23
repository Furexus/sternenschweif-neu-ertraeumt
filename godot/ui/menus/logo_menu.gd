class_name LogoMenu
extends RefCounted
## Menü „Spiel-Optionen“ beim Klick aufs DSA-Logo (im Original auch F9 –
## hier ist F9 das Schnellladen): Spiel-Optionen (das Spielmenü), Tagebuch (erst wenn das Spiel begonnen
## hat, `DiaryScreen`) und Credits (die des Originals, `Credits.show_original`, G13.3).

## GLOBLTXT: „Spiel-Optionen“, „Tagebuch“, „Credits“
const TEXT_GAME_OPTIONS := 404
const TEXT_DIARY := 402
const TEXT_CREDITS := 401
## Eigener Hinweis (kein Originaltext)

## Eigener Menüpunkt der Zeitanzeige (kein Originaltext): Datum und Uhrzeit wie mit F4
const TEXT_DATE_TIME := "Datum und Uhrzeit"

enum Choice { DATE_TIME, GAME_OPTIONS, DIARY, CREDITS }


## `with_date`: zuerst „Datum und Uhrzeit“ (Klick auf die Zeitanzeige der 3D-Ansicht, `TimeDisplay`)
static func run(with_date := false) -> void:
	var choices: Array[Choice] = []
	if with_date:
		choices.append(Choice.DATE_TIME)
	choices.append(Choice.GAME_OPTIONS)
	if GameState.world.game_started:
		choices.append(Choice.DIARY)
	choices.append(Choice.CREDITS)
	var texts := {Choice.GAME_OPTIONS: TEXT_GAME_OPTIONS, Choice.DIARY: TEXT_DIARY, Choice.CREDITS: TEXT_CREDITS}
	var index: int = await Ui.choose("", choices.map(func(choice: Choice) -> String:
		return tr_text(TEXT_DATE_TIME) if choice == Choice.DATE_TIME else NltTexts.text("GLOBLTXT", texts[choice])))
	if index < 0:
		return
	match choices[index]:
		Choice.DATE_TIME:
			await Ui.message(GameState.rules.calendar.date_text(World.clock), 0.0, true)
		Choice.GAME_OPTIONS:
			var menu := (Engine.get_main_loop() as SceneTree).root.find_child("GameMenu", true, false) as GameMenu
			if menu != null:
				menu.open()
		Choice.DIARY:
			await Ui.diary()
		Choice.CREDITS:
			await Credits.show_original()


## Eigene Texte übersetzen (die Klasse ist kein Node, `tr` gibt es hier nicht)
static func tr_text(text: String) -> String:
	return TranslationServer.translate(text)

