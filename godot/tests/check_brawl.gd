extends Node
## Prüfung der Tavernenraufereien (A126, `TavernBrawl`, `Brawl`): Runden am Nebentisch, Anpassung an die Helden, Texte, Preis, Schalter;
## im Kampf: Waffen am Tisch und danach wieder am Platz, gesperrte Zauber, keine Toten, Aufgeben, „Sich ergeben“ mit und ohne Geld;
## ein ganzer Durchlauf aus der Taverne über die Hauptszene. Bilder nach screens/brawl_*.png (echtes Rendering)
##   Godot_console --path godot res://tests/CheckBrawl.tscn

const SCREENS := "res://../screens/"
const NEEDS_RENDERING := true

var errors := 0
var _answers := Answers.new()


## Schreibt Meldungen mit, beantwortet Fragen
class Answers extends Dialogs:
	var answer := true
	var said: PackedStringArray = []

	func message(text: String, _timeout := 0.0) -> void:
		said.append(text)

	func confirm(text: String) -> bool:
		said.append(text)
		return answer

	func choose(_title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		return 0


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(5)
	seed(7)
	Ui.dialogs = _answers
	GameState.new_game()
	GameState.fill_demo_group()
	_check_crews()
	_check_chances()
	await _check_thrown_out()
	await _check_fight()
	await _check_poor_surrender()
	await _check_whole_way()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _expect(ok: bool, text: String) -> void:
	print("  %s %s" % ["ok    " if ok else "FEHLER", text])
	errors += int(not ok)


func _picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "brawl_%s.png" % title))


func _check_crews() -> void:
	print("Wer aufsteht")
	var party := GameState.active()
	var counts := {}
	var kinds := {}
	for i in 200:
		var group := TavernBrawl.gather(party)
		counts[group.count] = true
		for enemy: Enemy in group.foes:
			kinds[enemy.display_name] = true
			if enemy.figure == null or enemy.portrait == null or enemy.missiles > 0 or enemy.throwing_weapons > 0:
				_expect(false, "Gast ohne Figur oder Bild: %s" % enemy.display_name)
	_expect(counts.size() >= 3, "wechselnde Zahl: %s" % [counts.keys()])
	_expect(kinds.size() == 15, "alle fünfzehn Gäste kommen vor (%d)" % kinds.size())
	for i in 60:
		if TavernBrawl.DWARF in TavernBrawl.gather(party, true).crew.who:
			_expect(false, "Zwerge in der Taverne ohne Zwerge")
	var weak := TavernBrawl.foe(TavernBrawl.CARTER, 1)
	var strong := TavernBrawl.foe(TavernBrawl.CARTER, 9)
	_expect(strong.attack > weak.attack and strong.life.modifier > weak.life.modifier, "stärker mit der Stufe der Helden")
	var hero := party.members[0]
	for crew: Dictionary in TavernBrawl.CREWS:
		for cause: TavernBrawl.Cause in [TavernBrawl.Cause.NONE, TavernBrawl.Cause.CHEATING]:
			var text := TavernBrawl.opening(crew, 5, cause, hero)
			if "{" in text or not hero.character_name in text or not "ünf" in text:
				_expect(false, "Text unvollständig: %s" % text)
	print("       " + TavernBrawl.opening(TavernBrawl.CREWS[7], 5, TavernBrawl.Cause.NONE, hero))
	print("       " + TavernBrawl.opening(TavernBrawl.CREWS[2], 4, TavernBrawl.Cause.MUSIC, hero))
	var lowest := 99999
	var highest := 0
	for i in 300:
		lowest = mini(lowest, TavernBrawl.surrender_price(20, 1))
		highest = maxi(highest, TavernBrawl.surrender_price(5, 1))
	_expect(lowest >= 100 and lowest <= 300 and highest > 4000 and highest <= 6000, "Preis 1W20 bis 3W20 D: %d–%d H" % [lowest, highest])


func _check_chances() -> void:
	print("Wahrscheinlichkeit und Schalter")
	TavernBrawl.random_in_tests = true
	var hits := func(cause: TavernBrawl.Cause) -> int:
		return range(4000).filter(func(_i: int) -> bool: return TavernBrawl.follows(cause)).size()
	var flop: int = hits.call(TavernBrawl.Cause.MUSIC)
	var cheat: int = hits.call(TavernBrawl.Cause.CHEATING)
	var random := range(4000).filter(func(_i: int) -> bool: return TavernBrawl.breaks_out(3)).size()
	_expect(random > 0 and random < flop and flop < cheat, "zufällig < verpatzt < Falschspiel: %d, %d, %d von 4000" % [random, flop, cheat])
	_expect(not range(2000).any(func(_i: int) -> bool: return TavernBrawl.breaks_out(1)), "bei leerer Taverne nie")
	Settings.rules.no_tavern_brawls = true
	_expect(not range(2000).any(func(_i: int) -> bool: return TavernBrawl.breaks_out(3) or TavernBrawl.follows(TavernBrawl.Cause.CHEATING)),
			"DSA2-Schalter: nie")
	Settings.rules.no_tavern_brawls = false
	TavernBrawl.random_in_tests = false


