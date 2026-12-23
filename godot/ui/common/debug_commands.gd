class_name DebugCommands
extends Node
## Spielbefehle der Debug-Konsole (Wunsch vom 15.10.2026), angemeldet von `debug_console.gd`. Die
## Befehle sind englisch, die Texte deutsch. Ohne Argumente oeffnen die meisten eine Liste bzw.
## einen Regler; mit Argumenten wirken sie sofort. Ein Held kann vorn stehen (Namensanfang),
## sonst gilt der Held im Charakterbildschirm bzw. der erste der aktiven Gruppe.
##
##     item [Nr]                      Gegenstand an die Maus (Charakterbildschirm)
##     fight [Nr]                     Kampf des Originals starten
##     hunger|thirst [Held] [0-100]   Hunger bzw. Durst setzen
##     status [Held] [Zustand] [Art]  Gift, Krankheit, tot, bewusstlos, schlaeft, versteinert,
##                                    betrunken; heal hebt alles auf
##     set [Held] [Wert] [Zahl]       Eigenschaft, schlechte Eigenschaft, Talent, Zauber, LE, AE, AP
##     gods [Gott] [Zahl]             Götterstimmung zeigen bzw. setzen
##     flags [Suche] | flags Name Zahl Merkerliste (grün gesetzt, rot nicht) bzw. Merker setzen
##     map [Name]                     Karte wechseln (testmap = bemalte Testkarte)
##     time [Dauer|hh:mm]             Datum und Uhrzeit zeigen bzw. vorspulen (30m, 2h, 3d; 14:00
##                                    = bis zur nächsten 14:00)
##     weather [Index|Wert Zahl|reset] Wetter: Liste aller Wetterzustände mit Darstellung bzw. Index 0-9
##                                    setzen; clouds|darkness|light|rain 0-1, storm|snow on|off stellen
##                                    den modernen Himmel genau ein, reset nimmt das zurück
##     gif [fps] [Bilder|Ns]          GIF-Aufnahme (F11) zeigen bzw. einstellen (Voreinstellung 10 fps, 20
##                                    Bilder; „3s“ = drei Sekunden)
##     event [force] [Kennung|Suche]  Ereignis starten (Liste nach Ort oder Bereich mit Filter;
##                                    Kennung wie S16 oder strasse.S16 startet es direkt; force
##                                    überspringt die Startbedingungen wie den Ort)

const MANIFEST := "res://assets/nlt/fight/manifest.json"
const MAX_STACK := 99
## Zustaende fuer `status`: Schluessel, Anzeigename
const STATES := {"poison": "vergiftet", "disease": "krank", "dead": "tot",
	"unconscious": "bewusstlos", "asleep": "schläft", "petrified": "versteinert",
	"drunk": "betrunken", "heal": "alles heilen"}
const GLOBL_DISEASE_NAMES := 43
const GLOBL_POISON_NAMES := 391
## Werte fuer `set`, die keine Eigenschaft, kein Talent und kein Zauber sind
const VALUES := ["LE", "LE_MAX", "AE", "AE_MAX", "AP"]

var console: Node


func register_all() -> void:
	console.register("item", _cmd_item, "item [Nr] – Gegenstand an die Maus (Liste ohne Nr.)")
	console.register("fight", _cmd_fight, "fight [Nr] – Kampf des Originals starten (Liste ohne Nr.)")
	console.register("hunger", _cmd_hunger, "hunger [Held] [0-100] – Hunger setzen")
	console.register("thirst", _cmd_thirst, "thirst [Held] [0-100] – Durst setzen")
	console.register("status", _cmd_status,
			"status [Held] [poison|disease|dead|unconscious|asleep|petrified|drunk|heal] [Art]")
	console.register("set", _cmd_set, "set [Held] [MU|AG|Talent|Zauber|LE|LE_MAX|AE|AE_MAX|AP] [Zahl]")
	console.register("heal", _cmd_heal, "heal [Held|all] – LE und AE auf das Maximum (ohne Held: alle der Gruppe)")
	console.register("gods", _cmd_gods, "gods [Gott] [Zahl] – Götterstimmung zeigen/setzen")
	console.register("flags", _cmd_flags, "flags [Suche] – Merkerliste; flags Name Zahl – Merker setzen")
	console.register("map", _cmd_map, "map [Name] – Karte wechseln (testmap = bemalte Testkarte)")
	console.register("travel", _cmd_travel,
			"travel [Kreuzung | reveal | labels | ids | speed ms | teleport] – Weltkarte der Reise (ohne Argument: Auswahl bzw. Lage)")
	console.register("time", _cmd_time, "time [30m|2h|3d|14:00] – Zeit zeigen bzw. vorspulen")
	console.register("money", _cmd_money,
			"money [50D|30S|120|-5D|=100D] – Kasse der aktiven Gruppe zeigen, ändern bzw. setzen (D, S, H; ohne Einheit Heller)")
	console.register("weather", _cmd_weather,
			"weather [0-9 | clouds|darkness|light|rain 0-1 | storm|snow on|off | reset] – Wetter zeigen/setzen")
	console.register("gif", _cmd_gif, "gif [fps] [Bilder|3s] – GIF-Aufnahme mit F11 einstellen")
	console.register("npc", _cmd_npc,
			"npc [status | Name] – NPC aufnehmen: das Ereignis bzw. Gespräch, in dem er sich anschließt, durchspielen")
	console.register("lang", _cmd_lang,
			"lang [de|en|…|auto|pseudo on|off [Verlängerung]] – Sprache zeigen/wechseln, Pseudolokalisierung (G17)")
	console.register("camplog", CampLog.command,
			"camplog [on|off|overwrite|append] – Lagerprotokoll (Konsole und %APPDATA%\\Sternenschweif\\logs\\camp.log)")
	console.register("campnight", CampMode.debug_command,
			"campnight [quiet|event|fight|wake|wake_fight|nightmare|random] – Lagernächte vorgeben statt auswürfeln")
	console.register("level", _cmd_level,
			"level [Held|all] <Stufe> – Held bzw. ganze Gruppe auf Stufe setzen (AP und alle Steigerungen wie der Computer)")
	console.register("win", _cmd_win, "win – laufenden Kampf gewinnen; win auto on|off – jeden Kampf sofort gewinnen")
	console.register("event", _cmd_event,
			"event [force] [Kennung|Suche] – Ereignis starten (Liste ohne Kennung; force: Startbedingungen überspringen)")


