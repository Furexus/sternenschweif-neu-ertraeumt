class_name StateAudit
extends RefCounted
## Invarianten des Spielzustands (G18.2, Code-Durchsicht §7 Stufe 2): Prüfungen, die immer gelten müssen. `check()`
## liefert die Verstöße als Texte (leer = alles in Ordnung) und verändert nichts. `roundtrip()` vergleicht den
## Spielstand vor und nach Speichern und Laden (`SaveSerializer.capture` → `apply` → `capture`); es ersetzt dabei den
## ganzen Zustand durch den geladenen und ist deshalb nur für Prüfläufe gedacht.
##
## Geprüft werden:
## - LE und AE in ihren Grenzen (lebende Helden: 0 ≤ LE ≤ LE max, 0 ≤ AE ≤ AE max),
## - Inventar: Stapel 1 bis `ItemRules.max_stack`; benutzbare Einzelstücke tragen im Stückzahlfeld ihre Anwendungen
##   (auch 0), die übrigen Einzelstücke genau 1; keine Stückzahl ohne Gegenstand,
## - Kasse jeder Gruppe ≥ 0,
## - jeder Held steht genau einmal in einer Gruppe, im Heldenpool oder auf dem Gastplatz,
## - jeder gesetzte Merker steht im Katalog (`Database.flags()`) und ist ≠ 0,
## - die Uhr läuft nur vorwärts (zwischen zwei Aufrufen derselben Instanz).

## Merker, die nicht im Katalog stehen müssen: vorübergehende Zähler der Ereignisse (`tmp_…`)
const FREE_FLAG_PREFIXES: PackedStringArray = ["tmp_"]
## So viele Unterschiede nennt `roundtrip` höchstens
const DIFF_LIMIT := 12

## Uhrzeit beim letzten `check` (Sekunden seit Spielbeginn), −1 = noch keiner
var _last_time := -1


## Im Debug-Modus (`DebugConsole.debug_mode`) und nur im laufenden Spiel: Invarianten prüfen und jeden Verstoß als Warnung melden (nach
## Ereignissen und Moduswechseln, also auch nach jedem Kampf). Ohne Uhr-Prüfung, die braucht eine Folge von Aufrufen.
static func debug_check(where: String) -> void:
	# Nur im laufenden Spiel (Hauptszene); Prüfszenen setzen den Zustand absichtlich unvollständig zurück
	if not DebugConsole.debug_mode or GameState.rules == null or SceneRouter.slot == null:
		return
	for problem in StateAudit.new().check():
		push_warning("StateAudit nach %s: %s" % [where, problem])


## Nach einem bewusst zurückgesetzten Zustand (neues Spiel, Laden, Prüflauf) beginnt die Uhr neu
func restart_clock() -> void:
	_last_time = -1


## Alle Verstöße gegen die Invarianten; leer, wenn alles stimmt
func check() -> PackedStringArray:
	var problems := PackedStringArray()
	_check_heroes(problems)
	_check_groups(problems)
	_check_flags(problems)
	_check_clock(problems)
	return problems


func _check_heroes(problems: PackedStringArray) -> void:
	var max_stack: int = GameState.rules.items.max_stack() if GameState.rules != null else 99
	for hero in _heroes():
		var hero_name := hero.character_name
		if not hero.dead:
			if hero.life < 0 or hero.life > hero.max_life:
				problems.append("%s: LE %d außerhalb 0–%d" % [hero_name, hero.life, hero.max_life])
			if hero.astral_energy < 0 or hero.astral_energy > maxi(hero.max_astral, 0):
				problems.append("%s: AE %d außerhalb 0–%d" % [hero_name, hero.astral_energy, hero.max_astral])
		for pair in [[hero.body, hero.body_counts], [hero.backpack, hero.backpack_counts]]:
			var items: Dictionary = pair[0]
			var counts: Dictionary = pair[1]
			for slot: String in items:
				var item: Item = items[slot]
				if item == null:
					continue
				var count: int = counts.get(slot, 1)
				if item.stackable and count < 1 or count < 0:
					problems.append("%s: %s auf %s mit Stückzahl %d" % [hero_name, item.item_name, slot, count])
				elif not item.stackable and not item.usable and count != 1:
					problems.append("%s: Einzelstück %s auf %s mit Stückzahl %d" % [hero_name, item.item_name, slot, count])
				elif count > max_stack:
					problems.append("%s: Stapel %s auf %s mit %d Stück (höchstens %d)" % [hero_name, item.item_name,
						slot, count, max_stack])
			for slot: String in counts:
				if items.get(slot) == null and int(counts[slot]) != 0:
					problems.append("%s: Stückzahl %d auf dem leeren Platz %s" % [hero_name, counts[slot], slot])


