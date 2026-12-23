extends Node
## Zauberlabor (22.12.2026): Kampfbildschirm mit einem Magier und einem Gegner zum Ausprobieren der Zauber und ihrer
## Darstellung. Der Gegner bewegt sich nie, greift nie an und hat fast unendlich viel LE; jeder Zauber gelingt und kostet
## nichts (`CombatMagic.training`, nur hier). Im Editor `tools/SpellLab.tscn` mit F6 starten. Die Leiste oben stellt
## Gegner und Regelvarianten um, lässt den Gegner auf Wunsch einmal zaubern (z. B. gegen die Gardianum-Kuppel) und setzt
## alles zurück. Einstellungen des Spiels bleiben unberührt. Neben dem Magier stehen zwei Helden, die selbst nie an der
## Reihe sind: einer verwundet und vergiftet (Balsam, Hexenspeichel, Klarum Purum …), einer versteinert (Verwandlung
## beenden); „Helden wieder verletzen“ stellt ihren Zustand her.
## Zweites Menü „Wetter“ (Wettertester, 22.12.2026): Regen, Schneefall und Wolkenschatten an und aus, Schnee und Eis am Boden,
## Fluss, Teich oder Sumpf auf dem Brett, ein Einbruch ins Eis und die Frage nach dem Kampf (`FightWeather`, `ColdBath`).

## Kampf, dessen Brett benutzt wird
@export var fight: PackedScene = preload("res://combat/fights/dsa/fight_010_rfight51.tscn")
## Vorgefertigter Held (Dateiname ohne Endung), der zaubert
@export var caster_file := "CALDRIN"
@export var caster_cell := Vector2i(5, 9)
@export var enemy_cell := Vector2i(5, 14)
@export var astral := 60
## Verwundeter und versteinerter Held (Dateiname ohne Endung) und ihre Felder
@export var patient_files: Array[String] = ["DURIN", "RHENAYA"]
@export var patient_cells: Array[Vector2i] = [Vector2i(4, 9), Vector2i(6, 9)]
const PATIENT_LIFE := 6
@export var enemy_life := 9999

## Gegner zur Auswahl: Mensch, Tier, Skelett, Dämon, Zweifeldgegner … (Nummern der Gegnerdaten)
const ENEMIES: Array[int] = [2, 35, 6, 8, 78, 4, 48]
const ENEMY_SPELLS := {"Fulminictus": 9, "Ignifaxius": 10}

var screen: FightScreen
## Gewählter Gegner, bleibt beim Zurücksetzen erhalten
static var enemy_index := 0
## Beim Start kämpft beim Ecliptifactus der Schatten mit, gleich was im Spiel eingestellt ist
static var _started := false
## Wettertester: offenes Menü, Wetter (`FightWeather.Kind`), Schnee und Gewässer; bleiben beim Zurücksetzen erhalten
enum Menu { SPELLS, WEATHER }
enum Water { NONE, STREAM, POND, BOG }
const WATER_NAMES := ["ohne Wasser", "Bach", "Teich", "Sumpf"]
static var menu := Menu.SPELLS
static var weather := FightWeather.Kind.CLEAR
static var snow := false
static var water := Water.NONE


func _ready() -> void:
	Settings.persist = false
	if not _started:
		_started = true
		Settings.rules.ecliptifactus_double_damage = false
	GameState.active().members.clear()
	var hero: Hero = GameState.load_hero(GameContent.active().start_heroes_dir.path_join(caster_file + ".tres"))
	GameState.add_hero(hero, 0)
	for number: int in Database.hero_spells_by_number():
		hero.spells[Database.hero_spells_by_number()[number].spell_name] = 18
	hero.max_astral = astral
	for file in patient_files:
		GameState.add_hero(GameState.load_hero(GameContent.active().start_heroes_dir.path_join(file + ".tres")), 0)
	FightWeather.forced_kind = weather
	FightWeather.forced_snow = int(snow)
	screen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": fight, "replace_enemies": [ENEMIES[enemy_index]], "enemy_limit": 1, "fight_param": 2})
	screen.enemies_act = false
	screen.endless = true
	add_child(screen)
	screen.magic.training = true
	_place()
	_fill_panel()
	_fill_weather_panel()
	if water != Water.NONE:
		add_water()


