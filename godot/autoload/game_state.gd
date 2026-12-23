extends Node
## Autoload `GameState` - der laufende Spielstand.
##
## Haelt alles, was ueber einen Szenenwechsel hinweg bestehen bleibt:
## die sechs Heldengruppen, den aktuellen Gast-NPC und den Weltzustand (`world`: Merker,
## Götterstimmung). Die Spielzeit fuehrt die Uhr im
## Autoload `World` (`World.clock`).
## Szenen fragen hier nach, statt Daten untereinander durchzureichen.
##
## ## Verhaeltnis zum Original-Spielstand (`.GAM`)
##
## `START.GAM` enthaelt deutlich mehr als das hier (vollstaendige
## Zerlegung in `docs/formate/CHR_GAM.md`):
##
## | Block | Inhalt | hier abgebildet |
## |---|---|---|
## | `DESC` | Name des Spielstands | ja -> `info` des Spielstands (`SaveSerializer`) |
## | 7x `CHAR` | Heldenblaetter | ja -> `Hero` |
## | 6x `PART` | die sechs Heldengruppen | ja -> `Party` (Ort, Feld, Blick, Kasse, Reiselage) |
## | `TIME` | Spieluhr und aventurisches Datum | ja -> `World.clock` |
## | `XDIA` | Gespraechszustand (Themen, Aerger-Zaehler) | ja -> `world` (`WorldState`) |
## | `GLOB`, `RUNV`, `MONS`, `PLAY`, `LOCS` | Spielmerker | Merker mit sprechendem Namen -> `world` (`WorldState`, Katalog `Database.flags()`) |
## | `AMAP` | ein Wort, Vermutung aktuelle Automap | nein (die Automap steht je Ort in `locations`) |
## | `TEMP` | Kopien der Arbeitsdateien (Tagebuch, Heldenpool, aufgedeckte Automap ...) | ja -> `world.diary`, `hero_pool`, `locations` |
##
## Welche Merker in welchem Block stehen: `docs/regeln/SPEICHERN_LADEN.md`
## und `tools/daten/spielstand.json`.
##
## Die Merker stehen nicht als Speicherabbild im Spielstand, sondern einzeln mit sprechendem Namen
## (`binge3_air_counter`).

## So viele Gruppen fuehrt auch das Original.
const GROUP_COUNT := 6

## Die vorgefertigte Startgruppe (G13.1, „Neues Spiel → Vorgefertigte Gruppe“): die sechs
## Die Startgruppe von `fill_demo_group()` steht in `GameContent.start_heroes` (G18.9): für Sternenschweif die
## Helden aus `START.GAM`, bewusst nicht die sechs `.CHR`-Helden (Arbosch usw.) - deren Inventarbereich ist in den
## Originaldateien komplett leer, nur die `START.GAM`-Party hat echte Ausrüstung (`docs/formate/CHR_GAM.md`
## Abschnitt „Inventar“).

## Eine Gruppe hat Mitglieder bekommen oder verloren.
signal groups_changed
## Der Spieler steuert jetzt eine andere Gruppe.
signal active_group_changed(index: int)
## Ein Held ist gestorben, bewusstlos geworden o. ae.
@warning_ignore("unused_signal")
signal hero_state_changed(hero: Hero)
## Die sechs Heldengruppen. Index 0 ist die Gruppe, mit der ein neues
## Spiel beginnt; `Hero.group` zaehlt dagegen ab 1 (so wie im Original),
## also `group == index + 1`.
var groups: Array[Party] = []

## Welche Gruppe der Spieler gerade steuert.
var active_group: int = 0

## Ein zeitweilig mitreisender Nicht-Spieler-Charakter. Das Original
## haelt dafuer einen siebten `CHAR`-Block bereit (im Startspielstand
## leer) und unterscheidet den Gast am Feld `npc_id` != 0.
var guest: Hero = null

