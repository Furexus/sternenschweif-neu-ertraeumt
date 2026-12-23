extends Node
## Prüfung der Tempel (`GameState.rules.temple`, `TempleService`, G7.3) gegen
## `docs/regeln/GEBAEUDE.md` 2: Gott je Tempel wie im Original, Opfer aufs Spendenkonto, Wunder mit
## vorgegebenen Würfen (nicht erhört, Heilung, Wiederbelebung, Gruppenwirkungen mit Sperre, Praios
## ohne Zauberkundige, Phex erst ab 500 Silber, Fluch, Krankheit, Ingerimms Waffen mit Regelvariante
## A20, Zeitgeber), Heldenpool (entlassen, aufnehmen, löschen) und der Spielbeginn im Tagebuch.
## Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckTemple.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _temple: TempleDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_temple = GameState.rules.temple
	_dice = GameState.rules.dice
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	_check_data()
	_check_donation()
	_check_miracles()
	_check_weapons()
	_check_hesinde()
	_check_pool()
	await _check_start_heroes()
	_dice.forced.clear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_data() -> void:
	print("Tempeldaten")
	var gods := [[1, TempleDSA2.God.PERAINE], [2, TempleDSA2.God.PRAIOS], [5, TempleDSA2.God.INGERIMM],
		[17, TempleDSA2.God.RONDRA], [22, TempleDSA2.God.IFIRN], [0, TempleDSA2.God.PRAIOS]]
	for entry: Array in gods:
		var data := Database.building("temple", entry[0]) as TempleData
		_expect(data != null and data.god == entry[1], "Tempel %d: Gott %d (%s)" % [entry[0], entry[1],
			str(data.god) if data != null else "-"])


func _check_donation() -> void:
	print("Opfer")
	var party := GameState.active()
	var world := GameState.world
	_expect(_temple.max_donation(party) == 1310, "höchstens die Kasse in Silber (1310)")
	_temple.donate(party, TempleDSA2.God.PERAINE, 50)
	_expect(world.god_favour[TempleDSA2.God.PERAINE] == 50 and party.money_heller == 13100 - 500,
		"50 Silber an Peraine: Konto 50, Kasse −500 Heller")
	party.money_heller = 120000
	_expect(_temple.max_donation(party) == TempleDSA2.MAX_DONATION, "nie mehr als 9999 auf einmal")
	party.money_heller = 12600
	# A97 (T-36): Götter/Kulte vor dem Opfer, einmal am Tag je Gott; +5 % Wunderchance
	_dice.forced.assign([1, 1, 1])
	_expect(_temple.offering_insight(party, TempleDSA2.God.TRAVIA) != null, "Götter/Kulte gelungen")
	_expect(_temple.offering_insight(party, TempleDSA2.God.TRAVIA) == null, "keine zweite Probe am selben Tag")
	_dice.forced.clear()
	var favour := world.god_favour[TempleDSA2.God.TRAVIA]
	world.god_favour[TempleDSA2.God.TRAVIA] = 0
	var limit: int = TempleDSA2.BASE[TempleDSA2.God.TRAVIA]
	_expect(_pray(party, TempleDSA2.God.TRAVIA, [limit + 6]) == _text(0), "Wunder: Basis + 6 reicht nicht")
	_expect(_pray(party, TempleDSA2.God.TRAVIA, [limit + 5, 1]) != _text(0), "Wunder: Basis + 5 reicht")
	World.timers.start_timer(TempleDSA2.INSIGHT_TIMER, 0)
	world.set_flag(TempleDSA2.INSIGHT_FLAG, 0)
	world.god_favour[TempleDSA2.God.TRAVIA] = favour


