class_name TempleService
extends BuildingService
## Die Dienste im Tempel (Fahrplan G7.3, Tempelmenü, `docs/regeln/GEBAEUDE.md` 2):
## `BuildingScreen` reicht die Icons des Tempels hierher weiter.
##
## - Held aufnehmen: wer in diesem Tempel wartet (`GameState.pool_heroes`), bis die Gruppe
##   voll ist.
## - Held entlassen: Er wartet danach in diesem Tempel.
## - Disk-Menü: das Spielmenü (`GameMenu`) mit Laden und Speichern.
## - Held löschen: jeden wartenden Helden, egal in welchem Tempel.
## - Opfer bringen und Wunder erbitten: `GameState.rules.temple`; nach dem Wunder ein
##   Tagebucheintrag und eine Viertelstunde.
## - Verlassen und Opfern gehen nur mit Helden in der Gruppe (TEMPLE 11).
##
## Beim ersten Tempelbesuch mit Helden beginnt das Spiel: Der Rückblick auf die
## Schicksalsklinge mit den Heldennamen kommt ins Tagebuch; erst danach schreiben Aufnehmen und
## Entlassen dort hinein. Wer im Tempel Hausverbot hat (Gespräch, `WorldState.banned_temples`),
## kommt nicht hinein.
##
## Noch nicht: den Geweihten ansprechen (Gespräche, G6), die
## Götteranimation nach einem Wunder (nur mit der Option „Animationen“), der Gast, der beim
## Entlassen eigene Wege geht (NPC, G10).

const TEMPLE := "TEMPLE"
## A97 (Z-05): Ereignis beim Betreten je Tempel (Index): Ingerimm-Tempel der Halle in Finsterkoppen – Nachricht von Brogar
const TEMPLE_EVENTS := {5: ["stadt_finsterkoppen.devt", "finster.FK-Brogar"]}
## Icons (ICONS.NVF) des Tempelmenüs
const ICON_TALK := 21
const ICON_ADMIT := 0
const ICON_DISMISS := 1
const ICON_DISK := 40
const ICON_CREATE := 64
const ICON_DELETE := 2
const ICON_DONATE := 7
const ICON_PRAY := 6
## TEMPLE.LTX
const TEXT_ADMIT := 2
const TEXT_DELETE := 4
const TEXT_NO_HEROES := 11
const TEXT_DONATE := 13
const TEXT_THANKS := 14
const TEXT_GROUP_FULL := 15
const TEXT_NOBODY_WAITING := 16
const TEXT_DISMISS := 17
const TEXT_DELETE_CONFIRM := 19
const TEXT_BANNED := 23
const TEXT_THE_MALE := 24
const TEXT_THE_FEMALE := 25
const TEXT_ALL_HEROES_GONE := 28
const TEXT_GAME_START_GROUP := 29
const TEXT_JOINED := 30
const TEXT_LEFT := 31
const TEXT_GAME_START_ALONE := 33
## MIRACLE.LTX: Tagebuch nach dem Wunder, „Der“/„Die“ Geweihte
const MIRACLE_DIARY := 36
const MIRACLE_THE_MALE := 37
const MIRACLE_THE_FEMALE := 38
## GLOBLTXT: zu wenig Geld, „, “, „und“, Artikel der, die
const GLOBL_NO_MONEY := 4
const GLOBL_COMMA := 420
const GLOBL_AND := 422
const GLOBL_ARTICLE_MALE := 253
const GLOBL_ARTICLE_FEMALE := 254
## A97 (T-36): Götter/Kulte vor dem Opfer gelungen
const TEXT_INSIGHT := "%s kennt die alten Riten: welche Hand die Münzen reicht, welche Worte man dabei spricht und welche man besser für sich behält. Der Blick des Geweihten wird ein wenig wärmer. So ein Opfer hört %s heute gewiss."
## Zeit für die Bitte um ein Wunder
const PRAYER_SECONDS := 15 * 60

var temple: TempleData:
	get:
		return data as TempleData


## Hausverbot? Dann nur die Abfuhr an der Tür (TEMPLE 23)
func may_enter() -> bool:
	if temple != null and GameState.world.banned_temples.has(temple.index):
		await Ui.message(NltTexts.text(TEMPLE, TEXT_BANNED))
		return false
	return true


