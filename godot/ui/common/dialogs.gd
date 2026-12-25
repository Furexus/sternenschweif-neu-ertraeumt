class_name Dialogs
extends RefCounted
## Rückfragen an den Spieler (G18.10, CODE_DURCHSICHT S6): Hinweis, Ja/Nein, Auswahl, Zahl, Dokument. Diese
## Umsetzung zeigt die Fenster des Spiels (`Ui`); Prüfläufe und ein Bot setzen eine Unterklasse mit vorgegebenen
## Antworten ein. Die aktive Instanz hält `Ui.dialogs` - wer sie tauscht, beantwortet alle Rückfragen der Regeln
## (Türen, Truhen, Heiltalente, Tollwut, Magie, Lager). Die Fenster der Ereignisse (`EventUi`) erben davon.


## Hinweis; ein Klick schließt ihn, mit `timeout` (Sekunden) auch die Zeit
func message(text: String, timeout := 0.0) -> void:
	await Ui.message(text, timeout)


## Ja/Nein-Frage; true bei Ja
func confirm(text: String) -> bool:
	return await Ui.confirm(text)


## Auswahl aus `options` (Texte); der Index, −1 bei Abbruch
func choose(title: String, options: Array, disabled: Array = [], tooltips: Dictionary = {}) -> int:
	return await Ui.choose(title, options, disabled, tooltips)


## Zahl von `minimum` bis `maximum`; `PopupNumber.CANCELLED` bei Abbruch
func number(question: String, minimum: int, maximum: int) -> int:
	return await Ui.number(question, minimum, maximum)


## Eine ACE-Animation einmal mitten im Bild (`Ui.ace`)
func animation(ace: String) -> void:
	await Ui.ace(ace)


## Ein Dokument als Bild
func document(image: Texture2D) -> void:
	await Ui.document(image)