# --- Helden ----------------------------------------------------------------------------------

func _character_screen() -> CharacterScreen:
	var mode := SceneRouter.current
	if mode != null and mode.has_node("CharacterScreen"):
		return mode.get_node("CharacterScreen")
	return get_tree().root.find_child("CharacterScreen", true, false) as CharacterScreen


func _current_hero() -> Hero:
	var screen := _character_screen()
	if screen != null and screen.visible and screen._hero != null:
		return screen._hero
	var members := GameState.active().members
	return members[0] if not members.is_empty() else null


## [Held, restliche Woerter]: steht vorn ein Heldenname (Anfang reicht, mindestens 3 Buchstaben),
## gilt dieser Held, sonst der aktuelle
func _hero_and_rest(args: String) -> Array:
	var words := args.split(" ", false)
	# zuerst ganze Namen aus mehreren Wörtern („Arva Von Harben“), längster zuerst
	for count in range(words.size(), 1, -1):
		var wanted := " ".join(words.slice(0, count)).to_lower()
		for hero in GameState.all_heroes():
			if hero.character_name.to_lower() == wanted:
				return [hero, words.slice(count)]
	if not words.is_empty() and words[0].length() >= 3:
		for hero in GameState.all_heroes():
			if hero.character_name.to_lower().begins_with(words[0].to_lower()):
				words.remove_at(0)
				return [hero, words]
	return [_current_hero(), words]


## Die Konsole ausblenden, damit Klicks die Liste bzw. den Bildschirm darunter erreichen
func _hide_console() -> void:
	console.hide_panel()


# --- level, win ---------------------------------------------------------------------------------

## Stufe setzen: je fehlende Stufe die AP auf die Grenze heben und wie beim Computer-Aufstieg steigern –
## Eigenschaften nach Vorzugsliste, LE/AE, alle Talent- und Zauberversuche. Niedrigere Stufen setzt der Befehl nicht.
func _cmd_level(args: String) -> String:
	var words := args.split(" ", false)
	if words.is_empty() or not words[-1].is_valid_int():
		return "level [Held|all] <Stufe>"
	var target := words[-1].to_int()
	words.remove_at(words.size() - 1)
	var heroes: Array[Hero] = []
	if not words.is_empty() and words[0].to_lower() in ["all", "alle", "gruppe"]:
		for hero in GameState.active().members + ([GameState.guest] if GameState.guest != null else []):
			if hero != null:
				heroes.append(hero)
	else:
		var hero: Hero = _hero_and_rest(" ".join(words))[0]
		if hero != null:
			heroes.append(hero)
	if heroes.is_empty():
		return "Kein Held."
	var rules := GameState.rules.advancement
	var report := PackedStringArray()
	for hero in heroes:
		var before := hero.level
		while hero.level < target and hero.level < 21 and hero.hero_class != Hero.HeroClass.NONE and not hero.dead:
			hero.adventure_points = maxi(hero.adventure_points, rules.ap_threshold(hero.level + 1))
			if rules.advance(hero) == 0:
				break
			rules.complete_automatically(hero)
		report.append("%s: Stufe %d → %d (%d AP)" % [hero.character_name, before, hero.level, hero.adventure_points])
	_refresh_screen()
	for hero in heroes:
		EventBus.inventory_changed.emit(hero)
	return "
".join(report)


func _cmd_win(args: String) -> String:
	var words := args.to_lower().split(" ", false)
	if not words.is_empty() and words[0] == "auto":
		if words.size() > 1:
			FightScreen.auto_win = words[1] in ["on", "an", "1"]
		return "Kämpfe sofort gewinnen: %s" % ("an" if FightScreen.auto_win else "aus")
	var screen := SceneRouter.current as FightScreen
	if screen == null:
		return "Kein Kampf (win auto on gewinnt jeden folgenden Kampf)."
	_hide_console()
	return "Kampf gewonnen." if screen.debug_win() else "Der Kampf ist schon vorbei."


# --- item --------------------------------------------------------------------------------------

func _cmd_item(args: String) -> String:
	var screen := _character_screen()
	if screen == null:
		return "Kein Charakterbildschirm (nur in der Erkundung)."
	var index := -1
	if args.strip_edges().is_valid_int():
		index = args.to_int()
	_pick_item(screen, index)
	return ""


func _pick_item(screen: CharacterScreen, index: int) -> void:
	var items: Array[Item] = []
	for i in Database.item_count():
		var entry := Database.item(i)
		if entry != null and i != 0 and i != Database.MONEY_ITEM:
			items.append(entry)
	var item: Item = null
	if index >= 0:
		item = Database.item(index)
		if item == null:
			console.print_line("Gegenstand %d gibt es nicht." % index)
			return
	else:
		_hide_console()
		var rows: Array = items.map(_item_row)
		var icons: Array = items.map(func(entry: Item) -> Texture2D: return entry.icon)
		var chosen := await Ui.table("Gegenstand erstellen", ["Nr", "Name", "Gew.", "Art", "TP / RS", "AT/PA"],
				rows, icons)
		if chosen < 0:
			return
		item = items[chosen]
	var count := 1
	if item.stackable:
		count = await Ui.number("Wie viele %s?" % item.item_name_plural, 1, MAX_STACK)
		if count < 1:
			return
	if not screen.visible:
		screen.open_for(_current_hero())
	_hide_console()
	screen.carry_new_item(item, count)