func _exit_tree() -> void:
	FightWeather.forced_kind = -1
	FightWeather.forced_snow = -1


func _place() -> void:
	var slot := caster()
	slot.cell = caster_cell
	slot.facing = 3
	var enemy := target()
	enemy.cell = enemy_cell
	enemy.facing = 1
	enemy.max_life = enemy_life
	enemy.astral_energy = 999
	screen.spectators.clear()
	for i in patient_cells.size():
		var patient := patients()[i]
		patient.cell = patient_cells[i]
		patient.facing = 3
		patient.phases = 0
		screen.spectators.append(patient)
	hurt_patients()
	_refresh()


## Der erste Held verwundet und vergiftet, der zweite versteinert
func hurt_patients() -> void:
	var wounded := patients()[0]
	wounded.hero.unconscious = false
	wounded.hero.dead = false
	wounded.hero.life = mini(PATIENT_LIFE, wounded.hero.max_life)
	if wounded.hero.poisons.is_empty():
		GameState.rules.conditions.poison(wounded.hero, Hero.Poison.ARAX)
	wounded.update_figure()
	var stone := patients()[1]
	stone.hero.life = stone.hero.max_life
	stone.add_status(&"petrified")
	stone.update_figure()


func patients() -> Array[FightHeroSlot]:
	return screen._hero_slots().slice(1)


func caster() -> FightHeroSlot:
	return screen._hero_slots()[0]


func target() -> FightEnemy:
	return screen.battlefield.get_node("%Enemies").get_child(0)


## AE und LE bleiben voll
func _refresh() -> void:
	caster().hero.astral_energy = astral
	caster().hero.life = caster().hero.max_life
	if target().life > 0:
		target().life = enemy_life


func _process(_delta: float) -> void:
	if screen != null and screen.mode == FightScreen.Mode.MENU:
		_refresh()


func _fill_panel() -> void:
	for id in ENEMIES:
		%Enemy.add_item(Database.enemy(id).localized_name())
	%Enemy.select(enemy_index)
	%Enemy.item_selected.connect(func(index: int) -> void:
		enemy_index = index
		_reset())
	for step: Array in RuleOptions.CHOICES[&"gardianum"]:
		%Gardianum.add_item("Gardianum: " + step[0])
	%Gardianum.select(Settings.rules.gardianum)
	%Gardianum.item_selected.connect(func(index: int) -> void:
		Settings.rules.gardianum = index as RuleOptions.Gardianum
		_reset())
	for style: String in ["Wie im Original", "Modern"]:
		%Style.add_item("Zauber: " + style)
	%Style.select(Settings.spell_style)
	%Style.item_selected.connect(func(index: int) -> void: Settings.spell_style = index as Settings.SpellStyle)
	for variant: String in ["Runden wie DSA2", "Schatten kämpft mit"]:
		%Eclipse.add_item("Ecliptifactus: " + variant)
	%Eclipse.select(0 if Settings.rules.ecliptifactus_double_damage else 1)
	%Eclipse.item_selected.connect(func(index: int) -> void:
		Settings.rules.ecliptifactus_double_damage = index == 0
		_reset())
	for spell_name: String in ENEMY_SPELLS:
		var button := Button.new()
		button.text = "Gegner: " + spell_name
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(enemy_casts.bind(ENEMY_SPELLS[spell_name]))
		%Buttons.add_child(button)
	%Corpse.pressed.connect(add_corpse)
	%Hurt.pressed.connect(hurt_patients)
	%Reset.pressed.connect(_reset)