func _check_miracles() -> void:
	print("Wunder")
	var party := GameState.active()
	var world := GameState.world
	var hero := party.members[0]
	# Nicht erhört: die Bitte kostet trotzdem 10 Silber
	_expect(_pray(party, TempleDSA2.God.PERAINE, [100]) == _text(0)
		and world.god_favour[TempleDSA2.God.PERAINE] == 40, "W100 zu hoch: nicht erhört, 10 Silber weg")
	# Peraine ≤ 10: 1W6 für den Verwundetsten
	world.god_favour[TempleDSA2.God.PERAINE] = 0
	for other in party.members:
		other.life = other.max_life - other.life_loss
	hero.life = hero.max_life - hero.life_loss - 5
	var answer := _pray(party, TempleDSA2.God.PERAINE, [19, 5, 4])
	_expect(answer == _text(27) % [hero.character_name, 4, "Punkte"] and hero.missing_life() == 1,
		"Peraine: 4 LE für %s (%s)" % [hero.character_name, answer])
	_expect(_pray(party, TempleDSA2.God.PERAINE, [20]) == _text(0), "Basis 19: W100 = 20 reicht nicht")
	# Wurf gleich der Basis: ein Toter lebt wieder (Tsa, Basis 18)
	var dead := party.members[1]
	dead.life = 0
	dead.dead = true
	answer = _pray(party, TempleDSA2.God.TSA, [1, 18])
	_expect(not dead.dead and dead.life == TempleDSA2.REVIVED_LIFE and answer == _text(35) % dead.character_name,
		"W(Basis) = Basis: %s lebt wieder mit 7 LE" % dead.character_name)
	# Praios hilft nicht, solange ein Zauberkundiger dabei ist
	_expect(_pray(party, TempleDSA2.God.PRAIOS, [1, 1]) == _text(0), "Praios: Zauberkundige in der Gruppe")
	var warriors := GameState.groups[1]
	GameState.add_hero(hero, 1)
	var courage: int = hero.attribute_mods.get("MU", 0)
	answer = _pray(warriors, TempleDSA2.God.PRAIOS, [1, 1])
	_expect(answer == _text(1) and hero.attribute_mods.get("MU", 0) == courage + 1
		and World.timers.is_running(TempleDSA2.LOCK_PRAIOS_COURAGE), "Praios ≤ 5: MU +1 für einen Tag, Sperre")
	_expect(_pray(warriors, TempleDSA2.God.PRAIOS, [1, 1]) == _text(0) and hero.attribute_mods.get("MU", 0) == courage + 1,
		"Sperre läuft: nicht erhört")
	World.clock.advance(Clock.DAY_SECONDS + 60)
	_expect(hero.attribute_mods.get("MU", 0) == courage and not World.timers.is_running(TempleDSA2.LOCK_PRAIOS_COURAGE),
		"nach einem Tag: MU zurück, Sperre abgelaufen")
	GameState.add_hero(hero, 0)
	# Rondra: Schwerter-Talent und -Attacke, dann keine Magie
	var skill := Database.talent_by_index(TempleDSA2.TALENT_SWORDS).talent_name
	var attack: int = hero.attack_values.get("Schwerter", 0)
	answer = _pray(party, TempleDSA2.God.RONDRA, [1, 3])
	_expect(answer == _text(4) and hero.skill_mods.get(skill, 0) == 1 and hero.attack_values.get("Schwerter", 0) == attack + 1,
		"Rondra ≤ 5: Schwerter +1, AT Schwerter +1 (%s)" % skill)
	_expect(_pray(party, TempleDSA2.God.RONDRA, [1, 6]) == _text(5) and World.timers.is_running(TimerSystem.NO_MAGIC),
		"Rondra 6–7: sechs Stunden keine Magie")
	# Hesinde 4–6: Fluch
	hero.cursed = true
	_expect(_pray(party, TempleDSA2.God.HESINDE, [1, 4]) == _text(17) % hero.character_name and not hero.cursed,
		"Hesinde: Fluch aufgehoben")
	# Peraine 17–18: Krankheit
	GameState.rules.conditions.make_ill(hero, Hero.Disease.WOUND_FEVER)
	_expect(_pray(party, TempleDSA2.God.PERAINE, [1, 17]) == _text(28) % hero.character_name
		and hero.active_disease() == 0, "Peraine: Krankheit geheilt")
	# Phex erst über 500 Silber Spenden
	var fingers: int = hero.attribute_mods.get("FF", 0)
	world.god_favour[TempleDSA2.God.PHEX] = 400
	_expect(_pray(party, TempleDSA2.God.PHEX, [1, 9]) == _text(0), "Phex: 400 Silber reichen nicht")
	world.god_favour[TempleDSA2.God.PHEX] = 1000
	_expect(_pray(party, TempleDSA2.God.PHEX, [1, 9]) == _text(26) and hero.attribute_mods.get("FF", 0) == fingers + 1
		and world.god_favour[TempleDSA2.God.PHEX] == 990, "Phex über 500: FF +1")
	# Travia: Hunger und Durst aller auf 0; Efferd und Firun: Zeitgeber
	hero.hunger = 50
	_expect(_pray(party, TempleDSA2.God.TRAVIA, [1, 1]) == _text(10) and hero.hunger == 0, "Travia: satt")
	_expect(_pray(party, TempleDSA2.God.EFFERD, [1, 1]) == _text(7) and World.timers.is_running(TempleDSA2.WATER_FINDING),
		"Efferd: Wasser finden")
	_expect(_pray(party, TempleDSA2.God.IFIRN, [1, 4]) == _text(19)
		and World.timers.remaining(TempleDSA2.HUNTING_LUCK) == Clock.ticks(TempleDSA2.SEVEN_DAYS), "Ifirn wie Firun: Jagdglück 7 Tage")
	_expect(_pray(party, 13, [1, 1]) == _text(0), "Gott 13 hat kein Wunder")