func _item_row(item: Item) -> Array:
	var kind := "Gegenstand"
	var values := ""
	var modifiers := ""
	if item is Weapon:
		var weapon := item as Weapon
		kind = NltTexts.text("GLOBLTXT", 75 + weapon.weapon_skill)
		values = "%dW6%+d" % [weapon.damage_dice_w6, weapon.damage_bonus]
		modifiers = "%d/%d" % [weapon.attack_mod, weapon.parry_mod]
	elif item is Armour:
		var armour := item as Armour
		kind = "Rüstung"
		values = "RS %d BE %d" % [armour.protection, armour.encumbrance]
	elif item is Food:
		kind = "Nahrung"
	elif item is Consumable:
		kind = "Trank/Kraut"
	return [item.item_index, item.item_name, item.weight_ounces, kind, values, modifiers]


# --- fight -------------------------------------------------------------------------------------

func _cmd_fight(args: String) -> String:
	if SceneRouter.slot == null:
		return "Kämpfe starten nur aus der Hauptszene (Main.tscn)."
	if args.strip_edges().is_valid_int():
		return "" if SceneRouter.start_fight(args.to_int()) else "Kampf %s gibt es nicht." % args
	_choose_fight()
	return ""


func _choose_fight() -> void:
	var fights: Array = _manifest().get("fights", [])
	if fights.is_empty():
		console.print_line("Keine Kampfdaten (tools/kampf_godot.py und build_fight_assets.gd).")
		return
	var rows: Array = fights.map(func(fight: Dictionary) -> Array:
		return [int(fight.nr), fight.name, fight.scenario_name, _enemy_summary(fight.enemies)])
	_hide_console()
	var chosen := await Ui.table("Kampf starten", ["Nr", "Kampf", "Ort", "Gegner"], rows)
	if chosen >= 0 and not SceneRouter.start_fight(int(fights[chosen].nr)):
		console.print_line("Kampfszene %d fehlt (build_fight_assets.gd)." % int(fights[chosen].nr))


## „8x Krieger, 2x Ork“ (die DSA-Schrift hat kein ×)
func _enemy_summary(enemies: Array) -> String:
	var counts := {}
	for enemy: Dictionary in enemies:
		counts[enemy.name] = counts.get(enemy.name, 0) + 1
	var parts: Array[String] = []
	for entry_name: String in counts:
		parts.append("%dx %s" % [counts[entry_name], entry_name])
	return ", ".join(parts)


func _manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return data if data is Dictionary else {}


# --- hunger, thirst ----------------------------------------------------------------------------

func _cmd_hunger(args: String) -> String:
	return _need(args, "hunger", "Hunger")


func _cmd_thirst(args: String) -> String:
	return _need(args, "thirst", "Durst")


func _need(args: String, property: String, title: String) -> String:
	var parsed := _hero_and_rest(args)
	var hero: Hero = parsed[0]
	var words: PackedStringArray = parsed[1]
	if hero == null:
		return "Kein Held."
	if not words.is_empty() and words[0].is_valid_int():
		hero.set(property, clampi(words[0].to_int(), 0, 100))
		_refresh_screen()
		return "%s von %s: %d %%" % [title, hero.character_name, hero.get(property)]
	_ask_need(hero, property, title)
	return ""


func _ask_need(hero: Hero, property: String, title: String) -> void:
	_hide_console()
	var value := await Ui.slider("%s von %s (%%)" % [title, hero.character_name], 0, 100, hero.get(property))
	if value >= 0:
		hero.set(property, value)
		_refresh_screen()


# --- status ------------------------------------------------------------------------------------

func _cmd_status(args: String) -> String:
	var parsed := _hero_and_rest(args)
	var hero: Hero = parsed[0]
	var words: PackedStringArray = parsed[1]
	if hero == null:
		return "Kein Held."
	if words.is_empty():
		_choose_status(hero)
		return ""
	if not STATES.has(words[0]):
		return "Unbekannter Zustand '%s' (%s)." % [words[0], ", ".join(STATES.keys())]
	var kind := 0
	if words.size() > 1:
		kind = _kind_from(words[0], words[1])
		if kind == 0:
			return "Unbekannte Art '%s'." % words[1]
	elif words[0] in ["poison", "disease"]:
		_choose_kind(hero, words[0])
		return ""
	return _apply_status(hero, words[0], kind)


func _choose_status(hero: Hero) -> void:
	_hide_console()
	var keys: Array = STATES.keys()
	var index := await Ui.choose("Zustand für %s" % hero.character_name, keys.map(func(key: String) -> String:
		return STATES[key]))
	if index < 0:
		return
	if keys[index] in ["poison", "disease"]:
		await _choose_kind(hero, keys[index])
	else:
		console.print_line(_apply_status(hero, keys[index], 0))


func _choose_kind(hero: Hero, state: String) -> void:
	_hide_console()
	var names := _kind_names(state)
	var index := await Ui.choose(STATES[state].capitalize(), names)
	if index >= 0:
		console.print_line(_apply_status(hero, state, index + 1))


## Namen der Gifte bzw. Krankheiten in der Nummerierung des Originals (ab 1)
func _kind_names(state: String) -> Array:
	var count := Hero.Poison.size() if state == "poison" else Hero.Disease.size()
	var base := GLOBL_POISON_NAMES if state == "poison" else GLOBL_DISEASE_NAMES
	var names: Array = []
	for i in range(1, count + 1):
		names.append(NltTexts.text("GLOBLTXT", base + i))
	return names


