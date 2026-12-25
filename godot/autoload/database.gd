extends Node
## Autoload `Database`: Referenzdaten nach Nummer bzw. Name (`docs/GODOT_FAHRPLAN.md` 2.2,
## G1.1). Die Ressourcen erzeugen `tools/items.py`, `tools/referenz_godot.py`, `tools/spells_godot.py` und die
## Kampf-Pipeline.
##
## **Geladen wird beim Programmstart** (`preload_all`, G18.3, Code-Durchsicht L1): alle Gegenstände, Sprüche (Helden
## und Monster), Talente, Klassen, Magierschulen, Gebäude und die Zauberbeschreibungen, dazu das Merkerverzeichnis und
## die Editor-Dateien. Gemessen am 14.11.2026: `_ready` zusammen rund 0,7 s, davon die Referenzdaten rund 0,2 s
## (Gegenstände den größten Teil) und Merkerverzeichnis und Editor-Dateien wie bisher rund 0,5 s; danach sind
## alle Abfragen Dictionary-Zugriffe und laden nichts mehr nach. **Gegnerarten und Kampfszenen** stehen nur als
## Verzeichnis Nummer → Pfad bereit: jede Gegnerart bringt ihre Kampffigur mit allen Animationen mit (alle 122 zusammen
## 3,2 s und viel Speicher); geladen werden sie nach dem Start im Hintergrund (`FightPreloader`) oder beim Kampfbeginn.
##
## Nicht hier, weil anders abgebildet:
## - Kaempfe und Schlachtfelder sind Szenen (`combat/fights/dsa/`), Gegnerarten `Enemy`-Ressourcen
##   in `assets/nlt/fight/enemies/`, Sprueche `Spell`-Ressourcen in `assets/nlt/spells/`.
## - Originaltexte liefert `NltTexts` (core/) ueber `text_ref` (Datei + Nummer), wie der
##   Ereigniseditor sie speichert.
## - Die Werte der Merker stehen im Spielstand (`GameState.world`); hier nur ihr Katalog.

## Ordner der Daten: `GameContent.active()` (G18.9; vorher Konstanten hier)
const BUILDING_KINDS: PackedStringArray = ["shop", "inn", "tavern", "healer", "smith", "temple", "brothel", "depot"]
## Eigene Beschreibungen der Heldensprüche (Tooltips im Kampf und im Inventar)
const SPELL_TEXTS_PATH := "res://data/texts/spell_descriptions.json"
## Truhen der Dungeons (CHEST.DAT, `tools/truhen_godot.py`)
## Gegenstand 352 „Dukaten“ ist nur die Waehrung (Fuellbytes in ITEMS.DAT), kein echter Gegenstand
const MONEY_ITEM := 352

var _items := {}             # Nummer -> Item
var _talents := {}           # Name -> Talent
var _talents_by_index := {}  # Engine-Index -> Talent
var _hero_classes := {}      # Hero.HeroClass -> HeroClassData
var _spells := {}            # Name -> Spell (Heldensprüche)
var _spell_numbers := {}     # Nummer -> Spell (Heldensprüche)
var _monster_spells := {}    # Nummer -> Spell (Monstersprüche)
var _spell_descriptions := {}  # Nummer (Text) -> {"text": …}
var _hailstorm: Spell          # A99: Hagelschlag an Stelle des Mutabili (`Hailstorm`)
var _magic_schools := {}     # Index -> MagicSchoolData
var _buildings := {}         # Art -> {Nummer: BuildingData}
var _enemy_paths := {}       # Monsternummer -> Pfad der Gegnerart
var _fight_paths := {}       # Kampfnummer -> Pfad der Kampfszene
var _flags: FlagCatalog = null
var _loaded := false


## Beim Programmstart einmal laden, was sonst mitten im Spiel nachgeladen würde und es anhalten ließ: die
## Referenzdaten (`preload_all`), das Merkerverzeichnis (flags.json) und alle Ereignis- und Gesprächsdateien
## (`EventCatalog.files`, festgehalten). Ohne Threads: der Lader der Editor-Dateien ist GDScript, im Hintergrund
## verklemmte er sich mit dem Hauptthread.
func _ready() -> void:
	# Ohne Originaldaten (Bildschirm „Originaldaten einrichten“): nichts laden – die eigenen Gegenstände verweisen auf
	# Icons aus `assets/nlt/`; nach der Einrichtung startet das Spiel ohnehin neu
	if not NltPack.available():
		return
	var start := Time.get_ticks_usec()
	preload_all()
	flags()
	EventCatalog.files()
	Settings.language_changed.connect(func(_code: String) -> void:
		EventCatalog.reload_dialogs()
		LocalizedTextures.apply())
	LocalizedTextures.apply()
	print_verbose("Database: Referenzdaten und Editor-Dateien in %.0f ms" % ((Time.get_ticks_usec() - start) / 1000.0))


