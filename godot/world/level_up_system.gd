class_name LevelUpSystem
extends Node
## Stufenaufstieg (Teil des Autoloads `World`, Inventar vom 11.11.2026): Bekommt ein Held der Gruppen AP dazu
## (`EventBus.adventure_points_gained`), steigt er jede erreichte Stufe sofort auf (`AdvancementRules.advance`, Meldung
## CMASK 75 und Tagebuch wie im Original). Die Steigerungen verteilt der Spieler danach im Inventar (rote Pfeile neben der
## Stufe); im Anfängermodus erledigt das gleich der Computer. Sonst fragt das Spiel, ob gleich gesteigert wird (PT40).
## Steigen mehrere Helden auf, geht das der Reihe nach (Playtest 20.12.2026): Meldung, Frage, bei Ja das Inventar dieses
## Helden (auch über mehrere Stufen); erst wenn es wieder zu ist, kommt der nächste Held.

## Meldung zum Stufenaufstieg
const TEXT_LEVEL := 75
## Frage nach dem Aufstieg (eigener Text, PT40)
const TEXT_RAISE_NOW := "Wollt Ihr die Werte von %s gleich steigern?"
## Musik des Stufenaufstiegs (STATUS)
const STATUS_MUSIC := 5

## Helden, deren Prüfung schon ansteht (mehrere AP-Gewinne in einem Bild zählen einmal), in dieser Reihenfolge
var _pending: Array[Hero] = []
## Läuft gerade die Abarbeitung der Warteschlange?
var _busy := false


func _ready() -> void:
	EventBus.adventure_points_gained.connect(_on_gained)


func _on_gained(hero: Hero) -> void:
	if hero in _pending:
		return
	_pending.append(hero)
	if not _busy:
		_work.call_deferred()


## Ein Held nach dem anderen: der nächste erst, wenn Meldung, Frage und Inventar des vorigen erledigt sind
func _work() -> void:
	if _busy:
		return
	_busy = true
	while not _pending.is_empty():
		await _check(_pending.pop_front())
	_busy = false


func _check(hero: Hero) -> void:
	# Nur Helden im Spiel (in einer Gruppe oder als Gast), nicht lose Ressourcen in Prüfungen
	if hero == null or not _in_play(hero) or GameState.rules == null:
		return
	if GameState.rules.advancement.advance(hero) > 0:
		# Musik 5 (STATUS) wie im Original, solange die Meldung steht
		Music.push(MusicTrack.by_id(STATUS_MUSIC))
		await Ui.message(NltTexts.text("CMASK", TEXT_LEVEL) % hero.character_name.capitalize())
		Music.pop()
		await offer_raise(hero)


## Gleich steigern? (PT40) Außerhalb des Kampfs fragt das Spiel nach dem Aufstieg, ob der Spieler die Steigerungen
## jetzt verteilt, und öffnet dann das Inventar des Helden (rote Pfeile); sonst bleiben sie bis später offen. Nicht im
## Anfängermodus (der Computer hat schon verteilt) und nicht bei eingesetzten Rückfragen (Bot, Prüfläufe). Kehrt erst
## zurück, wenn das Inventar wieder geschlossen ist (der nächste aufgestiegene Held wartet so lange)
func offer_raise(hero: Hero) -> bool:
	if Ui._scripted() or SceneRouter.current == null or SceneRouter.current_mode == &"fight" \
			or not GameState.rules.advancement.has_open_steps(hero):
		return false
	if not await Ui.confirm(I18n.t(TEXT_RAISE_NOW) % hero.character_name):
		return false
	var screen := SceneRouter.current.find_child("CharacterScreen", true, false) as CharacterScreen
	if screen == null and SceneRouter.current.has_method("show_heroes"):
		SceneRouter.current.call("show_heroes")   # die Reise legt ihren Charakterbildschirm erst bei Bedarf an
		screen = SceneRouter.current.find_child("CharacterScreen", true, false) as CharacterScreen
	if screen == null:
		return false
	screen.open_for(hero)
	# Warten, bis der Spieler das Inventar schließt (auch, wenn der Modus samt Bildschirm verschwindet)
	while is_instance_valid(screen) and screen.visible:
		await get_tree().process_frame
	return true


func _in_play(hero: Hero) -> bool:
	for group: Party in GameState.groups:
		if hero in group.members:
			return true
	return hero == GameState.guest