## Art als Zahl oder Namensanfang, 0 = unbekannt
func _kind_from(state: String, word: String) -> int:
	if word.is_valid_int():
		return word.to_int()
	var names := _kind_names(state)
	for i in names.size():
		if String(names[i]).to_lower().begins_with(word.to_lower()):
			return i + 1
	return 0


func _apply_status(hero: Hero, state: String, kind: int) -> String:
	match state:
		"poison":
			GameState.rules.conditions.poison(hero, kind)
		"disease":
			GameState.rules.conditions.make_ill(hero, kind)
		"dead":
			hero.change_life(-hero.life)
		"unconscious":
			hero.unconscious = true
		"asleep":
			hero.asleep = true
		"petrified":
			hero.petrified = true
		"drunk":
			GameState.rules.conditions.get_drunk(hero)
		"heal":
			# Gifte und Krankheiten in die Genesung (Abzuege kommen wie im Spiel zurueck), alle
			# Zustaende aus, Tote mit 1 LE zurueck
			while GameState.rules.conditions.cure_poison(hero):
				pass
			while GameState.rules.conditions.heal_disease(hero):
				pass
			hero.dead = false
			hero.unconscious = false
			hero.asleep = false
			hero.petrified = false
			GameState.rules.conditions.sober_up(hero)
			hero.life = maxi(hero.life, 1)
	_refresh_screen()
	return "%s: %s%s" % [hero.character_name, STATES[state],
		" (%s)" % _kind_names(state)[kind - 1] if kind > 0 else ""]


# --- set ---------------------------------------------------------------------------------------

func _cmd_set(args: String) -> String:
	var parsed := _hero_and_rest(args)
	var hero: Hero = parsed[0]
	var words: PackedStringArray = parsed[1]
	if hero == null:
		return "Kein Held."
	if words.size() < 2:
		_choose_value(hero, words[0] if words.size() == 1 else "")
		return ""
	var key := _value_key(hero, " ".join(words.slice(0, words.size() - 1)))
	if key.is_empty() or not words[words.size() - 1].lstrip("-").is_valid_int():
		return "Unbekannter Wert oder keine Zahl (z. B. set MU 20, set Tjalf Klettern 8)."
	_write_value(hero, key, words[words.size() - 1].to_int())
	return "%s: %s = %d" % [hero.character_name, key, _read_value(hero, key)]


## LE und AE auffüllen (Playtest PT48): ein Held oder alle der aktiven Gruppe; Tote bleiben tot
func _cmd_heal(args: String) -> String:
	var heroes: Array[Hero] = []
	if args.strip_edges().is_empty() or args.strip_edges().to_lower() == "all":
		heroes.assign(GameState.active_heroes())
	else:
		var parsed := _hero_and_rest(args)
		if parsed[0] != null:
			heroes.append(parsed[0])
	var names: PackedStringArray = []
	for hero in heroes:
		if hero.dead:
			continue
		hero.life = hero.max_life
		hero.astral_energy = hero.max_astral
		hero.unconscious = false
		names.append(hero.character_name)
	return "Aufgefüllt: %s" % (", ".join(names) if not names.is_empty() else "niemand")


## Alle einstellbaren Werte des Helden in Listenreihenfolge
func _value_keys(hero: Hero) -> Array[String]:
	var keys: Array[String] = []
	keys.append_array(Character.ATTRIBUTES)
	keys.append_array(Hero.NEGATIVE_ATTRIBUTES)
	keys.append_array(VALUES)
	keys.append_array(hero.skills.keys())
	keys.append_array(hero.spells.keys())
	return keys


## Schluessel aus der Eingabe (Kuerzel ohne Gross-/Kleinschreibung, sonst Namensanfang)
func _value_key(hero: Hero, word: String) -> String:
	var keys := _value_keys(hero)
	for key in keys:
		if key.to_lower() == word.to_lower():
			return key
	for key in keys:
		if key.to_lower().begins_with(word.to_lower()):
			return key
	return ""


func _choose_value(hero: Hero, filter: String) -> void:
	var keys := _value_keys(hero).filter(func(value_key: String) -> bool:
		return filter.is_empty() or value_key.to_lower().begins_with(filter.to_lower()))
	_hide_console()
	var rows: Array = keys.map(func(value_key: String) -> Array: return [value_key, _read_value(hero, value_key)])
	var index := await Ui.table("Wert von %s ändern" % hero.character_name, ["Wert", "jetzt"], rows)
	if index < 0:
		return
	var key: String = keys[index]
	var value := await Ui.number("%s von %s" % [key, hero.character_name], -99, 999)
	if value != Ui.CANCELLED:
		_write_value(hero, key, value)
		console.print_line("%s: %s = %d" % [hero.character_name, key, _read_value(hero, key)])


func _read_value(hero: Hero, key: String) -> int:
	match key:
		"LE":
			return hero.life
		"LE_MAX":
			return hero.max_life
		"AE":
			return hero.astral_energy
		"AE_MAX":
			return hero.max_astral
		"AP":
			return hero.adventure_points
	if key in Character.ATTRIBUTES:
		return hero.attributes.get(key, 0)
	if key in Hero.NEGATIVE_ATTRIBUTES:
		return hero.negative_attributes.get(key, 0)
	if key in hero.skills:
		return hero.skills[key]
	return hero.spells.get(key, 0)


## Setzt den Grundwert (bei Eigenschaften bleiben laufende Abzuege und Boni erhalten)
func _write_value(hero: Hero, key: String, value: int) -> void:
	match key:
		"LE":
			hero.life = value
		"LE_MAX":
			hero.max_life = value
		"AE":
			hero.astral_energy = value
		"AE_MAX":
			hero.max_astral = value
		"AP":
			hero.adventure_points = value
		_:
			if key in Character.ATTRIBUTES:
				hero.attributes[key] = value
				hero.update_movement_points()
			elif key in Hero.NEGATIVE_ATTRIBUTES:
				hero.negative_attributes[key] = value
			elif key in hero.skills:
				hero.skills[key] = value
			else:
				hero.spells[key] = value
	_refresh_screen()