## Alle Referenzdaten laden und festhalten (siehe Kopf); ein zweiter Aufruf tut nichts. Jede Abfrage ruft es auf, falls
## ein anderes Autoload (z. B. `GameState`) schon vor `_ready` nach Daten fragt.
func preload_all() -> void:
	if _loaded:
		return
	_loaded = true
	var content := GameContent.active()
	for dir in [content.items_dir, content.own_items_dir]:
		if dir.is_empty():
			continue
		for path in ResFiles.paths(dir, "tres"):
			_items[path.get_file().left(3).to_int()] = load(path)
	for path in ResFiles.paths(content.hero_spells_dir, "tres"):
		var entry: Spell = load(path)
		_spells[entry.spell_name] = entry
		_spell_numbers[entry.number] = entry
	for path in ResFiles.paths(content.monster_spells_dir, "tres"):
		var entry: Spell = load(path)
		_monster_spells[entry.number] = entry
	for path in ResFiles.paths(content.talents_dir, "tres"):
		var entry := load(path) as Talent
		_talents[entry.talent_name] = entry
		_talents_by_index[entry.engine_index] = entry
	for path in ResFiles.paths(content.hero_classes_dir, "tres"):
		var data := load(path) as HeroClassData
		_hero_classes[data.hero_class] = data
	for path in ResFiles.paths(content.magic_schools_dir, "tres"):
		var data := load(path) as MagicSchoolData
		_magic_schools[data.index] = data
	for kind in BUILDING_KINDS:
		var buildings := {}
		for path in ResFiles.paths(content.buildings_dir + kind, "tres"):
			if path.get_file().left(3).is_valid_int():
				buildings[int(path.get_file().left(3))] = load(path)
		_buildings[kind] = buildings
	for dir in [content.enemies_dir, content.own_enemies_dir]:
		if dir.is_empty():
			continue
		for path in ResFiles.paths(dir, "tres"):
			_enemy_paths[path.get_file().get_slice("_", 0).to_int()] = path
	for path in ResFiles.paths(content.fights_dir, "tscn"):
		if path.get_file().begins_with("fight_"):
			_fight_paths[path.get_file().get_slice("_", 1).to_int()] = path
	if FileAccess.file_exists(SPELL_TEXTS_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPELL_TEXTS_PATH))
		_spell_descriptions = data if data is Dictionary else {}


## Gegenstand `index` aus `ITEMS.DAT`; null, wenn es ihn nicht gibt. Die Ressource ist geteilt:
## Wer sie veraendert (Bruch, Waffengift, Fuellstand), braucht ein eigenes Exemplar
## (`duplicate()`).
func item(index: int) -> Item:
	preload_all()
	return _items.get(index)


## So viele Gegenstandsnummern gibt es (0 bis item_count() - 1)
func item_count() -> int:
	preload_all()
	return (_items.keys().max() + 1) if not _items.is_empty() else 0


## Heldenspruch nach Namen (Schluessel von `Hero.spells`), null wenn unbekannt
func spell(spell_name: String) -> Spell:
	preload_all()
	return _rule_spell(_spells.get(spell_name))


## Heldenspruch nach Nummer (1-85), null wenn unbekannt
func spell_by_number(number: int) -> Spell:
	preload_all()
	return _rule_spell(_spell_numbers.get(number))


## Alle Heldensprüche nach Nummer
func spells() -> Array[Spell]:
	preload_all()
	var result: Array[Spell] = []
	for number in range(1, _spell_numbers.size() + 1):
		if _spell_numbers.has(number):
			result.append(_rule_spell(_spell_numbers[number]))
	return result


## Heldensprüche als Nummer → Spell (der Kampf greift über die Nummer zu)
func hero_spells_by_number() -> Dictionary:
	preload_all()
	if not Hailstorm.active():
		return _spell_numbers
	var result := _spell_numbers.duplicate()
	result[Hailstorm.NUMBER] = _rule_spell(_spell_numbers.get(Hailstorm.NUMBER))
	return result