func _check_groups(problems: PackedStringArray) -> void:
	var seen := {}
	for index in GameState.groups.size():
		var group: Party = GameState.groups[index]
		if group.money_heller < 0:
			problems.append("Gruppe %d: Kasse %d H" % [index + 1, group.money_heller])
		for hero in group.members:
			if hero != null:
				seen[hero] = seen.get(hero, 0) + 1
	for hero in GameState.hero_pool:
		if hero != null:
			seen[hero] = seen.get(hero, 0) + 1
	if GameState.guest != null:
		seen[GameState.guest] = seen.get(GameState.guest, 0) + 1
	for hero: Hero in seen:
		if seen[hero] > 1:
			problems.append("%s steht %d-mal in Gruppen, Pool oder Gastplatz" % [hero.character_name, seen[hero]])


func _check_flags(problems: PackedStringArray) -> void:
	var catalog: FlagCatalog = Database.flags()
	var unknown := PackedStringArray()
	for flag_name: StringName in GameState.world.flags:
		var value: int = GameState.world.flags[flag_name]
		if value == 0:
			problems.append("Merker %s steht mit 0 im Weltzustand" % flag_name)
		if catalog != null and not catalog.has(flag_name) \
				and not Array(FREE_FLAG_PREFIXES).any(func(prefix: String) -> bool: return String(flag_name).begins_with(prefix)):
			unknown.append(String(flag_name))
	if not unknown.is_empty():
		problems.append("Merker außerhalb des Katalogs: %s" % ", ".join(unknown))


func _check_clock(problems: PackedStringArray) -> void:
	var now: int = World.clock.elapsed_days * 86400 + World.clock.time_seconds
	if _last_time >= 0 and now < _last_time:
		problems.append("Die Uhr lief rückwärts (%d s → %d s seit Spielbeginn)" % [_last_time, now])
	_last_time = now


func _heroes() -> Array[Hero]:
	var heroes: Array[Hero] = []
	for group in GameState.groups:
		for hero in group.members:
			if hero != null and hero not in heroes:
				heroes.append(hero)
	for hero in GameState.hero_pool + ([GameState.guest] if GameState.guest != null else []):
		if hero != null and hero not in heroes:
			heroes.append(hero)
	return heroes


## Speichern-Laden-Vergleich: Abbild, laden, neues Abbild; liefert die Pfade, die sich unterscheiden (leer = gleich).
## Der Kopf (`info`, mit Uhrzeit des Speicherns) zählt nicht. Danach gilt der geladene Zustand.
static func roundtrip() -> PackedStringArray:
	var before: Dictionary = SaveSerializer.capture()
	SaveSerializer.apply(JSON.parse_string(JSON.stringify(before)))
	var after: Dictionary = SaveSerializer.capture()
	before.erase("info")
	after.erase("info")
	var diffs := PackedStringArray()
	_diff(JSON.parse_string(JSON.stringify(before)), JSON.parse_string(JSON.stringify(after)), "", diffs)
	return diffs


static func _diff(a: Variant, b: Variant, path: String, diffs: PackedStringArray) -> void:
	if diffs.size() >= DIFF_LIMIT:
		return
	if a is Dictionary and b is Dictionary:
		for key in a:
			if not b.has(key):
				diffs.append("%s/%s fehlt nach dem Laden" % [path, key])
			else:
				_diff(a[key], b[key], "%s/%s" % [path, key], diffs)
		for key in b:
			if not a.has(key):
				diffs.append("%s/%s ist nach dem Laden neu" % [path, key])
		return
	if a is Array and b is Array:
		if a.size() != b.size():
			diffs.append("%s: %d statt %d Einträge" % [path, b.size(), a.size()])
			return
		for i in a.size():
			_diff(a[i], b[i], "%s[%d]" % [path, i], diffs)
		return
	if a != b:
		diffs.append("%s: %s statt %s" % [path, str(b).left(60), str(a).left(60)])
