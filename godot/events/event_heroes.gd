class_name EventHeroes
extends RefCounted
## Helden in Ereignissen: Heldenfilter (README „Heldenfilter“: `exclude_ref`, `sex`, `classes`,
## `npc_only`, `exclude_companions`, `no_companions`, `slot_empty`, `has_status`/`lacks_status`,
## `wielding`, `carrying`, `exclude_auto`), Werte für best/worst und Proben (`check`: `attribute`, `skill`, `spell`,
## `combat`, `negative`; `modifier`, `modifier_expr`, `add_mr`, `at_zero`).

## NPC-Begleiter im Ereignisformat → `Hero.npc_id` (`vocab/dsa/party.json`)
const COMPANIONS: PackedStringArray = ["", "thurazz", "ingramosch", "orc_cave_warrior", "helen", "agdan",
	"antharon", "mercenary", "vinsalter"]
## Ausrüstungsplätze im Ereignisformat → Plätze des Helden (`Hero.body`); `body` = irgendeiner am Körper
const SLOTS := {"right_hand": "03_HandRSlot", "left_hand": "11_HandLSlot", "feet": "13_FootSlot",
	"legs": "05_LegsSlot", "head": "00_HeadSlot", "torso": "09_TorsoSlot"}
## Schuss- und Wurfwaffen sind Talentproben (Engine-Index 7, 8; `ChecksDSA2.skill`)
const RANGED := {"at_bows": 7, "at_thrown": 8}
const MELEE: PackedStringArray = ["unarmed", "blunt", "daggers", "swords", "axes", "spears", "two_handed"]


## Abschied eines Begleiters (gemeinsames Ereignis, `ENGINE_FUNKTIONEN.md` „NPC-Abschied“) und sein Grund (`game_npc_farewell_pending`)
const FAREWELL_EVENT := "gemein.NPC-Abschied"
const FAREWELL_FLAG := &"game_npc_farewell_pending"
## Grund 0x63: ein neuer NPC kommt – jeder bisherige geht, Praiodan mit Rückfrage
const FAREWELL_NEW_NPC := 0x63


## NPC `npc_id` aufnehmen wie im Original: Es gibt nur einen Gast-Platz. Ist er besetzt, verabschiedet sich der
## bisherige Begleiter erst über das Abschiedsereignis mit Grund 0x63 (sein Text, Tagebuch; der Krieger der Orkhöhle
## fragt nach); bleibt er (Rückfrage verneint), kommt der neue nicht. `ui`: Fenster des laufenden Ereignisses (null =
## die des Spiels). Liefert den neuen Gast bzw. null.
static func join_companion(npc_id: int, ui: EventUi = null) -> Hero:
	if GameState.guest != null:
		await _run_farewell(ui)
		if GameState.guest != null:
			return null
	return GameState.join_npc(npc_id)


## Die Gruppe schickt ihren Begleiter weg (Lager „NPC entlassen“, Tempel „Held entlassen“): wie im Original über das
## Abschiedsereignis mit Grund 0x63 – sein Abschiedstext und Tagebuch, der Gestaltenwandler fragt nach und saugt beim
## Gehen einen Helden aus. Liefert, ob er gegangen ist (verneinte Rückfrage: er bleibt).
static func dismiss_companion(ui: EventUi = null) -> bool:
	if GameState.guest == null:
		return false
	if EventCatalog.path_of(FAREWELL_EVENT).is_empty():
		GameState.leave_npc()   # ohne Ereignisdateien (Prüfläufe): einfach gehen lassen
	else:
		await _run_farewell(ui)
	return GameState.guest == null


## Das Abschiedsereignis mit Grund 0x63 laufen lassen; direkt gesetzt (nicht über set_flag), damit der Merkerauslöser
## des Abschieds nicht zusätzlich anspringt
static func _run_farewell(ui: EventUi) -> void:
	var path := EventCatalog.path_of(FAREWELL_EVENT)
	if path.is_empty():
		return
	GameState.world.flags[FAREWELL_FLAG] = FAREWELL_NEW_NPC
	var farewell := EventRunner.new(load(path), FAREWELL_EVENT)
	if ui != null:
		farewell.ui = ui
	await farewell.run()
	GameState.world.flags.erase(FAREWELL_FLAG)