# --- gods --------------------------------------------------------------------------------------

func _cmd_gods(args: String) -> String:
	var words := args.split(" ", false)
	if words.size() >= 2 and words[words.size() - 1].lstrip("-").is_valid_int():
		var number := _god_number(" ".join(words.slice(0, words.size() - 1)))
		if number == 0:
			return "Unbekannter Gott '%s'." % words[0]
		GameState.world.god_favour[number] = words[words.size() - 1].to_int()
	var lines: Array[String] = []
	for number in range(1, WorldState.GOD_COUNT + 1):
		lines.append("%-9s %d" % [GameState.god_name(number), GameState.world.god_favour[number]])
	return "Götterstimmung:\n" + "\n".join(lines)


## Gottesnummer aus Zahl oder Namensanfang, 0 = unbekannt
func _god_number(word: String) -> int:
	if word.is_valid_int():
		var number := word.to_int()
		return number if number >= 1 and number <= WorldState.GOD_COUNT else 0
	for number in range(1, WorldState.GOD_COUNT + 1):
		if GameState.god_name(number).to_lower().begins_with(word.to_lower()):
			return number
	return 0


# --- flags -------------------------------------------------------------------------------------

func _cmd_flags(args: String) -> String:
	var words := args.split(" ", false)
	if words.size() == 2 and words[1].lstrip("-").is_valid_int():
		if not Database.flags().has(words[0]):
			return "Merker '%s' steht nicht im Katalog." % words[0]
		GameState.world.set_flag(words[0], words[1].to_int())
		return "%s = %d" % [words[0], GameState.world.flag(words[0])]
	if Database.flags().size() == 0:
		return "Kein Merkerkatalog (%s)." % FlagCatalog.PATH
	_hide_console()
	Ui.flag_list(args.strip_edges())
	return ""


# --- map ---------------------------------------------------------------------------------------

func _cmd_map(args: String) -> String:
	if SceneRouter.slot == null:
		return "Karten wechseln nur aus der Hauptszene (Main.tscn)."
	var maps := _maps()
	var wanted := args.strip_edges().to_upper()
	if not wanted.is_empty():
		for entry: Array in maps:
			if String(entry[0]).to_upper() == wanted:
				_change_map(entry[0])
				return ""
		return "Unbekannte Karte '%s'." % args
	_choose_map(maps)
	return ""


func _choose_map(maps: Array) -> void:
	_hide_console()
	var index := await Ui.table("Karte wechseln", ["Karte", "Größe", "Automap"], maps)
	if index >= 0:
		_change_map(maps[index][0])


## [Name, Groesse, Kachelsatz] je Karte (Layout-Szenen, `MapLoader.layout_path`), die bemalte
## Testkarte zuerst
func _maps() -> Array:
	var names: Array[String] = [ExplorationMode.TEST_MAP]
	names.append_array(MapLoader.map_names())
	var maps: Array = []
	for map_name in names:
		var layout := (load(MapLoader.layout_path(map_name)) as PackedScene).instantiate() as MapLayout
		var grid := layout.grid()
		var atlas := grid.tile_set.get_source(0) as TileSetAtlasSource
		maps.append([map_name, "%dx%d" % [grid.get_used_rect().end.x, grid.get_used_rect().end.y],
				atlas.texture.resource_path.get_file().trim_suffix("_atlas.png")])
		layout.free()
	return maps


func _change_map(map: String) -> void:
	SceneRouter.change_mode(&"exploration", {"map": map})
	console.print_line("Karte: %s" % map)


# --- travel ------------------------------------------------------------------------------------

## Weltkarte der Reise (G10.4). Ohne Argument eine Auswahl: die letzte Reiselage der Gruppe, alle
## Orte (an ihrem ersten Tor) – oder, schon auf der Reise, die Lage. `travel <Kreuzung>` versetzt bzw.
## startet dort. Schalter (gespeichert in `Settings`): `reveal`, `labels`, `ids` je `on|off` (ohne:
## umschalten), `speed <ms je Spieltag>` (0 = Wert der Szene); `teleport`: der nächste Klick auf die
## Karte versetzt die Gruppe (im Debug-Modus geht das immer mit Strg+Klick).
func _cmd_travel(args: String) -> String:
	if SceneRouter.slot == null:
		return "Die Reise geht nur aus der Hauptszene (Main.tscn)."
	var words := args.strip_edges().split(" ", false)
	var mode := SceneRouter.current as TravelMode
	if words.is_empty():
		if mode != null:
			return _travel_state(mode)
		_choose_travel_start()
		return ""
	var word := words[0].to_lower()
	var switch := words[1].to_lower() if words.size() > 1 else ""
	match word:
		"reveal", "labels", "ids":
			var key: String = {"reveal": "travel_reveal", "labels": "travel_labels", "ids": "travel_junction_ids"}[word]
			Settings.set(key, switch == "on" if switch in ["on", "off"] else not Settings.get(key))
			Settings.save_settings()
			if mode != null:
				mode.apply_debug()
			return "%s: %s" % [word, "an" if Settings.get(key) else "aus"]
		"speed":
			if switch.is_valid_int():
				Settings.travel_day_ms = maxi(switch.to_int(), 0)
				Settings.save_settings()
				if mode != null:
					mode.apply_debug()
			return "Ein Spieltag dauert %s" % ("so lange wie in der Szene" if Settings.travel_day_ms == 0
				else "%d ms" % Settings.travel_day_ms)
		"teleport":
			if mode == null:
				return "Erst auf die Reise (travel)."
			mode.teleport_armed = true
			_hide_console()
			return ""
	if not word.is_valid_int():
		return "Unbekannt: %s (travel [Kreuzung | reveal | labels | ids | speed | teleport])" % word
	if mode != null:
		var junction := mode.world_map.junction(word.to_int())
		if junction == null:
			return "Kreuzung %s gibt es nicht." % word
		mode.teleport_to_junction(junction.id)
	else:
		SceneRouter.change_mode(&"travel", {"junction": word.to_int()})
	_hide_console()
	return ""