func entered() -> void:
	GameState.fill_temple_pool()
	check_game_start()
	# A97 (Z-05): Ereignisse beim Betreten (das Ereignis prüft selbst, ob es etwas zu sagen gibt)
	if temple != null and TEMPLE_EVENTS.has(temple.index):
		var entry: Array = TEMPLE_EVENTS[temple.index]
		var file: Resource = EventCatalog.event_files().get(entry[0])
		if file != null:
			var heroes := GameState.active_heroes()
			await EventRunner.new(file, entry[1], heroes[0] if not heroes.is_empty() else null).run()


## Der Gott des Tempels
func god() -> int:
	return temple.god if temple != null else 1


## Ein Icon des Tempelmenüs; liefert false, wenn der Tempel es (noch) nicht bedient
func on_icon(icon: int) -> bool:
	match icon:
		ICON_ADMIT:
			await admit()
		ICON_DISMISS:
			await dismiss()
		ICON_DISK:
			var menu := Engine.get_main_loop().root.find_child("GameMenu", true, false) as GameMenu
			if menu != null:
				menu.open()
		ICON_CREATE:
			await create()
		ICON_DELETE:
			await delete()
		ICON_DONATE:
			await donate()
		ICON_PRAY:
			await pray()
		_:
			return false
	check_game_start()
	return true


## Verlassen geht nur mit Helden in der Gruppe
func can_leave() -> bool:
	if GameState.active().has_members():
		return true
	Ui.message(NltTexts.text(TEMPLE, TEXT_NO_HEROES))
	return false


func admit() -> void:
	var party := GameState.active()
	if GameState.pool_heroes(temple.index).is_empty():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_NOBODY_WAITING))
		return
	if party.is_full():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_GROUP_FULL))
		return
	while not party.is_full():
		var waiting := GameState.pool_heroes(temple.index)
		if waiting.is_empty():
			await Ui.message(NltTexts.text(TEMPLE, TEXT_NOBODY_WAITING))
			return
		var index := await Ui.choose(NltTexts.text(TEMPLE, TEXT_ADMIT), _names(waiting))
		if index < 0:
			return
		var hero := waiting[index]
		if GameState.admit_hero(hero, GameState.active_group) and GameState.world.game_started:
			GameState.world.add_diary(NltTexts.text(TEMPLE, TEXT_JOINED) % [hero.character_name, _title(hero)])


## Held erschaffen (Icon 64, G13.1): die Charaktererschaffung mit der Gruppe in der Heldenleiste. Die neuen Helden
## kommen in die Gruppe (im Original warten sie im Peraine-Tempel von Kvirasim, TEMPLE 27); wer nicht mehr hineinpasst,
## wartet in diesem Tempel.
func create() -> void:
	var party := GameState.active()
	if party.is_full():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_GROUP_FULL))
		return
	var members: Array[Hero] = []
	for hero in party.members:
		if hero != null:
			members.append(hero)
	var heroes: Array[Hero] = await load("res://ui/new_game/new_game_flow.gd").create_heroes(members, false)
	for hero in heroes:
		GameState.rules.creation.give_starting_gear(hero)
		if not GameState.add_hero(hero, GameState.active_group):
			hero.temple = temple.index if temple != null else 0
			GameState.hero_pool.append(hero)
		elif GameState.world.game_started:
			GameState.world.add_diary(NltTexts.text(TEMPLE, TEXT_JOINED) % [hero.character_name, _title(hero)])


func dismiss() -> void:
	var party := GameState.active()
	if not party.has_members():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_NO_HEROES))
		return
	while party.has_members():
		# Der Begleiter steht mit in der Liste; er geht über seinen Abschied (Text, Tagebuch, Praiodans Rückfrage) und
		# wartet nicht im Tempel
		var heroes: Array[Hero] = party.members.duplicate()
		if GameState.guest != null and GameState.guest in GameState.active_heroes():
			heroes.append(GameState.guest)
		var index := await Ui.choose(NltTexts.text(TEMPLE, TEXT_DISMISS), _names(heroes))
		if index < 0:
			return
		var hero := heroes[index]
		if hero == GameState.guest:
			await EventHeroes.dismiss_companion()
			continue
		if GameState.world.game_started:
			GameState.world.add_diary(NltTexts.text(TEMPLE, TEXT_LEFT) % [hero.character_name, _title(hero)])
		GameState.dismiss_hero(hero, temple.index)