## Streit gesucht und nur hinausgeworfen: heute kein Einlass mehr, morgen wieder (F104)
func _check_thrown_out() -> void:
	print("Hinausgeworfen")
	var tavern := Database.building("tavern", 1) as TavernData
	for other in GameState.active_heroes():
		other.unconscious = true   # niemand kann sich prügeln: Streit suchen endet immer vor der Tür
	var service := TavernService.new(tavern)
	service.visit.over = false
	_expect(not TavernBrawl.banned_today(tavern), "vorher darf die Gruppe hinein")
	await service._provoke()
	_expect(service.visit.over and TavernBrawl.banned_today(tavern), "Besuch vorbei, heute kein Einlass")
	_answers.said.clear()
	World.clock.advance(maxi(0, 18 - World.clock.hour()) * 3600)
	var again := TavernService.new(tavern)
	_expect(not await again.may_enter() and I18n.t(TavernBrawl.TEXT_THROWN_OUT_TODAY) in _answers.said, "der Wirt schickt sie fort: %s" % [_answers.said])
	World.clock.advance(Clock.DAY_SECONDS)
	_expect(not TavernBrawl.banned_today(tavern), "am nächsten Tag wieder willkommen")
	for other in GameState.active_heroes():
		other.unconscious = false


func _open(price: int, count := 5) -> FightScreen:
	GameState.new_game()
	GameState.fill_demo_group()
	var brawl := Brawl.new()
	brawl.price = price
	for i in count:
		brawl.foes.append(TavernBrawl.foe([TavernBrawl.CARTER, TavernBrawl.DWARF, TavernBrawl.ELF_WOMAN, TavernBrawl.THORWALER,
			TavernBrawl.JUGGLER][i % 5], 3))
	brawl.take_weapons(GameState.active_heroes())
	Brawl.running = brawl
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": TownFight.scene(TavernBrawl.BOARD, [{"monster": TavernBrawl.PLACEHOLDER, "count": count}]),
		"brawl": brawl, "fight_param": 2})
	screen.enemies_act = false
	screen.notices_wait = false
	screen.notice_ms = 30
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	Brawl.running = null
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


func _check_fight() -> void:
	print("Im Kampf")
	GameState.new_game()
	GameState.fill_demo_group()
	var before := _belongings()
	var screen := await _open(500)
	var brawl := screen.brawl
	var slot := screen.active_slot
	_expect(screen._hero_slots().all(func(one: FightHeroSlot) -> bool: return one.weapon() == null and one.ranged_weapon() == null),
			"alle Helden sind waffenlos")
	_expect(not GameState.active_heroes().any(func(hero: Hero) -> bool:
		return (Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS).any(func(place: String) -> bool: return Brawl.is_weapon(hero.item_at(place)))),
		"auch im Rucksack keine Waffe")
	var enemies: Array = screen.battlefield.get_node("%Enemies").get_children()
	_expect(enemies.size() == 5 and (enemies[1] as FightEnemy).display_name() == "Zwerg", "fünf Gäste mit eigenem Namen")
	_expect((screen.get_node("%Surrender") as Control).visible, "Menüpunkt „Sich ergeben“")
	await get_tree().create_timer(0.3).timeout
	await _picture("fight")

	var allowed: PackedStringArray = []
	var forbidden: PackedStringArray = []
	var magic := screen.magic as CombatMagicDSA2
	Brawl.running = null
	var usual: Array = magic.spells.values().filter(func(spell: Spell) -> bool: return magic.usable_in_fight(spell))
	Brawl.running = brawl
	usual.sort_custom(func(a: Spell, b: Spell) -> bool: return a.number < b.number)
	for spell: Spell in usual:
		(allowed if magic.usable_in_fight(spell) else forbidden).append("%d %s" % [spell.number, spell.spell_name])
	print("       erlaubt: " + ", ".join(allowed))
	print("       verboten: " + ", ".join(forbidden))
	_expect(magic.usable_in_fight(magic.spells[31]) and not magic.usable_in_fight(magic.spells[53]), "Transversalis ja, Kampfzauber nein")

	await slot.take_damage(500)
	_expect(not slot.hero.dead and slot.hero.life == 1 and slot.hero.unconscious, "ein Held fällt höchstens auf 1 LE")
	var first := enemies[0] as FightEnemy
	_expect(not brawl.foes_give_up(enemies), "noch gibt niemand auf")
	await first.take_damage(500)
	_expect(not first.is_alive(), "der Gegner geht zu Boden")
	await get_tree().create_timer(0.6).timeout
	await _picture("down")
	for i in [1, 2]:
		var enemy := enemies[i] as FightEnemy
		enemy.life = maxi(1, int(enemy.max_life * 0.3))
	_expect(brawl.foes_give_up(enemies) and screen._check_end(), "drei von fünf haben genug: Aufgabe")
	for i in 400:
		if screen.brawl == null or screen.mode == FightScreen.Mode.FINISHED:
			break
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_expect(GameState.world.defeated_monsters.is_empty(), "keine Gegnerart als besiegt gemerkt")
	brawl.return_weapons()
	_expect(_belongings() == before, "nach dem Kampf liegt alles wieder an seinem Platz")
	await _close(screen)