func _check_weapons() -> void:
	print("Ingerimm")
	var party := GameState.active()
	var hero := party.members[0]
	var slot := ""
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) is Weapon:
			slot = slot_name
			break
	_expect(not slot.is_empty(), "%s hat eine Waffe" % hero.character_name)
	if slot.is_empty():
		return
	var weapon_name := hero.item_at(slot).item_name
	var before := hero.item_at(slot) as Weapon
	# A20 (Original): „repariert“ macht die Waffe magisch; die Weihe (E-11) würfelt TP 2, AT 1, PA 2
	Settings.rules.ingerimm_weapon_swap = true
	var answer := _pray(party, TempleDSA2.God.INGERIMM, [1, 6, 2, 1, 2])
	var blessed := hero.item_at(slot) as Weapon
	_expect(answer == _text(30) % [weapon_name, hero.character_name] and blessed.magic
		and not blessed.resource_path.begins_with("res://"), "A20 an: Text „repariert“, Waffe magisch, eigenes Exemplar")
	_expect(blessed.damage_bonus == before.damage_bonus + 2 and blessed.attack_mod == before.attack_mod + 1
		and blessed.parry_mod == before.parry_mod + 2 and blessed.break_counter == TempleDSA2.UNBREAKABLE,
		"Weihe: TP +2, AT +1, PA +2, unzerbrechlich")
	# Korrektur: „zur magischen Waffe“ … macht magisch, „repariert“ repariert
	Settings.rules.ingerimm_weapon_swap = false
	(hero.item_at(slot) as Weapon).broken = true
	World.timers.start_timer(TempleDSA2.LOCK_INGERIMM_WEAPON, 0)
	answer = _pray(party, TempleDSA2.God.INGERIMM, [1, 6])
	_expect(answer == _text(30) % [weapon_name, hero.character_name] and not (hero.item_at(slot) as Weapon).broken,
		"A20 aus: „repariert“ repariert")
	Settings.rules.ingerimm_weapon_swap = true
	(hero.item_at(slot) as Weapon).break_counter = 3
	_pray(party, TempleDSA2.God.INGERIMM, [1, 1])
	_expect((hero.item_at(slot) as Weapon).break_counter == 1, "Ingerimm ≤ 5: Bruchzähler −2")


## Hesindes Wunder 8 und 9 (A88, Forum E-12)
func _check_hesinde() -> void:
	print("Hesinde")
	var party := GameState.active()
	var saved := Settings.rules.hesinde_miracles_original
	var hero := party.members[0]
	var casters := party.members.filter(func(member: Hero) -> bool: return member.is_spellcaster())
	_expect(not casters.is_empty(), "die Gruppe hat Zauberkundige")
	if casters.is_empty():
		return
	var caster: Hero = casters[0]
	Settings.rules.hesinde_miracles_original = true
	var ap := hero.adventure_points
	_expect(_pray(party, TempleDSA2.God.HESINDE, [1, 8]) == _text(0) and hero.adventure_points == ap,
		"A88 DSA2: Wunder 8 bewirkt nichts")
	Settings.rules.hesinde_miracles_original = false
	_expect(_pray(party, TempleDSA2.God.HESINDE, [1, 8, 15]) != _text(0) and hero.adventure_points == ap + 15
		and World.timers.is_running(TempleDSA2.LOCK_HESINDE_INSIGHT), "A88 modern: Wunder 8 gibt W20 AP, mit Sperre")
	ap = hero.adventure_points
	_pray(party, TempleDSA2.God.HESINDE, [1, 8, 15])
	_expect(hero.adventure_points == ap, "Wunder 8 gesperrt")
	var astral := caster.max_astral
	var answer := _pray(party, TempleDSA2.God.HESINDE, [1, 9, 4, 4, 4, 4, 4, 4])
	_expect(answer != _text(0) and caster.max_astral == astral + 4
		and GameState.world.granted_miracles.get(TempleDSA2.HESINDE_ASTRAL, false), "Wunder 9: AE-Maximum +W6")
	_expect(_pray(party, TempleDSA2.God.HESINDE, [1, 9, 4, 4, 4, 4, 4, 4]) == _text(0) and caster.max_astral == astral + 4,
		"Wunder 9 nur einmal im Spiel")
	Settings.rules.hesinde_miracles_original = saved


