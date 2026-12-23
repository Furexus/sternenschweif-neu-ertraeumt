class_name DiarySystem
extends Node
## Tagebuch (Teil des Autoloads `World`, G6.7): schreibt die Einträge, die nicht aus Ereignissen kommen, wie das
## Original (`docs/regeln/TAGEBUCH.md` 3), sobald der `EventBus` sie meldet. Ereignisse schreiben mit ihrem Knoten
## „Tagebuch“, Tempel, Herberge und Reise-Sonderziele direkt über `WorldState.add_diary`.
##
## Den Sieg über eine neue Monsterart (FIGHT 84) schreibt der Kampf selbst
## (`FightScreen.split_ap`, G11.8); `fight_text` liefert denselben Text für andere Aufrufer.

## FIGHT.LTX 84
const TEXT_FIGHT := 84


func _ready() -> void:
	EventBus.item_received.connect(_on_item_received)
	EventBus.level_reached.connect(func(hero: Hero) -> void: GameState.world.add_diary(Diary.level_text(hero)))
	EventBus.hero_died.connect(func(hero: Hero) -> void: GameState.world.add_diary(Diary.died_text(hero)))
	EventBus.dialog_noted.connect(func(partner: String, topic: String, answer: String) -> void:
		GameState.world.add_diary(Diary.dialog_text(partner, topic, answer)))
	EventBus.town_entered.connect(func(map: String) -> void:
		if Diary.TOWN_TEXTS.has(map):
			GameState.world.add_diary(Diary.arrived_text(map)))


## Beim Aufnehmen: Steht der Gegenstand in I_ENTRY.DAT und hat das Spiel begonnen, schreibt er
## „%s hat %s erhalten.“ – nur beim ersten Mal (danach ist der Merker weg). Vor Spielbeginn bleibt der Merker
## stehen, wie im Original.
static func note_item(world: WorldState, hero: Hero, item_index: int) -> void:
	if not item_index in Diary.diary_items():
		world.received_items[item_index] = true
		return
	if world.received_items.has(item_index) or not world.game_started:
		return
	world.received_items[item_index] = true
	var item := Database.item(item_index)
	if hero != null and item != null:
		world.add_diary(Diary.item_text(hero, item))


## Text zum Sieg über neue Monsterarten (gleiche Arten zusammengefasst; für G11.8)
static func fight_text(names: String) -> String:
	return NltTexts.format(NltTexts.text("FIGHT", TEXT_FIGHT), [names])


func _on_item_received(hero: Hero, item_index: int) -> void:
	note_item(GameState.world, hero, item_index)
	# A97 (T-10): Edelsteine und Schmuck schätzen (Eintrag im Tagebuch, wenn es gelingt)
	GameState.rules.trade.appraise(GameState.world, GameState.active_heroes(), item_index)