## Weltzustand: Merker der Ereignisse, Götterstimmung, Gespräche, Tagebuch (G1.4). Bleibt dasselbe
## Objekt, ein neues Spiel leert es nur (`WorldState.clear`), damit Verbindungen an `flag_changed`
## halten.
var world := WorldState.new()
## Helden, die in keiner Gruppe sind und in einem Tempel warten (Original `CHARS2.DAT`, `Hero.temple`):
## Die Tempel nehmen sie auf und entlassen sie hierher (`TempleService`, G7.3)
var hero_pool: Array[Hero] = []
## Anfänger oder Fortgeschrittene (Original Block PLAY, bei Spielbeginn gewählt)
enum GameMode { BEGINNER, ADVANCED }
var game_mode := GameMode.ADVANCED
## Schwierigkeitsgrad (G13.1d): bei Spielbeginn gewählt, jederzeit änderbar; „Mittel“ ist das Original
var difficulty := Difficulty.of(Difficulty.Level.NORMAL)
## Zustand der besuchten Orte, Kartenname → `LocationState` (`location`)
var locations: Dictionary[String, LocationState] = {}
## Das aktive Regelwerk (Proben, Steigerung, Preise, Kampfformeln, Bedürfnisse …); die Spiellogik fragt nur
## hier, damit sich DSA2 durch ein anderes Regelwerk ersetzen lässt (`Ruleset`). Welches, sagt der Inhalt des Spiels
## (`GameContent.ruleset_id`, S3)
var rules: Ruleset = ruleset_for(GameContent.active().ruleset_id)


## Das Regelwerk zu einer Kennung (`Ruleset.id`); bisher nur DSA2
static func ruleset_for(ruleset_id: StringName) -> Ruleset:
	match ruleset_id:
		&"dsa2":
			return RulesetDSA2.new()
	push_error("Unbekanntes Regelwerk %s, nehme DSA2" % ruleset_id)
	return RulesetDSA2.new()


func _ready() -> void:
	if groups.is_empty():
		new_game()


## Legt sechs leere Gruppen an und verwirft alles Bisherige.
func new_game() -> void:
	groups.clear()
	for i in GROUP_COUNT:
		groups.append(Party.new())
	active_group = 0
	guest = null
	hero_pool.clear()
	game_mode = GameMode.ADVANCED
	difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	locations.clear()
	world.clear()
	groups_changed.emit()


## Zustand des Orts `map` (Kartenname); beim ersten Besuch leer angelegt
func location(map: String) -> LocationState:
	if not locations.has(map):
		locations[map] = LocationState.new()
	return locations[map]


## Name des Gottes `number` (1-14)
func god_name(number: int) -> String:
	return NltTexts.text("GLOBLTXT", GameContent.active().god_names_first + number)


## Die Gruppe, die der Spieler gerade steuert.
func active() -> Party:
	return groups[active_group]


func switch_group(index: int) -> void:
	if index < 0 or index >= GROUP_COUNT or index == active_group:
		return
	active_group = index
	active_group_changed.emit(index)


## Alle Helden aus allen Gruppen, der Gast eingeschlossen.
func all_heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	for group in groups:
		for hero in group.members:
			if hero != null:
				result.append(hero)
	if guest != null:
		result.append(guest)
	return result


## Die Helden der aktiven Gruppe und, wenn er ihr angehört, ihr Gast-NPC (im Original der 7. Zeiger der Gruppe);
## so zählen Ereignisse, Proben und Bedürfnisse den Begleiter mit
func active_heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in active().members:
		if hero != null:
			result.append(hero)
	if guest != null and (guest.group == 0 or guest.group == active_group + 1):
		result.append(guest)
	return result