func _check_pool() -> void:
	print("Heldenpool und Spielbeginn")
	var party := GameState.active()
	var world := GameState.world
	var service := TempleService.new(Database.building("temple", 1) as TempleData)
	world.diary.clear()
	service.check_game_start()
	var names := ", ".join(PackedStringArray(party.members.slice(0, -1).map(
		func(member: Hero) -> String: return member.character_name))) \
		+ " und " + party.members[-1].character_name
	_expect(world.game_started and world.diary.size() == 1
		and world.diary[0].text == NltTexts.text("TEMPLE", TempleService.TEXT_GAME_START_GROUP) % names,
		"erster Tempelbesuch: Rückblick mit „%s“" % names)
	service.check_game_start()
	_expect(world.diary.size() == 1, "nur einmal")
	var hero := party.members[2]
	var count := party.members.size()
	GameState.dismiss_hero(hero, 1)
	_expect(party.members.size() == count - 1 and hero.temple == 1 and GameState.pool_heroes(1).size() == 1 and GameState.pool_heroes(1)[0] == hero
		and GameState.pool_heroes(2).is_empty() and hero.money_heller > 0, "entlassen: wartet im Tempel 1, mit Geld")
	_expect(GameState.admit_hero(hero, 0) and hero.temple == 0 and GameState.hero_pool.is_empty()
		and party.members.has(hero) and hero.money_heller == 0, "aufnehmen: zurück in der Gruppe")
	GameState.dismiss_hero(hero, 5)
	GameState.delete_hero(hero)
	_expect(GameState.hero_pool.is_empty() and not party.members.has(hero), "gelöscht")


## F101: Mit einer eigenen Gruppe warten die sechs vorgefertigten Helden im Peraine-Tempel, einmal je Spiel
func _check_start_heroes() -> void:
	print("Vorgefertigte Helden im Tempel")
	var service := TempleService.new(Database.building("temple", GameState.START_HEROES_TEMPLE) as TempleData)
	GameState.fill_temple_pool()
	_expect(GameState.hero_pool.is_empty(), "vorgefertigte Gruppe: niemand wartet doppelt")
	GameState.new_game()
	var own := GameState.load_hero(HEROES + "TJALF.tres")
	own.character_name = "Eigener"
	own.money_heller = 0
	GameState.add_hero(own, 0)
	# Spielstand von vor F101: das Feld fehlt, der Tempel holt es nach
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode_object(GameState.world)))
	data.erase("start_heroes_placed")
	GameState.world.clear()
	SaveCodec.decode_into(GameState.world, data)
	await service.entered()
	var waiting := GameState.pool_heroes(GameState.START_HEROES_TEMPLE)
	var wanted := GameContent.active().start_hero_files().size()
	_expect(waiting.size() == wanted and wanted == 6 and GameState.pool_heroes(2).is_empty(), "eigene Gruppe: %d Helden warten" % waiting.size())
	await service.entered()
	_expect(GameState.hero_pool.size() == wanted, "zweiter Besuch: nicht noch einmal")
	while not GameState.pool_heroes(GameState.START_HEROES_TEMPLE).is_empty() and not GameState.active().is_full():
		_expect(GameState.admit_hero(GameState.pool_heroes(GameState.START_HEROES_TEMPLE)[0], 0), "aufgenommen")
	_expect(GameState.active().members.size() == 6 and GameState.hero_pool.size() == 1 and GameState.active().money_heller > 0
		and GameState.active().money_heller <= 13100, "Gruppe voll, einer wartet noch, Kasse %d Heller" % GameState.active().money_heller)
	_expect(GameState.active().members.all(func(hero: Hero) -> bool: return hero.portrait != null and hero.temple == 0), "mit Portrait")
	GameState.delete_hero(GameState.hero_pool[0])
	await service.entered()
	_expect(GameState.hero_pool.is_empty(), "gelöscht bleibt gelöscht")
	# ein geladener Durin ist schon dabei
	GameState.new_game()
	GameState.add_hero(GameState.load_hero(HEROES + "DURIN.tres"), 0)
	GameState.fill_temple_pool()
	_expect(GameState.hero_pool.size() == wanted - 1, "Durin schon in der Gruppe: die übrigen warten")


func _pray(party: Party, god: int, rolls: Array[int]) -> String:
	_dice.forced.assign(rolls)
	var answer := _temple.pray(party, god)
	_dice.forced.clear()
	return answer


func _text(index: int) -> String:
	return NltTexts.text("MIRACLE", index)


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