## A99 modern: der Hagelschlag an Stelle des Mutabili (`Hailstorm`), sonst der Spruch der Referenzdaten
func _rule_spell(entry: Spell) -> Spell:
	if entry == null or entry.number != Hailstorm.NUMBER or not Hailstorm.active():
		return entry
	if _hailstorm == null:
		_hailstorm = Hailstorm.make(entry)
	return _hailstorm


## Monstersprüche als Nummer → Spell (KAMPF.md 14.5)
func monster_spells() -> Dictionary:
	preload_all()
	return _monster_spells


## Eigene Beschreibung eines Heldenspruchs (Tooltip), "" wenn es keine gibt
func spell_description(number: int) -> String:
	preload_all()
	if number == Hailstorm.NUMBER and Hailstorm.active():
		return I18n.t(Hailstorm.TEXT_DESCRIPTION)
	var entry: Variant = _spell_descriptions.get(str(number))
	if not entry is Dictionary:
		return ""
	# Blitz mit Zauberprobe (A101 modern): Text ohne „gelingt immer“
	if entry.has("text_probe") and not Settings.rules.lightning_no_probe:
		return I18n.t(str(entry.text_probe))
	# Weitere Anwendungen (A97 modern): Transversalis und Magischer Raub im Kampf, Claudibus im Lager
	# (Brenne toter Stoff braucht dazu die Fässer der neuen Dekorationen, A122)
	if entry.has("text_fight") and not Settings.rules.no_extra_probes \
			and not (number == CombatMagicDSA2.BURN and Settings.rules.no_new_decorations):
		return I18n.t(str(entry.text_fight))
	# Geister bannen wirkt im Kampf (A121 modern)
	if entry.has("text_ghost") and not Settings.rules.no_new_monsters:
		return I18n.t(str(entry.text_ghost))
	# Große Verwirrung mit AT/PA −4 (A118 modern)
	if entry.has("text_strong") and not Settings.rules.confusion_minus_two:
		return I18n.t(str(entry.text_strong))
	return I18n.t(str(entry.get("text", "")))


## Magierschule nach `Hero.magic_school` (0-8)
func magic_school(index: int) -> MagicSchoolData:
	preload_all()
	return _magic_schools.get(index)


## Merkerkatalog (G1.4): Art und Bereich aller Merker und Zähler der Ereignisse
func flags() -> FlagCatalog:
	if _flags == null:
		_flags = FlagCatalog.load_file()
	return _flags


## Talent nach Namen (Schluessel von `Hero.skills`)
func talent(talent_name: String) -> Talent:
	preload_all()
	return _talents.get(talent_name)


## Talent nach seiner Nummer im Original (`Talent.engine_index`, Reihenfolge in `CHR_GAM.md`)
func talent_by_index(engine_index: int) -> Talent:
	preload_all()
	return _talents_by_index.get(engine_index)


## Alle Talente einer Gruppe in Engine-Reihenfolge
func talents(category: Talent.Category) -> Array[Talent]:
	preload_all()
	var result: Array[Talent] = []
	for entry: Talent in _talents.values():
		if entry.category == category:
			result.append(entry)
	result.sort_custom(func(a: Talent, b: Talent) -> bool: return a.engine_index < b.engine_index)
	return result


func hero_class(id: Hero.HeroClass) -> HeroClassData:
	preload_all()
	return _hero_classes.get(id)


## Gebaeudedatensatz: `kind` ist "shop", "inn", "tavern", "healer", "smith", "temple", "brothel" oder "depot",
## `index` die Nummer in der DAT-Datei (Dateiname `NNN - Name (Stadt).tres`, `tools/referenz_godot.py`)
func building(kind: String, index: int) -> BuildingData:
	preload_all()
	return _buildings.get(kind, {}).get(index)


## Gegnerart zur Nummer in MONSTER.DAT (`enemies/NNN_<figur>.tres`); null, wenn es sie nicht gibt. Lädt beim ersten
## Zugriff (siehe Kopf), danach hält Godot sie, solange sie gebraucht wird.
func enemy(monster: int) -> Enemy:
	preload_all()
	var path: String = _enemy_paths.get(monster, "")
	return load(path) as Enemy if not path.is_empty() else null


## Pfade aller Gegnerarten (für `FightPreloader`)
func enemy_paths() -> Array:
	preload_all()
	return _enemy_paths.values()


## Pfad der Kampfszene `number`, "" wenn es sie nicht gibt
func fight_scene_path(number: int) -> String:
	preload_all()
	return _fight_paths.get(number, "")


## Kampfnummer → Pfad aller Kampfszenen
func fight_scene_paths() -> Dictionary:
	preload_all()
	return _fight_paths