## [Held, Platz, Gegenstand, Anzahl] der ganzen Gruppe
func _belongings() -> Array:
	var result := []
	for hero in GameState.active_heroes():
		for place: String in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(place)
			if item != null:
				result.append([hero.character_name, place, item.item_index, hero.count_at(place)])
	return result


func _check_poor_surrender() -> void:
	print("Sich ergeben")
	var screen := await _open(500)
	GameState.active().money_heller = 499
	await screen._surrender()
	_expect(screen.mode == FightScreen.Mode.MENU and not screen.brawl.surrendered and GameState.active().money_heller == 499,
			"zu wenig Geld: weiterkämpfen")
	GameState.active().money_heller = 800
	_answers.answer = false
	await screen._surrender()
	_expect(screen.mode == FightScreen.Mode.MENU and GameState.active().money_heller == 800, "doch nicht")
	_answers.answer = true
	await screen._surrender()
	_expect(screen.brawl.surrendered and GameState.active().money_heller == 300, "bezahlt und gezogen")
	await get_tree().create_timer(0.5).timeout
	await _close(screen)


func _check_whole_way() -> void:
	print("Ganzer Durchlauf")
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.7).timeout
	GameState.active().money_heller = 10000
	var tavern := Database.building("tavern", 1) as TavernData
	for end: int in [FightScreen.Result.VICTORY, FightScreen.Result.DEFEAT, FightScreen.Result.FLED]:
		var before := _belongings()
		var money := GameState.active().money_heller
		var points := GameState.active_heroes()[0].adventure_points
		_answers.said.clear()
		var done := [false]
		var run := func() -> void:
			await TavernBrawl.run(tavern, TavernBrawl.Cause.PROVOKED, GameState.active_heroes()[0])
			done[0] = true
		run.call()
		for i in 300:
			if SceneRouter.current is FightScreen and (SceneRouter.current as FightScreen).mode == FightScreen.Mode.MENU:
				break
			await get_tree().process_frame
		var screen := SceneRouter.current as FightScreen
		_expect(screen != null and not SceneRouter.fight_saveable, "Kampf läuft, kein Speichern")
		if screen == null:
			break
		screen.notices_wait = false
		if end == FightScreen.Result.DEFEAT:
			for slot in screen._hero_slots():
				await slot.take_damage(500)
		screen._finish(end as FightScreen.Result)
		for i in 1500:
			if done[0]:
				break
			await get_tree().process_frame
		_expect(done[0] and SceneRouter.current_mode == &"exploration" and Brawl.running == null, "zurück in der Erkundung")
		_expect(_belongings() == before, "Waffen wieder am Platz")
		var after := GameState.active().money_heller
		match end:
			FightScreen.Result.VICTORY:
				_expect(after > money and GameState.active_heroes()[0].adventure_points > points, "Geld und AP nach dem Sieg")
			FightScreen.Result.DEFEAT:
				_expect(after < money and not GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.dead or hero.unconscious),
						"verloren: Geld weg, alle leben und stehen wieder")
			_:
				_expect(after == money, "geflohen: kein Verlust")
		_expect(TavernBrawl.banned_today(tavern), "heute nicht mehr hinein")
		print("       " + "\n       ".join(_answers.said))
	main.queue_free()
	await get_tree().process_frame