## Die Gast-NPCs nach `Hero.npc_id` und der Tagebuchtext ihres Beitritts stehen in `GameContent` (`npc_files`,
## `npc_diary`, G18.9); für Sternenschweif die acht mit GLOBLTXT-Texten: Thurazz,
## Ingramosch, Praiodan (der Krieger der Orkhöhle), Helen, Agdan (die verwandelte Sumpfrantze), Antharon, die
## Söldnerin Korima, der Vinsalter


## Der NPC `npc_id` (1–8) schließt sich der aktiven Gruppe an: ein frisches Exemplar aus den Originaldaten wird
## der Gast, das Tagebuch hält es fest. Liefert den Gast, null ohne exportierte NPCs. Ein bisheriger Gast wird hier
## nur überschrieben – den Abschied wie im Original macht `EventHeroes.join_companion`.
func join_npc(npc_id: int) -> Hero:
	var content := GameContent.active()
	if npc_id < 1 or npc_id >= content.npc_files.size() \
			or not ResourceLoader.exists(content.npc_dir.path_join(content.npc_files[npc_id] + ".tres")):
		return null
	var npc := load_hero(content.npc_dir.path_join(content.npc_files[npc_id] + ".tres"))
	if npc == null:
		return null
	npc.npc_id = npc_id
	# A45 (Forum B-54): drei NPC-Dateien tragen eine MR, die nicht zur Formel passt (Korima, Thurazz, Vinsalter);
	# modern rechnet der Port sie beim Beitritt neu
	if not Settings.rules.npc_mr_from_file:
		rules.advancement.update_magic_resistance(npc)
	npc.group = active_group + 1
	npc.group_position = 7
	npc.update_power_belt()
	guest = npc
	world.add_diary(NltTexts.plain(NltTexts.text("GLOBLTXT", content.npc_diary[npc_id])))
	groups_changed.emit()
	return npc


## Der Gast verlässt die Gruppe
func leave_npc() -> void:
	if guest != null:
		guest = null
		groups_changed.emit()


func hero_by_name(wanted_name: String) -> Hero:
	for hero in all_heroes():
		if hero.character_name == wanted_name:
			return hero
	return null


## Nimmt einen Helden in eine Gruppe auf und pflegt `group` und
## `group_position` gleich mit; sein Geld geht in die Gruppenkasse (`Ruleset.trade`). Gibt false
## zurueck, wenn die Gruppe bereits voll ist.
func add_hero(hero: Hero, group_index: int) -> bool:
	if group_index < 0 or group_index >= GROUP_COUNT:
		return false
	var target := groups[group_index]
	if target.is_full():
		return false
	remove_hero(hero)
	rules.trade.join(target, hero)
	hero.update_power_belt()
	target.members.append(hero)
	hero.group = group_index + 1
	target.renumber_positions()
	# Der Packesel einer Gruppe, aus der gerade der Letzte gegangen ist, geht mit (A127)
	for group in groups:
		if group != target and group.donkey != null and target.donkey == null and not group.has_members():
			target.donkey = group.donkey
			group.donkey = null
	groups_changed.emit()
	return true


## Nimmt einen Helden aus seiner Gruppe heraus; er nimmt seinen Anteil an der Kasse mit. Ohne
## Wirkung, wenn er in keiner steht.
func remove_hero(hero: Hero) -> void:
	var changed := false
	for group in groups:
		if group.members.has(hero):
			rules.trade.leave(group, hero)
			group.members.erase(hero)
			group.renumber_positions()
			changed = true
	if changed:
		hero.group = 0
		hero.group_position = 0
		groups_changed.emit()


## Verschiebt einen Helden von seiner jetzigen in eine andere Gruppe -
## der uebliche Weg, eine Reisegesellschaft aufzuteilen.
func move_hero(hero: Hero, target_index: int) -> bool:
	return add_hero(hero, target_index)


## Index der ersten leeren Gruppe, −1 bei sechs belegten
func free_group() -> int:
	for i in groups.size():
		if not groups[i].has_members() and (guest == null or guest.group != i + 1):
			return i
	return -1


