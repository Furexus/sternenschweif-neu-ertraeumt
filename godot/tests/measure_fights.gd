extends Node
## Messung, keine Prüfung: Computerkämpfe mit der vorgefertigten Gruppe oder der eines Spielstands. Je Kampf Ausgang, Runden, gefallene Helden und wie sich
## der Schaden auf Zauberkundige und die übrigen Helden verteilt – zum Vergleichen, wenn sich an der Kampf-KI etwas ändert
## (`docs/analyse/13_KAMPF_KI.md`).
##
##     Godot --headless --path godot res://tests/MeasureFights.tscn -- --fights=5,20:c,60:3 [--seeds=1,2] [--level=5] [--group=<Spielstand.json>]
##         [--kit [--light]] [--potions=2] [--no-remedies] [--original]

const TIME_SCALE := 20.0
const LIMIT_S := 150.0


var options := {}


func _ready() -> void:
	Settings.persist = false
	Settings.rules.apply_preset(RuleOptions.Preset.RECOMMENDED)
	Settings.auto_fight_speed = Settings.Speed.TURBO
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	Settings.rules.original_ai = options.has("original")
	Engine.time_scale = TIME_SCALE
	var answers := BotUi.new()
	Ui.event_ui_override = answers
	Ui.dialogs = answers
	Ui.skip_presentations = true
	for number: String in str(options.get("fights", "5")).split(","):
		for seed_value: String in str(options.get("seeds", "1")).split(","):
			await _fight(int(number.get_slice(":", 0)), int(seed_value), int(options.get("level", "0")), number.get_slice(":", 1) if ":" in number else "")
	Engine.time_scale = 1.0
	get_tree().quit()


## `count`: so viele Gegner der Liste treten an, „c“ = gewürfelt wie beim Lagergefecht, leer = alle
func _fight(number: int, seed_value: int, level: int, count := "") -> void:
	if options.has("group"):   # Spielstand, z. B. ein Kontrollpunkt des Bots (build/bot/…): Stufe und Ausrüstung wie im Spielverlauf
		SaveSerializer.apply(JSON.parse_string(FileAccess.get_file_as_string(options.group)))
	else:
		GameState.new_game()
		GameState.fill_demo_group()
	GameState.rules.dice.set_seed(seed_value)
	seed(seed_value)
	var heroes := GameState.active_heroes()
	if level > 0:
		for hero in heroes:
			while hero.level < level:
				hero.adventure_points = GameState.rules.advancement.ap_threshold(hero.level + 1)
				GameState.rules.advancement.advance(hero)
				GameState.rules.advancement.complete_automatically(hero)
	if options.has("kit"):
		for hero in heroes:
			_outfit(hero)
	for hero in heroes:
		hero.life = hero.max_life
		hero.astral_energy = hero.max_astral
		for i in int(options.get("potions", "0")):
			hero.add_to_backpack(Database.item(145))
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.fight = load(Database.fight_scene_path(number))
	screen.auto_play = true
	screen.enemy_limit = GameState.rules.camp.camp_battle_enemies(number) if count == "c" else int(count)
	screen.auto_play_calculate = false
	screen.auto_play_magic = true
	screen.auto_play_remedies = not options.has("no-remedies")
	var results := []
	screen.finished.connect(func(result: FightScreen.Result) -> void: results.append(result))
	var lives := heroes.map(func(hero: Hero) -> int: return hero.life)
	var hurt := [0, 0]
	var started := Time.get_ticks_msec()
	add_child(screen)
	while results.is_empty() and Time.get_ticks_msec() - started < LIMIT_S * 1000.0:
		await get_tree().process_frame
		for i in heroes.size():
			hurt[int(heroes[i].is_spellcaster())] += maxi(0, lives[i] - heroes[i].life)
			lives[i] = heroes[i].life
	var dead := heroes.filter(func(hero: Hero) -> bool: return hero.dead).size()
	print("MESSUNG %s;%d:%d;%d;%s;%d;%d;%d;%d;%d" % [str(options.get("group", "-")).get_file().get_basename(), number, screen.enemy_limit, seed_value,
		FightScreen.Result.keys()[results[0]] if not results.is_empty() else "ZEIT", screen.round_number, dead, hurt[1], hurt[0],
		heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.astral_energy, 0)])
	screen.queue_free()
	await get_tree().process_frame


## Nahkampfwaffen je Kampftalent, die beste im Laden zuerst (mit weniger Paradeabzug), dazu Bögen
const BLADES := {"Hiebwaffen": [118, 112, 66, 2], "Stichwaffen": [117, 67, 110, 14], "Schwerter": [1, 6], "Aexte": [134, 8], "Speere": [5, 69, 133]}
const BOWS: Array[int] = [19, 9]
## Kopf, Arme, Beine, Körper, Füße: das Beste, was die Klasse tragen darf
const ARMOUR := {"00_HeadSlot": [77, 78], "01_UpperarmsSlot": [84], "09_TorsoSlot": [80, 53, 75, 48], "13_FootSlot": [51, 50]}
## Mit `--light`: nur Leder und kein Schild
const LIGHT := {"00_HeadSlot": [78], "09_TorsoSlot": [53, 75, 48], "13_FootSlot": [51, 50]}
const SHIELD := 7
const ARROWS := 40


## Ausrüstung aus dem Laden, wie sie ein Spieler nach den ersten Kapiteln hat: Waffe zum besten Kampftalent (Elfen den Bogen), Schild,
## Rüstung, soweit die Klasse sie benutzen darf; AT und PA des Talents ausgeglichen
func _outfit(hero: Hero) -> void:
	var armour: Dictionary = LIGHT if options.has("light") else ARMOUR
	for slot_name: String in armour:
		_wear_first(hero, slot_name, armour[slot_name])
	var best := ""
	for skill: String in BLADES:
		if (best.is_empty() or hero.skill(skill) > hero.skill(best)) \
				and BLADES[skill].any(func(index: int) -> bool: return hero.can_use_item(Database.item(index))):
			best = skill
	hero.set_slot(FightHeroSlot.LEFT_HAND, null)
	_wear_first(hero, FightHeroSlot.RIGHT_HAND, BLADES[best])
	if hero.skill("Schusswaffen") >= hero.skill(best) and hero.can_use_item(Database.item(BOWS[0])):
		hero.add_to_backpack(hero.item_at(FightHeroSlot.RIGHT_HAND))
		_wear_first(hero, FightHeroSlot.RIGHT_HAND, BOWS)
		hero.set_slot(FightHeroSlot.LEFT_HAND, Database.item(FightHeroSlot.ARROW), ARROWS)
	elif not options.has("light") and hero.can_use_item(Database.item(SHIELD)):
		hero.set_slot(FightHeroSlot.LEFT_HAND, Database.item(SHIELD))
	var type := Hero.WEAPON_TYPE_NAMES.find(best) as Hero.WeaponType
	while hero.attack_values[best] > hero.parry_values[best] + 2 and GameState.rules.creation.shift_weapon_point(hero, type, false):
		pass
	print("HELD %s Stufe %d LE %d AE %d RS %d BE %d %s %s AT %d PA %d" % [hero.character_name, hero.level, hero.max_life, hero.max_astral, hero.armour,
		hero.encumbrance, hero.item_at(FightHeroSlot.RIGHT_HAND).item_name, best, hero.attack_values[best], hero.parry_values[best]])


func _wear_first(hero: Hero, slot_name: String, items: Array) -> void:
	for index: int in items:
		if hero.can_use_item(Database.item(index)):
			hero.set_slot(slot_name, Database.item(index))
			return