## Passt der Held auf den Filter `filter` (Knoten oder Eintrag von `tries`)?
static func matches(runner: EventRunner, hero: Hero, filter: Dictionary) -> bool:
	if filter.get("exclude_ref") is String and runner.hero_of(filter.exclude_ref) == hero:
		return false
	if filter.get("exclude_ref") is Array and (filter.exclude_ref as Array).any(
			func(key: Variant) -> bool: return runner.hero_of(str(key)) == hero):
		return false
	match filter.get("sex", "any"):
		"male":   # divers zählt als Mann und als Frau (G13.1b)
			if not hero.is_male():
				return false
		"female":
			if not hero.is_female():
				return false
	var classes: Array = filter.get("classes", [])
	if not classes.is_empty() and not int(hero.hero_class) in classes:
		return false
	if filter.get("npc_only", false) and hero.npc_id == 0:
		return false
	if filter.get("no_companions", false) and hero.npc_id != 0:
		return false
	if hero.npc_id != 0 and companion_id(hero) in filter.get("exclude_companions", []):
		return false
	var empty_slot: Variant = filter.get("slot_empty")
	if empty_slot is String and hero.item_at(SLOTS.get(empty_slot, empty_slot)) != null:
		return false
	if filter.get("has_status") is String and not EventStatus.has(runner, hero, filter.has_status):
		return false
	if filter.get("lacks_status") is String and EventStatus.has(runner, hero, filter.lacks_status):
		return false
	if filter.get("wielding") is Dictionary and not _wields(hero, filter.wielding):
		return false
	if filter.get("carrying") is Dictionary and not _carries(hero, filter.carrying):
		return false
	# nicht, wer die Probe dieses Knotens ohne Würfeln bestanden hat (auto_success, z. B. die Hexe auf dem Besen)
	if filter.get("exclude_auto") is String and hero in runner.check_results.get(filter.exclude_auto, {}).get("auto", []):
		return false
	return true


## Gelingt die Probe dieses Helden ohne Würfeln? Feld `auto_success` des Probenknotens (`hidden_check`, `check`):
## `classes` (Heldentypen, leer = alle), `items` (einer davon im Gepäck oder am Körper, nicht zerbrochen; leer = keiner
## nötig), `rule` (Schalter in RuleOptions: steht er an – wie im Original –, gibt es keinen automatischen Erfolg).
## So fliegt die Hexe mit dem Hexenbesen über Gruben, Wasser und Eis (A94, Schalter `no_broom_flight`).
static func auto_succeeds(hero: Hero, node: Dictionary) -> bool:
	var auto: Variant = node.get("auto_success")
	if hero == null or not auto is Dictionary:
		return false
	var rule := str(auto.get("rule", ""))
	if not rule.is_empty() and bool(Settings.rules.get(rule)):
		return false
	var classes: Array = auto.get("classes", [])
	if not classes.is_empty() and not int(hero.hero_class) in classes.map(func(id: Variant) -> int: return int(id)):
		return false
	var items: Array = auto.get("items", []).map(func(index: Variant) -> int: return int(index))
	if items.is_empty():
		return true
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot_name)
		if item != null and item.item_index in items and not (item is Weapon and (item as Weapon).broken) \
				and not (item is Armour and (item as Armour).broken):
			return true
	return false


## Kennung des NPC-Begleiters im Ereignisformat ("" = kein NPC)
static func companion_id(hero: Hero) -> String:
	return COMPANIONS[hero.npc_id] if hero.npc_id > 0 and hero.npc_id < COMPANIONS.size() else ""


## Der Begleiter mit dieser Kennung in der aktiven Gruppe (null = nicht dabei)
static func companion(companion_name: String) -> Hero:
	for hero in GameState.active_heroes():
		if hero.npc_id != 0 and companion_id(hero) == companion_name:
			return hero
	return null


## Wert eines Helden für best/worst (`by`: `{kind, id}`; Art `check` = sein Wurf bei der verdeckten Probe `id`)
static func score(runner: EventRunner, hero: Hero, by: Dictionary) -> int:
	var id: Variant = by.get("id")
	match by.get("kind", ""):
		"attribute", "negative":
			return EventFormula.hero_value(hero, str(id))
		"skill":
			var talent := Database.talent_by_index(int(id))
			return hero.skill(talent.talent_name) if talent != null else 0
		"spell":
			var spell := Database.spell_by_number(int(id))
			return hero.spell_value(spell.spell_name) if spell != null else 0
		"combat":
			return combat_value(hero, str(id))
		"check":
			var check: Dictionary = runner.check_results.get(id, {})
			var index: int = check.get("rolled", []).find(hero)
			return int(check.results[index]) if index >= 0 else 0
		"value":
			var value: Variant = EventFormula.hero_value(hero, str(id))
			return value if value != null else 0
	runner.note("unbekannter Heldenwert %s" % by)
	return 0


## Kampfwert `at_<talent>`/`pa_<talent>` bzw. `*_equipped` (Waffe in der Hand)
static func combat_value(hero: Hero, id: String) -> int:
	var parry := id.begins_with("pa_")
	var weapon_type := Hero.WeaponType.UNARMED
	if id.ends_with("_equipped"):
		var weapon := hero.item_at(Hero.HANDS[0]) as Weapon
		if weapon != null:
			weapon_type = mini(int(weapon.weapon_skill), Hero.WeaponType.TWO_HANDED) as Hero.WeaponType
	else:
		weapon_type = maxi(MELEE.find(id.substr(3)), 0) as Hero.WeaponType
	return hero.parry(weapon_type) if parry else hero.attack(weapon_type)


## Probe `check` für einen Helden; liefert das Ergebnis wie `CheckRules` (gelungen ab 1)
static func roll(runner: EventRunner, hero: Hero, check: Dictionary) -> int:
	# Ereignisse zeigen ihre Proben selbst (`EventUi.show_check`), nicht noch einmal über `CheckRules.checked`
	var checks := GameState.rules.checks
	checks.quiet += 1
	checks.counts_zero = check.get("at_zero", false)
	var result := _roll(runner, hero, check)
	checks.counts_zero = false
	checks.quiet -= 1
	return result