## Indizes der Gruppen mit Helden
func used_groups() -> Array[int]:
	var result: Array[int] = []
	for i in groups.size():
		if groups[i].has_members():
			result.append(i)
	return result


## Die Helden `heroes` bilden eine eigene Gruppe (Dialog): Die neue Gruppe ist
## eine Kopie der bisherigen (Ort, Feld, Blick, Gebäude, Lage auf der Reise), aber leer und ohne Kasse; jeder Held
## nimmt seinen Anteil an der Kasse mit. Der Gast bleibt, außer `with_guest`. Die aktive Gruppe bleibt dieselbe.
## Liefert den Index der neuen Gruppe, −1, wenn alle sechs belegt sind oder niemand in der alten bliebe.
func split_off(heroes: Array[Hero], with_guest := false) -> int:
	if heroes.is_empty() or heroes[0].group < 1:
		return -1
	var source := groups[heroes[0].group - 1]
	if source.members.all(func(member: Hero) -> bool: return member in heroes):
		return -1
	var index := free_group()
	if index < 0:
		return -1
	if guest != null and guest.group == 0:
		guest.group = active_group + 1
	var target := groups[index]
	target.copy_place(source)
	target.money_heller = 0
	for hero in heroes:
		add_hero(hero, index)
	if with_guest and guest != null and guest.group == groups.find(source) + 1:
		guest.group = index + 1
	groups_changed.emit()
	return index


## Einen Helden innerhalb seiner Gruppe an Platz `index` (0-5) setzen; die anderen rücken nach
## (Portraits ziehen, `Hud`). Ein Index hinter dem letzten setzt ihn ans Ende.
func move_within_group(hero: Hero, index: int) -> void:
	for group in groups:
		if group.members.has(hero):
			group.members.erase(hero)
			group.members.insert(clampi(index, 0, group.members.size()), hero)
			group.renumber_positions()
			groups_changed.emit()
			return


## Platz im Heldenpool für Helden, die vorübergehend weg sind (Geiseln der Ordensburg: das Original legt sie mit 99 ab)
const AWAY_PLACE := 99


## Die Helden, die im Tempel `temple` warten (`temple_hero_list` O1FB6_54B43)
func pool_heroes(temple: int) -> Array[Hero]:
	var result: Array[Hero] = []
	result.assign(hero_pool.filter(func(hero: Hero) -> bool: return hero.temple == temple))
	return result


## Einen wartenden Helden in die Gruppe `group_index` holen; false, wenn sie voll ist
func admit_hero(hero: Hero, group_index: int) -> bool:
	rules.creation.give_starting_gear(hero)
	if not add_hero(hero, group_index):
		return false
	hero_pool.erase(hero)
	hero.temple = 0
	return true


## Einen Helden aus seiner Gruppe entlassen; er wartet dann im Tempel `temple`
func dismiss_hero(hero: Hero, temple: int) -> void:
	remove_hero(hero)
	hero.temple = temple
	if not hero_pool.has(hero):
		hero_pool.append(hero)


## Einen wartenden Helden endgültig löschen
func delete_hero(hero: Hero) -> void:
	hero_pool.erase(hero)


## Laedt einen Helden aus einer `.tres`-Datei und gibt immer eine eigene
## Kopie zurueck. `load()` liefert bei Ressourcen ein gemeinsam genutztes
## Exemplar - ohne `duplicate(true)` teilten sich zwei Helden desselben
## Vorlage-Charakters ihre Lebensenergie.
func load_hero(path: String) -> Hero:
	var template := load(path) as Hero
	if template == null:
		push_error("GameState: '%s' ist kein Held." % path)
		return null
	var hero := template.duplicate(true) as Hero
	_share_game_resources(template, hero)
	hero.update_movement_points()
	return hero