func delete() -> void:
	while true:
		if GameState.hero_pool.is_empty():
			await Ui.message(NltTexts.text(TEMPLE, TEXT_ALL_HEROES_GONE))
			return
		var index := await Ui.choose(NltTexts.text(TEMPLE, TEXT_DELETE), _names(GameState.hero_pool))
		if index < 0:
			return
		var hero := GameState.hero_pool[index]
		if await Ui.confirm(NltTexts.text(TEMPLE, TEXT_DELETE_CONFIRM) % hero.character_name):
			GameState.delete_hero(hero)


func donate() -> void:
	var party := GameState.active()
	if not party.has_members():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_NO_HEROES))
		return
	var rules := GameState.rules
	var most := rules.temple.max_donation(party)
	if most <= 0:
		await Ui.message(NltTexts.text("GLOBLTXT", GLOBL_NO_MONEY))
		return
	var question := NltTexts.text(TEMPLE, TEXT_DONATE) % [GameState.god_name(god()),
		rules.trade.money_text(party.money_heller)]
	var silver := await Ui.number(question, 0, most)
	if silver == Ui.CANCELLED or silver <= 0:
		return
	var expert := rules.temple.offering_insight(party, god())
	if expert != null:
		await Ui.message(I18n.t(TEXT_INSIGHT) % [expert.character_name, GameState.god_name(god())])
	rules.temple.donate(party, god(), silver)
	Audio.play_fx(Fx.MONEY)
	await Ui.message(NltTexts.text(TEMPLE, TEXT_THANKS) % NltTexts.text(TEMPLE,
		TEXT_THE_FEMALE if _priestess() else TEXT_THE_MALE))


## Göttinnen nach der Tabelle des Originals (je Gott 0 Gott, 1 Göttin): Rondra, Travia, Hesinde, Tsa, Peraine, Rahja ...
const GODDESSES: Array[int] = [2, 4, 6, 8, 10, 12, 14]
## Der Bildschirm des Tempels, der die Götteranimation zeigt
var screen: BuildingScreen


func pray() -> void:
	var party := GameState.active()
	if not party.has_members():
		await Ui.message(NltTexts.text(TEMPLE, TEXT_NO_HEROES))
		return
	var answer := GameState.rules.temple.pray(party, god())
	# die Götteranimation: GOD.ACE für einen Gott, GODDESS.ACE für eine Göttin – nur wenn ein Wunder geschah:
	# das Original vergleicht den Spruch mit MIRACLE 0 „nicht erhört“ und zeigt sie nur bei einem
	# anderen Spruch. Die Option „Grafik FX“ kennt der Port nicht.
	if answer != NltTexts.text("MIRACLE", 0):
		await screen.play_ace("GODDESS" if GODDESSES.has(god()) else "GOD")
	await Ui.message(answer)
	GameState.world.add_diary(NltTexts.text("MIRACLE", MIRACLE_DIARY) % [GameState.god_name(god()),
		NltTexts.text("MIRACLE", MIRACLE_THE_FEMALE if _priestess() else MIRACLE_THE_MALE), answer])
	World.clock.advance(PRAYER_SECONDS)


## Spielbeginn beim ersten Tempelbesuch mit Helden: Rückblick mit allen Namen
## („A, B und C“) ins Tagebuch, für einen Helden in der Ich-Form
func check_game_start() -> void:
	var world := GameState.world
	var members := GameState.active().members
	if world.game_started or members.is_empty():
		return
	var names := ""
	for i in members.size():
		if i > 0:
			names += " %s " % NltTexts.text("GLOBLTXT", GLOBL_AND) if i == members.size() - 1 \
				else NltTexts.text("GLOBLTXT", GLOBL_COMMA)
		names += members[i].character_name
	world.add_diary(NltTexts.text(TEMPLE, TEXT_GAME_START_GROUP if members.size() >= 2
		else TEXT_GAME_START_ALONE) % names)
	world.game_started = true


func _priestess() -> bool:
	return temple != null and temple.owner_gender == BuildingData.OwnerGender.FEMALE


## „die Kriegerin“, „der Magier“
func _title(hero: Hero) -> String:
	return "%s %s" % [NltTexts.text("GLOBLTXT", GLOBL_ARTICLE_FEMALE if hero.uses_female_forms()
		else GLOBL_ARTICLE_MALE), hero.class_title()]


func _names(heroes: Array[Hero]) -> Array:
	return heroes.map(func(hero: Hero) -> String: return hero.character_name)