## Menü „Wetter“ und der Umschalter; die Knöpfe beider Menüs liegen in Gruppen (`spell_menu`, `weather_menu`)
func _fill_weather_panel() -> void:
	for title: String in ["Menü: Zauber", "Menü: Wetter"]:
		%Menu.add_item(title)
	%Menu.select(menu)
	%Menu.item_selected.connect(func(index: int) -> void:
		menu = index as Menu
		_show_menu_items())
	for title: String in ["Klar", "Wolken", "Regen", "Starker Regen", "Schneefall"]:
		%Weather.add_item("Wetter: " + title)
	%Weather.select(weather)
	%Weather.item_selected.connect(func(index: int) -> void: show_weather(index as FightWeather.Kind))
	%Snow.set_pressed_no_signal(snow)
	%Snow.toggled.connect(func(on: bool) -> void:
		snow = on
		_reset())
	for title: String in WATER_NAMES:
		%Water.add_item("Brett: " + title)
	%Water.select(water)
	%Water.item_selected.connect(func(index: int) -> void:
		water = index as Water
		_reset())
	%BreakIce.pressed.connect(break_ice)
	%ColdBath.pressed.connect(func() -> void: ColdBath.run([caster().hero] as Array[Hero]))
	%NewBoard.pressed.connect(_reset)
	_show_menu_items()


func _show_menu_items() -> void:
	for item: Control in %Buttons.get_children():
		if item != %Menu and item != %Reset:
			item.visible = item.is_in_group(&"weather_menu") == (menu == Menu.WEATHER)


## Teilchen und Wolkenschatten sofort umschalten
func show_weather(kind: FightWeather.Kind) -> void:
	weather = kind
	FightWeather.forced_kind = kind
	screen.weather = kind
	FightWeather.show_on(screen.battlefield, kind)


## Ein Gewässer zwischen Magier und Gegner legen, Reihe für Reihe quer über das Brett bzw. rund
func add_water() -> void:
	var middle := (caster_cell + enemy_cell) / 2 + Vector2i(0, 1)
	var fields: Array = []
	for field in screen.battlefield.walkable_fields():
		var offset := field - middle
		var wet := absi(offset.y) <= 1 if water == Water.STREAM else Vector2(offset).length() <= 2.4
		if wet and screen._figure_at(field) == null:
			fields.append([field.x, field.y])
	var entry := {"name": "~swamp" if water == Water.BOG else "~water", "x": middle.x, "y": middle.y, "removed": [], "fields": fields}
	screen.battlefield.decor_placements.append(entry)
	(screen.battlefield.get_node("%Ground") as FightGround).add(screen.battlefield, entry)


## Der Magier geht zwei Schritte aufs Eis und bricht ein
func break_ice() -> void:
	var ice: Array[Vector2i] = screen.battlefield.walkable_fields().filter(screen.battlefield.is_ice)
	if screen.mode != FightScreen.Mode.MENU or ice.is_empty():
		return
	var way := FightPathfinder.new(screen.battlefield.walkable_fields(), [], caster().cell)
	var target := way.nearest(ice)
	if target.x < 0:
		return
	screen.mode = FightScreen.Mode.BUSY
	screen._menu.hide()
	screen.terrain.forced_ice = 1
	await screen.terrain.walk(caster(), way.path_to(target))
	screen.terrain.forced_ice = -1
	_refresh()
	screen._show_menu()


func _reset() -> void:
	get_tree().reload_current_scene()


## Der Gegner zaubert einmal auf den Magier (nur, wenn gerade das Menü offen ist)
func enemy_casts(number: int) -> void:
	if screen.mode != FightScreen.Mode.MENU:
		return
	screen.mode = FightScreen.Mode.BUSY
	screen._menu.hide()
	await screen.magic.cast(target(), screen.magic.monster_spells[number], caster(), caster().cell)
	_refresh()
	screen._show_menu()


## Eine Leiche neben dem Magier (für Skelettarius)
func add_corpse() -> void:
	var corpse := screen.spawn_enemy(ENEMIES[0], caster_cell + Vector2i(0, 1), false)
	corpse.life = 0
	corpse.update_figure()