func _travel_state(mode: TravelMode) -> String:
	var here := mode.controller.position()
	if here.is_at_junction():
		var place := mode.world_map.place_at(here.junction)
		return "Kreuzung %d%s" % [here.junction, " (%s)" % place.display_name if place != null else ""]
	return "Abschnitt %d, %d von %d Wegeinheiten, von Kreuzung %d, Tempo %d je Takt" % [here.section, here.progress,
		mode.world_map.route(here.section).length * TravelRules.LENGTH_UNIT, here.junction, mode.controller.speed]


## Startpunkt wählen: letzte Reiselage oder ein Ort (erstes Tor)
func _choose_travel_start() -> void:
	_hide_console()
	var world_map: WorldMap = load(TravelMode.WORLD_MAP).instantiate()
	var rows: Array = []
	var junctions: Array[int] = []
	var here := GameState.active().travel
	if here != null:
		rows.append(["Letzte Reiselage", "", "Kreuzung %d%s" % [here.junction,
			"" if here.is_at_junction() else ", Abschnitt %d" % here.section]])
		junctions.append(-1)
	var kinds := {TravelPlace.Kind.TOWN: "Stadt", TravelPlace.Kind.VILLAGE: "Dorf", TravelPlace.Kind.DUNGEON: "Dungeon"}
	for place in world_map.places():
		rows.append([place.display_name, kinds[place.kind], "Kreuzung %s" % ", ".join(Array(place.junctions).map(str))])
		junctions.append(place.junctions[0])
	world_map.free()
	var index := await Ui.table("Reise beginnen", ["Ort", "Art", "Kreuzungen"], rows)
	if index < 0:
		return
	SceneRouter.change_mode(&"travel", {} if junctions[index] < 0 else {"junction": junctions[index]})


# --- time --------------------------------------------------------------------------------------

## Ohne Argument Datum und Uhrzeit; mit Dauer (Zahl mit m, h oder d, ohne Einheit Stunden) bzw.
## Uhrzeit (hh:mm, die nächste) läuft die Uhr vor – mit allem, was an ihr hängt (Hunger, Gifte,
## Zeitwirkungen, Tageswechsel, Markt)
func _cmd_time(args: String) -> String:
	var text := args.strip_edges().to_lower()
	if not text.is_empty():
		var seconds := _time_seconds(text)
		if seconds <= 0:
			return "Unbekannte Zeitangabe '%s' (z. B. 30m, 2h, 3d, 14:00)." % args
		World.clock.advance(seconds)
		_refresh_screen()
	return "%s, %s Uhr" % [GameState.rules.calendar.date_text(World.clock), World.clock.clock_text()]


## Sekunden bis zur Zeitangabe; 0 = nicht verstanden
func _time_seconds(text: String) -> int:
	if text.contains(":"):
		var parts := text.split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			return 0
		var target := (int(parts[0]) % 24) * Clock.HOUR_SECONDS + clampi(int(parts[1]), 0, 59) * 60
		var now := World.clock.time_seconds
		return target - now if target > now else Clock.DAY_SECONDS - now + target
	var units := {"m": 60, "h": Clock.HOUR_SECONDS, "d": Clock.DAY_SECONDS}
	var unit := text.right(1)
	var number := text.left(-1) if units.has(unit) else text
	if not number.is_valid_int():
		return 0
	return int(number) * units.get(unit, Clock.HOUR_SECONDS)


# --- money -------------------------------------------------------------------------------------

## Kasse der aktiven Gruppe: ohne Argument zeigen, sonst Betrag dazu (+/−) bzw. mit „=“ setzen; Einheiten D (Dukaten),
## S (Silber), H (Heller), ohne Einheit Heller. Direkt in die Kasse, ohne Anteil für einen NPC.
func _cmd_money(args: String) -> String:
	var party := GameState.active()
	var text := args.strip_edges().to_upper().replace(" ", "")
	if not text.is_empty():
		var setting := text.begins_with("=")
		if setting:
			text = text.substr(1)
		var heller: Variant = _money_heller(text)
		if heller == null:
			return "Unbekannter Betrag '%s' (z. B. 50D, 30S, 120, -5D, =100D)." % args
		party.money_heller = maxi(0, int(heller) if setting else party.money_heller + int(heller))
		_refresh_screen()
	return "Kasse: %s" % GameState.rules.trade.money_text(party.money_heller)


## Betrag in Hellern („50D“, „-30S“, „120“), null = nicht verstanden
func _money_heller(text: String) -> Variant:
	var factors := {"D": 100, "S": 10, "H": 1}
	var unit := text.right(1)
	var number := text.left(-1) if factors.has(unit) else text
	if not number.is_valid_int():
		return null
	return int(number) * int(factors.get(unit, 1))


# --- weather -----------------------------------------------------------------------------------

const WEATHER_VALUES: PackedStringArray = ["clouds", "darkness", "light", "rain"]
const WEATHER_SWITCHES: PackedStringArray = ["storm", "snow"]


