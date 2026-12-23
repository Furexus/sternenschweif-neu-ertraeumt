class_name GameOver
extends Node
## Spielende ohne Sieg (G13.2, `docs/regeln/INTRO_OUTRO.md` §5): wacht über alle Wege dorthin und zeigt dann den
## Spielende-Bildschirm (`EndingScreen`), danach das Hauptmenü (wie das Disk-Menü des Originals im Modus 1: nur
## laden – hier Fortsetzen, Laden, Neues Spiel, Beenden). Hängt als Knoten unter der Hauptszene (`main.gd`).
##
## Original: Die Hauptschleife läuft, solange der Spielzustand 0 ist.
## - **1 – Gefangenschaft bzw. tote Gruppe**: Bild DEATH.AIF, Musik 0x22 (GAMEOVER), 5 Sekunden. Gesetzt von den
##   Ereignissen der Gefangennahme (Ordensburg LOW48, Heerlager P7/P9, Zwerge FK2, Lynchmob G17, Hinrichtung TH12 …),
##   vom Reisezustand 1 (alle tot oder niemand marschfähig, `TravelPlaces.game_over`, Lager) und von
##   der Prüfung nach jedem Schaden: lebt kein Held mehr (Vermutung zum Gast: der Gast allein zählt nicht).
## - **4 – Salamanderstein verloren** (Tageswechsel in Lowangen, LW24-Spielende) und **8 – Ingramosch tot**
##   (stirbt der Gast Nummer 2): Endsequenz, Bild TIME_OUT.AIF mit den Texten
##   SEQUENCE 45 (Imitat, Gegenstand 252, in der Gruppe) bzw. 48 bzw. 47, dann 46.
##
## Ereignisse melden ihr Ergebnis `game_over` (`EventRunner`, `DialogRunner`) über `EventBus.game_over`; nach einem
## Kampf und nach jedem Tod außerhalb des Kampfs prüft der Wächter selbst (`evaluate`).

const SCREEN := "res://ui/game_over/EndingScreen.tscn"

enum Reason { NONE = 0, DEAD = 1, STONE_LOST = 4, INGRAMOSCH = 8 }

## Ereignisse, die nicht mit Bild DEATH enden
const EVENT_REASONS := {"lowangen.LW24-Spielende": Reason.STONE_LOST}
## Gast-NPC Ingramosch (`Hero.npc_id`)
const INGRAMOSCH_NPC := 2
## Das Imitat des Salamandersteins (die Endsequenz fragt danach)
const IMITATION_ITEM := 252
## Texte SEQUENCE.LTX
const TEXT_STONE_GONE := 45
const TEXT_NO_FRIENDSHIP := 46
const TEXT_INGRAMOSCH_DEAD := 47
const TEXT_STONE_IMITATION := 48
const TEXT_SAVE_WON := "Wollt ihr den Endstand sichern?"
const WON_SAVE := "Endstand – Sternenschweif bestanden"
## Nach dem Outro: weiterspielen oder ins Hauptmenü (Nutzerwunsch 02.12.2026, G19.4)
const TEXT_AFTER_WIN := "Das Abenteuer ist bestanden. Wie geht es weiter?"
const TEXT_CONTINUE := "Weiterspielen"
const TEXT_MAIN_MENU := "Zum Hauptmenü"
## Hier geht es nach dem Sieg weiter: das Wohnhaus in Tjolmar, durch das die Gruppe in die Ruine kam (FN1-2 „Ja“ vor dem
## Endkampf)
const CONTINUE_LOCATION := "TJOLMAR"
const CONTINUE_FIELD := Vector2i(5, 12)
const CONTINUE_FACING := 0
## Merker des Siegs (`game_completed`, FN1-2 setzt ihn vor OUTRO.LTX 10)
const FLAG_COMPLETED := &"game_completed"
## Spielenden, die nach dem Sieg nicht mehr gelten: sie hängen an der Geschichte (Stein, Ingramosch), nicht an der Gruppe
const STORY_REASONS: Array[Reason] = [Reason.STONE_LOST, Reason.INGRAMOSCH]

## Standzeit je Abschnitt des Bildschirms (Original 5 Sekunden; Prüfungen kürzer)
static var screen_seconds := 5.0

## Läuft gerade ein Spielende (bis ein Spiel geladen oder neu begonnen wird)
var showing := false
## Zuletzt gezeigter Grund (Prüfungen)
var last_reason := Reason.NONE