## `duplicate(true)` kopiert auch Portraits, Kampffigur und Gegenstände. Die bleiben aber geteilte
## Ressourcen des Spiels (ein eigenes Gegenstandsexemplar entsteht erst, wenn sich sein Zustand
## ändert, G1.2); so stehen sie im Spielstand als Pfad (`SaveCodec`).
static func _share_game_resources(template: Resource, copy: Resource) -> void:
	for property in template.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE == 0:
			continue
		var value: Variant = template.get(property.name)
		if _is_game_resource(value):
			copy.set(property.name, value)
		elif value is Dictionary:
			var target: Dictionary = copy.get(property.name)
			for key: Variant in value:
				if _is_game_resource(value[key]):
					target[key] = value[key]
		elif value is Array:
			var target: Array = copy.get(property.name)
			for i in value.size():
				if _is_game_resource(value[i]):
					target[i] = value[i]


static func _is_game_resource(value: Variant) -> bool:
	if not value is Resource:
		return false
	var path: String = value.resource_path
	return path.begins_with("res://") and not path.contains("::")


## Fuellt Gruppe 1 mit der vorgefertigten Startgruppe, falls sie leer ist. Aufrufer (G18.4): „Neues Spiel“
## (`NewGameFlow`), der Start ohne Titel (`main.gd`), der Kampfbildschirm als eigene Szene und die Pruefszenen.
func fill_demo_group() -> void:
	if not active().members.is_empty():
		return
	# Die Helden aus START.GAM tragen jeder eine Kopie der Gruppenkasse (13100 Heller); die Kasse
	# bekommt sie einmal, nicht sechsmal
	var purse := -1
	var content := GameContent.active()
	for file in content.start_hero_files():
		var hero := load_hero(content.start_heroes_dir.path_join(file + ".tres"))
		if hero != null:
			purse = maxi(purse, hero.money_heller)
			hero.money_heller = 0
			add_hero(hero, 0)
	active().money_heller = maxi(purse, 0)
	world.start_heroes_placed = true


## Tempel, in dem die vorgefertigten Helden zu Spielbeginn warten (Peraine-Tempel in Kvirasim)
const START_HEROES_TEMPLE := 1


## Die vorgefertigten Helden warten wie im Original im Peraine-Tempel von Kvirasim, wenn das Spiel mit einer eigenen Gruppe
## beginnt (F101). Einmal je Spiel, beim ersten Tempelbesuch (`TempleService.entered`), damit auch ältere Spielstände sie
## bekommen; wer dem Namen nach schon dabei ist, kommt nicht doppelt. Jeder bringt seinen Anteil an der Startkasse mit.
func fill_temple_pool() -> void:
	if world.start_heroes_placed:
		return
	world.start_heroes_placed = true
	var known := {}
	for hero in hero_pool:
		known[hero.character_name.to_lower()] = true
	for group in groups:
		for hero in group.members:
			known[hero.character_name.to_lower()] = true
	var content := GameContent.active()
	var files := content.start_hero_files()
	for file in files:
		var hero := load_hero(content.start_heroes_dir.path_join(file + ".tres"))
		if hero == null or known.has(hero.character_name.to_lower()):
			continue
		@warning_ignore("integer_division")
		hero.money_heller /= files.size()   # jede Datei trägt die ganze Kasse
		hero.group = 0
		hero.group_position = 0
		hero.temple = START_HEROES_TEMPLE
		hero_pool.append(hero)


## Was ein Held an Geld hat: in einer Gruppe deren Kasse, ein NPC und wer allein ist, sein eigenes
func money_of(hero: Hero) -> int:
	if hero.npc_id == 0 and hero.group >= 1 and hero.group <= groups.size():
		return groups[hero.group - 1].money_heller
	return hero.money_heller


## Die Gruppe eines Helden (fuer die Ansteckung); der Gast reist mit der aktiven Gruppe
func group_of(hero: Hero) -> Array[Hero]:
	if hero.group >= 1 and hero.group <= groups.size():
		return groups[hero.group - 1].members
	return active().members