## NPCs prüfen: Liste aller acht mit ihren Aufnahmestellen (aus den Ereignis- und Gesprächsdateien gelesen: Knoten
## „Gruppe: aufnehmen“), dann das gewählte Ereignis (Startbedingungen übersprungen) bzw. Gespräch durchspielen. Agdan
## kommt über das Heidekraut: der erste Held bekommt Sumpfrantze und Heidekraut, das Noctrux-Dokument gilt als
## gelesen, dann wird das Heidekraut benutzt. `npc status` zeigt den Gast-Platz.
func _cmd_npc(args: String) -> String:
	var word := args.strip_edges()
	if word == "status":
		return _npc_status()
	var sources := npc_sources()
	var names: Array[String] = []
	for npc_id in range(1, EventHeroes.COMPANIONS.size()):
		names.append(EventHeroes.COMPANIONS[npc_id])
	if not word.is_empty() and word in names:
		_play_npc(word, sources.get(word, []))
		return ""
	# die Liste läuft für sich (die Konsole wartet nicht auf Befehle mit await)
	_choose_npc(names, sources)
	return ""


func _choose_npc(names: Array[String], sources: Dictionary) -> void:
	_hide_console()
	var rows: Array = names.map(func(npc: String) -> Array:
		var where: Array = sources.get(npc, [])
		return [npc, GameContent.active().npc_files[EventHeroes.COMPANIONS.find(npc)].capitalize(),
			", ".join(where.map(func(s: Array) -> String: return s[1])) if not where.is_empty() else "Heidekraut (Gegenstand 334)"])
	var chosen := await Ui.table("NPC aufnehmen (Ereignis bzw. Gespräch durchspielen)", ["Kennung", "Name", "Aufnahme in"], rows)
	if chosen >= 0:
		await _play_npc(names[chosen], sources.get(names[chosen], []))


## NPC-Kennung → [[Dateipfad, Ereignis-/Gesprächs-ID, ist Gespräch]] aus allen Editor-Dateien
static func npc_sources() -> Dictionary:
	var result := {}
	for path: String in EventCatalog.files():
		var file: EditorFile = EventCatalog.files()[path]
		for flow: EditorFlow in file.flows.values():
			for node: Dictionary in flow.nodes.values():
				if node.get("type") == "party" and node.get("action") == "join":
					var npc := str(node.get("npc", ""))
					var list: Array = result.get_or_add(npc, [])
					if not list.any(func(s: Array) -> bool: return s[1] == flow.id):
						list.append([path, flow.id, path.get_extension() in ["dtlk", "tlk"]])
	return result


func _play_npc(npc: String, where: Array) -> void:
	_hide_console()
	if npc == "agdan":
		var hero := GameState.active().members[0] if GameState.active().has_members() else null
		if hero == null:
			return
		var items := GameState.rules.items
		GameState.world.set_flag(ItemsDSA2.DOCUMENT_FLAGS[ItemsDSA2.NOCTRUX_DOCUMENT], 1)
		hero.add_to_backpack(Database.item(ItemsDSA2.SWAMP_RAT))
		hero.add_to_backpack(Database.item(ItemsDSA2.HEATHER))
		for slot in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot) != null and hero.item_at(slot).item_index == ItemsDSA2.HEATHER:
				await items.use(hero, slot)
				break
		console.print_line(_npc_status())
		return
	if where.is_empty():
		console.print_line("Für %s gibt es keine Aufnahmestelle." % npc)
		return
	var source: Array = where[0]
	if where.size() > 1:
		var pick := await Ui.choose("%s: welche Stelle?" % npc, where.map(func(s: Array) -> String: return s[1]))
		if pick < 0:
			return
		source = where[pick]
	if source[2]:
		var result := await DialogRunner.start_dialog(source[1])
		console.print_line("Gespräch %s: %s" % [source[1], result])
	else:
		var entry := EventCatalog.by_id(source[1])
		if entry != null:
			await _run_event(entry, true)
	console.print_line(_npc_status())


func _npc_status() -> String:
	var guest := GameState.guest
	if guest == null:
		return "Gast-Platz: leer"
	return "Gast-Platz: %s (NPC %d, %s, Gruppe %d)" % [guest.character_name, guest.npc_id,
		EventHeroes.companion_id(guest), guest.group]


## Sprache wechseln (nur für diese Sitzung) bzw. Pseudolokalisierung: verlängerte, markierte Texte zeigen fest
## verdrahtete (nicht übersetzte) Texte und zu enge Fenster
func _cmd_lang(args: String) -> String:
	var words := args.split(" ", false)
	if words.size() >= 2 and words[0] == "pseudo":
		PseudoTranslation.set_enabled(words[1] == "on", float(words[2]) if words.size() >= 3 else 0.4)
		return "Pseudolokalisierung %s (neu aufgebaute Fenster zeigen sie ganz)." % ("an" if PseudoTranslation.enabled() else "aus")
	if words.size() == 1:
		Settings.language = "" if words[0] == "auto" else words[0]
		Settings.apply_language()
	return "Sprache: %s (eingestellt: %s; vorhanden: %s)" % [TranslationServer.get_locale(),
		Settings.language if not Settings.language.is_empty() else "automatisch", ", ".join(Settings.languages())]


func _cmd_weather(args: String) -> String:
	var words := args.split(" ", false)
	if words.is_empty():
		_choose_weather()
		return ""
	if words[0] == "reset":
		LocationSky.overrides.clear()
		return "Wetter wieder nach der Wetterstufe.\n" + _weather_status()
	if words[0].is_valid_int():
		var index := words[0].to_int()
		if index < 0 or index >= GameState.rules.weather.index_count():
			return "Wetterindex 0-%d." % (GameState.rules.weather.index_count() - 1)
		_set_weather(index)
		return _weather_status()
	if words.size() == 2 and words[0] in WEATHER_VALUES and words[1].is_valid_float():
		LocationSky.overrides[words[0]] = clampf(words[1].to_float(), 0.0, 1.0)
		return _weather_status()
	if words.size() == 2 and words[0] in WEATHER_SWITCHES and words[1] in ["on", "off"]:
		LocationSky.overrides[words[0]] = words[1] == "on"
		return _weather_status()
	if words[0] == "show":
		return _weather_status()
	var last := GameState.rules.weather.index_count() - 1
	return "weather [0-%d] | clouds|darkness|light|rain 0-1 | storm|snow on|off | reset | show" % last


