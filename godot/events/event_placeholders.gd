class_name EventPlaceholders
extends RefCounted
## Platzhalter in Texten des Ereignisläufers (README „Datenweitergabe und Platzhalter“), Resolver für
## `NltTexts.expand`: `{hero:knoten}` mit Pronomen (`{hero:knoten:er}`, groß am Satzanfang `Er`),
## `{heroes:knoten}` (Aufzählung, auch `random_1.hit`), `{item:knoten}`, `{companion:id}`,
## `{count:knoten}`, `{value:knoten}`, `{calc:formel}`, `{money:formel}`, `{money}`,
## `{sex:knoten:A|B}`, `{plural:knoten:einzahl|mehrzahl}` (Teile dürfen `DATEI.LTX#n` sein),
## `{god:knoten}`, `{weapon:knoten}`, `{npc_first}`, `{holder:gegenstand}`, Zähler (`{tmp_market_town}`),
## `{orc_loot}` (was die Orks vor Lowangen nähmen, je Held eine Zeile).
## Was der Lauf (noch) nicht kennt, bleibt als `{…}` stehen und steht in den Notizen.

## Pronomen: männliche Form (wie im Editor) → weibliche; dazu die englischen für Übersetzungen der eigenen Texte
## (`{hero:knoten:he}`, G17, docs/LOKALISIERUNG.md §3)
const FEMININE := NltTexts.FEMININE

static var _ltx_ref := RegEx.create_from_string("^[A-Z0-9_]+\\.(LTX|TLK)#\\d+$")

var _runner: EventRunner


func _init(runner: EventRunner) -> void:
	_runner = runner


## `func(name, argument) -> String` für `NltTexts.expand`
func resolve(placeholder: String, argument: String) -> String:
	var parts := argument.split(":")
	var key := parts[0] if not parts.is_empty() else ""
	match placeholder:
		"hero":
			if _runner.hero_of(key) == null:
				return _unknown(placeholder, argument)
			return _hero_text(_runner.hero_of(key), parts[1] if parts.size() > 1 else "", "{hero:%s}" % argument)
		"away":
			return GameState.world.away_heroes.get(StringName(key), _unknown(placeholder, argument))
		"identify_result":
			return _runner.identify_result
		"companion":
			return _hero_text(EventHeroes.companion(key), parts[1] if parts.size() > 1 else "", "{companion:%s}" % argument)
		"heroes":
			return _list(_runner.hero_lists.get(key, []).map(func(hero: Hero) -> String: return hero.character_name))
		"item":
			var item: Item = _runner.items.get(key)
			return item.item_name if item != null else _unknown(placeholder, argument)
		"count":
			return str(_runner.counts.get(key, 0))
		"value":
			return str(_runner.values.get(key, 0))
		"calc":
			return str(EventFormula.evaluate(_runner, argument))
		"money":
			var heller := GameState.active().money_heller if argument.is_empty() else EventFormula.evaluate(_runner, argument)
			return GameState.rules.trade.money_text(heller)
		"sex":
			var hero := _runner.hero_of(key)
			var choices := argument.substr(key.length() + 1).split("|")
			return _part(choices[1] if hero != null and hero.uses_female_forms() and choices.size() > 1 else choices[0])
		"plural":
			var choices := argument.substr(key.length() + 1).split("|")
			return _part(choices[1] if _runner.counts.get(key, 1) != 1 and choices.size() > 1 else choices[0])
		"god":
			var hero := _runner.hero_of(key)
			return GameState.god_name(int(hero.deity)) if hero != null else _unknown(placeholder, argument)
		"weapon":
			var hero := _runner.hero_of(key)
			var weapon := hero.item_at(Hero.HANDS[0]) if hero != null else null
			return weapon.item_name if weapon != null else _unknown(placeholder, argument)
		"orc_loot":
			var list := EventItems.matching_list(_runner.available_heroes(), EventItems.ORC_LOOT)
			return list if not list.is_empty() else I18n.t("nichts")
		"npc_first":
			for hero in GameState.active_heroes():
				if hero.npc_id != 0:
					return _hero_text(hero, key, "{npc_first}")
			return _unknown(placeholder, argument)
		"hook_holder", "pit_hero", "unfit_hero":
			var hero := EventGroups.placeholder_hero(placeholder)
			return _hero_text(hero, key, "{%s}" % placeholder) if hero != null else _unknown(placeholder, argument)
		"holder":
			for hero in _runner.available_heroes():
				if hero.has_item(int(key)):
					return _hero_text(hero, parts[1] if parts.size() > 1 else "", "{holder:%s}" % argument)
			return _unknown(placeholder, argument)
	if placeholder.begins_with("tmp_") or Database.flags().has(StringName(placeholder)):
		return str(_runner.counter(placeholder))
	return _unknown(placeholder, argument)


## Name des Helden oder ein Pronomen in seinem Geschlecht
static func _hero_text(hero: Hero, pronoun: String, fallback: String) -> String:
	if hero == null:
		return fallback
	return NltTexts.hero_word(hero.character_name, hero.uses_female_forms(), pronoun)


## Englischer Genitiv (NltTexts.english_genitive)
static func english_genitive(name: String) -> String:
	return NltTexts.english_genitive(name)


## „Alrik“, „Alrik und Jorna“, „Alrik, Jorna und Tjalf“
static func _list(names: Array) -> String:
	if names.size() <= 1:
		return "" if names.is_empty() else names[0]
	return ", ".join(names.slice(0, -1)) + I18n.t(" und ") + names[-1]


## Teil einer Auswahl: ein Originaltext (`DATEI.LTX#n`) oder wörtlich
func _part(part: String) -> String:
	if _ltx_ref.search(part) != null:
		return NltTexts.expand("{text:%s}" % part, resolve)
	return part


func _unknown(placeholder: String, argument: String) -> String:
	_runner.note("Platzhalter {%s%s} nicht auflösbar" % [placeholder, ":" + argument if not argument.is_empty() else ""])
	return "{%s%s}" % [placeholder, ":" + argument if not argument.is_empty() else ""]