## Gelungen? Mit dem Feld `at_zero` zählt auch ein um genau einen Punkt verfehlter Wurf (Regelvariante A10)
static func succeeded(check: Dictionary, result: int) -> bool:
	return GameState.rules.checks.succeeded(result, check.get("at_zero", false))


static func _roll(runner: EventRunner, hero: Hero, check: Dictionary) -> int:
	var rules := GameState.rules
	var modifier := int(check.get("modifier", 0))
	if check.has("modifier_expr"):
		modifier += EventFormula.evaluate(runner, check.modifier_expr, hero)
	if check.get("add_mr", false):
		modifier += hero.total_magic_resistance()
	var id: Variant = check.get("id")
	match check.get("kind", ""):
		"attribute", "negative":
			return rules.checks.attribute(hero, EventFormula.ATTRIBUTES.get(str(id), str(id)), modifier)
		"skill":
			var talent := Database.talent_by_index(int(id))
			return rules.checks.skill(hero, talent.talent_name, modifier) if talent != null else -1
		"spell":
			var spell := Database.spell_by_number(int(id))
			return rules.checks.spell(hero, spell, modifier) if spell != null else -1
		"combat":
			if RANGED.has(id):
				return rules.checks.skill(hero, Database.talent_by_index(RANGED[id]).talent_name, modifier)
			var target := combat_value(hero, str(id)) - modifier
			var result := rules.checks.single_result(target, rules.dice.roll(20))
			rules.checks.probed.emit("%s: %s %d" % [hero.character_name, check_name(check), target], [Array()], succeeded(check, result), result)
			return result
	runner.note("unbekannte Probe %s" % check)
	return -1


## Titel des Würfelfensters: „Held: Talent Wert“ (Eigenschaft, Talent, Zauber bzw. Kampfwert)
static func check_title(hero: Hero, check: Dictionary) -> String:
	return "%s: %s %d" % [hero.character_name, check_name(check), check_value(hero, check)]


## Name der Probe („Schwimmen“, „Gewandtheit“, „Attacke“ …)
static func check_name(check: Dictionary) -> String:
	var id: Variant = check.get("id")
	match check.get("kind", ""):
		"attribute", "negative":
			var abbr: String = EventFormula.ATTRIBUTES.get(str(id), str(id))
			return NltTexts.attribute_name(abbr)
		"skill":
			var talent := Database.talent_by_index(int(id))
			if talent != null:
				return NltTexts.skill_name(talent.engine_index)
		"spell":
			var spell := Database.spell_by_number(int(id))
			if spell != null:
				return NltTexts.spell_name(spell.number)
		"combat":
			if RANGED.has(id):
				return NltTexts.skill_name(RANGED[id])
			return I18n.t("Parade") if str(id).begins_with("pa_") else I18n.t("Attacke")
	return str(id)


## Wert des Helden für die Probe
static func check_value(hero: Hero, check: Dictionary) -> int:
	var id: Variant = check.get("id")
	match check.get("kind", ""):
		"attribute", "negative":
			var abbr: String = EventFormula.ATTRIBUTES.get(str(id), str(id))
			return hero.negative_attribute(abbr) if abbr in Hero.NEGATIVE_ATTRIBUTES else hero.attribute(abbr)
		"skill":
			var talent := Database.talent_by_index(int(id))
			return hero.skill(talent.talent_name) if talent != null else 0
		"spell":
			var spell := Database.spell_by_number(int(id))
			return hero.spell_value(spell.spell_name) if spell != null else 0
		"combat":
			if RANGED.has(id):
				return hero.skill(Database.talent_by_index(RANGED[id]).talent_name)
			return combat_value(hero, str(id))
	return 0


static func _wields(hero: Hero, wielding: Dictionary) -> bool:
	var weapon := hero.item_at(Hero.HANDS[0])
	if weapon == null:
		return false
	if int(weapon.item_index) in wielding.get("items", []):
		return true
	return weapon is Weapon and int((weapon as Weapon).weapon_skill) in wielding.get("talents", [])


static func _carries(hero: Hero, carrying: Dictionary) -> bool:
	var slot: Variant = carrying.get("slot")
	var wanted: Array = carrying.get("items", [])
	var found := wanted.filter(func(item_index: int) -> bool: return _carries_item(hero, item_index, slot))
	var result := found.size() == wanted.size() if carrying.get("all", false) else not found.is_empty()
	return result != carrying.get("negate", false)


static func _carries_item(hero: Hero, item_index: int, slot: Variant) -> bool:
	match slot:
		null, "":
			return hero.has_item(item_index)
		"effect":
			return hero.has_effect_of(item_index)
		"body":
			return hero.body.values().any(func(worn: Item) -> bool: return worn != null and worn.item_index == item_index)
		"backpack":
			return hero.backpack.values().any(func(carried: Item) -> bool: return carried != null and carried.item_index == item_index)
	var item := hero.item_at(SLOTS.get(slot, slot))
	return item != null and item.item_index == item_index