## Alle Wetterzustände mit Stufe und Darstellung; die Wahl setzt Index und Stufe
func _choose_weather() -> void:
	var weather := GameState.rules.weather
	var winter := _winter()
	var rows: Array = []
	for index in weather.index_count():
		var level := weather.level_of(index)
		rows.append([index, level, LocationSky.LEVEL_NAMES[level], LocationSky.describe(level, winter)])
	_hide_console()
	var chosen := await Ui.table("Wetter (%s; klassisch: wie im Original kein Wetter in der 3D-Ansicht)"
		% ("Winter" if winter else "nicht Winter"), ["Index", "Stufe", "Wetter", "Darstellung (moderner Himmel)"], rows)
	if chosen >= 0:
		_set_weather(chosen)
		console.print_line(_weather_status())


func _set_weather(index: int) -> void:
	GameState.world.weather_index = index
	GameState.world.weather_level = GameState.rules.weather.level_of(index)


func _winter() -> bool:
	return GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER


## Aktueller Stand: Index, Stufe, Darstellung, eigene Werte
func _weather_status() -> String:
	var world := GameState.world
	var level := World.weather.level()
	var text := "Wetter: Index %d, Stufe %d (%s) – %s" % [world.weather_index, level, LocationSky.LEVEL_NAMES[level],
		LocationSky.describe(level, _winter())]
	if not LocationSky.overrides.is_empty():
		text += "\n  eigene Werte: %s (weather reset)" % ", ".join(LocationSky.overrides.keys().map(
			func(key: String) -> String: return "%s %s" % [key, LocationSky.overrides[key]]))
	if Settings.sky_style == Settings.SkyStyle.CLASSIC:
		text += "\n  Himmel klassisch: Wetter wird wie im Original nicht gezeigt (Optionen: Himmel modern)"
	return text


# --- gif ---------------------------------------------------------------------------------------

func _cmd_gif(args: String) -> String:
	var words := args.split(" ", false)
	if not words.is_empty():
		if not words[0].is_valid_int():
			return "gif [fps] [Bilder|Ns], z. B. gif 15 3s"
		Settings.gif_fps = clampi(words[0].to_int(), 1, 50)
	if words.size() > 1:
		var length := words[1]
		if length.ends_with("s") and length.trim_suffix("s").is_valid_float():
			Settings.gif_frames = maxi(roundi(length.trim_suffix("s").to_float() * Settings.gif_fps), 1)
		elif length.is_valid_int():
			Settings.gif_frames = maxi(length.to_int(), 1)
		else:
			return "Länge in Bildern (20) oder Sekunden (3s)."
	if not words.is_empty():
		Settings.save_settings()
	return "GIF mit F11: %d fps, %d Bilder (%.1f s), 640 × 360, nach %s" % [Settings.gif_fps, Settings.gif_frames,
		float(Settings.gif_frames) / Settings.gif_fps, ProjectSettings.globalize_path(GifRecorder.DIR)]


# --- event -------------------------------------------------------------------------------------

func _cmd_event(args: String) -> String:
	var words := args.split(" ", false)
	var force := not words.is_empty() and words[0] == "force"
	if force:
		words.remove_at(0)
	var rest := " ".join(words)
	var entry := EventCatalog.by_id(rest) if not rest.is_empty() else null
	if entry != null:
		_run_event(entry, force)
	else:
		_choose_event(rest, force)
	return ""


## Ort oder Bereich wählen, dann das Ereignis aus der Tabelle (filterbar)
func _choose_event(search: String, force: bool) -> void:
	_hide_console()
	var places := EventCatalog.places()
	var choices: Array = ["Nach Ort ..."]
	choices.append_array(EventCatalog.AREA_NAMES.values())
	var choice := await Ui.choose("Ereignisse: welcher Bereich?", choices)
	if choice < 0:
		return
	var title: String = choices[choice]
	var entries: Array[EventCatalog.Entry] = []
	if choice == 0:
		var names: Array = places.keys().map(func(place_name: String) -> String:
			return "%s (%d)" % [GameContent.active().place_names[place_name], places[place_name]])
		var place := await Ui.choose("Ereignisse: welcher Ort?", names)
		if place < 0:
			return
		title = GameContent.active().place_names[places.keys()[place]]
		entries = EventCatalog.find(EventCatalog.Area.ALL, "", places.keys()[place])
	else:
		entries = EventCatalog.find((choice - 1) as EventCatalog.Area)
	var scenes := EventCatalog.fight_scene_names()
	var rows: Array = entries.map(func(entry: EventCatalog.Entry) -> Array:
		return [entry.id, entry.title, entry.places_text(), entry.checks_text(), entry.fights_text(scenes), entry.trigger])
	var chosen := await Ui.table("Ereignis starten: %s%s" % [title, " (Startbedingungen überspringen)" if force else ""],
		["Kennung", "Titel", "Startorte", "Proben", "Kämpfe", "Auslöser"], rows, [], search)
	if chosen >= 0:
		_run_event(entries[chosen], force)


func _run_event(entry: EventCatalog.Entry, force := false) -> void:
	_hide_console()
	var party := GameState.active()
	var runner := EventRunner.new(load(entry.path), entry.id, party.members[0] if party.has_members() else null)
	runner.force_start = force
	var result := await runner.run()
	console.print_line("Ereignis %s: %s" % [entry.id, result])
	for line in runner.notes:
		console.print_line("  " + line)


func _refresh_screen() -> void:
	var screen := _character_screen()
	if screen != null and screen.visible:
		screen._refresh()