func _ready() -> void:
	EventBus.game_over.connect(func(reason: int) -> void: trigger(reason as Reason))
	EventBus.game_won.connect(won)
	EventBus.hero_died.connect(func(_hero: Hero) -> void: check.call_deferred())
	SceneRouter.mode_changed.connect(_on_mode_changed)
	GameState.groups_changed.connect(func() -> void:
		if showing and not _screen_open:
			showing = false)


var _screen_open := false
var _previous_mode := &""


## Nach einem Kampf prüfen (Tod im Kampf meldet kein `hero_died`)
func _on_mode_changed(mode: StringName, _node: Node) -> void:
	if _previous_mode == &"fight" and mode != &"fight":
		check.call_deferred()
	_previous_mode = mode


## Grund eines Ereignisses, das mit `game_over` endet
static func reason_for_event(event_id: String) -> Reason:
	return EVENT_REASONS.get(event_id, Reason.DEAD)


## Ist das Spiel gerade zu Ende? (Ingramosch tot, kein Held mehr am Leben)
static func evaluate() -> Reason:
	var guest := GameState.guest
	if guest != null and guest.npc_id == INGRAMOSCH_NPC and guest.dead and not won_already():
		return Reason.INGRAMOSCH
	var heroes := GameState.all_heroes().filter(func(hero: Hero) -> bool: return hero.npc_id == 0)
	if not heroes.is_empty() and heroes.all(func(hero: Hero) -> bool: return hero.dead):
		return Reason.DEAD
	return Reason.NONE


func check() -> void:
	if showing or not GameState.world.game_started:
		return
	var reason := evaluate()
	if reason != Reason.NONE:
		trigger(reason)


## Texte des Bildschirms für `reason` (DEATH: keine)
static func texts_for(reason: Reason) -> PackedStringArray:
	match reason:
		Reason.STONE_LOST:
			var imitation := GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.has_item(IMITATION_ITEM))
			return PackedStringArray([_sequence(TEXT_STONE_GONE if imitation else TEXT_STONE_IMITATION),
				_sequence(TEXT_NO_FRIENDSHIP)])
		Reason.INGRAMOSCH:
			return PackedStringArray([_sequence(TEXT_INGRAMOSCH_DEAD), _sequence(TEXT_NO_FRIENDSHIP)])
	return PackedStringArray()


static func _sequence(index: int) -> String:
	return NltTexts.plain(NltTexts.text("SEQUENCE", index))


## Nach dem Outro (G13.3): Das Original öffnet das Disk-Menü, damit der Endstand gesichert werden kann
## (Vermutung: für Teil 3), löscht LASTGAME und endet. Hier (G19.4, Nutzerwunsch 02.12.2026): Frage, Sichern unter
## `WON_SAVE`, dann die Wahl Weiterspielen (die Gruppe steht wieder im Wohnhaus in Tjolmar) oder Hauptmenü.
func won() -> void:
	if showing:
		return
	showing = true
	if await Ui.confirm(I18n.t(TEXT_SAVE_WON)):
		SaveSerializer.save(WON_SAVE)
	var choice := await Ui.choose(I18n.t(TEXT_AFTER_WIN), [I18n.t(TEXT_CONTINUE), I18n.t(TEXT_MAIN_MENU)])
	if choice == 0:
		showing = false
		EventLocation.travel(CONTINUE_LOCATION, CONTINUE_FIELD, CONTINUE_FACING)
		return
	var menu := get_tree().root.find_child("GameMenu", true, false) as GameMenu
	if menu != null:
		if menu.visible:
			menu.close()
		menu.open_title()


## Ist das Spiel schon gewonnen? Dann gelten nur noch Spielenden der Gruppe selbst (alle tot, gefangen)
static func won_already() -> bool:
	return GameState.world.flag(FLAG_COMPLETED) != 0


## Spielende zeigen (einmal), danach das Hauptmenü
func trigger(reason: Reason) -> void:
	if showing or reason == Reason.NONE:
		return
	if reason in STORY_REASONS and won_already():
		return
	showing = true
	last_reason = reason
	_screen_open = true
	var screen: EndingScreen = load(SCREEN).instantiate()
	screen.setup(reason == Reason.DEAD, texts_for(reason))
	screen.seconds = screen_seconds
	await Ui.run_scene(screen)
	_screen_open = false
	var menu := get_tree().root.find_child("GameMenu", true, false) as GameMenu
	if menu != null:
		if menu.visible:
			menu.close()
		menu.open_title()
