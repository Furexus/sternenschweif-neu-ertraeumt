class_name ConsumeDSA2
extends RefCounted
## Essen, Trinken und Gifte nach DSA2, Teil von `ItemsDSA2`:
## - `consume` (Essen/Trinken mit den Wirkungen der Kräuter und
##   Tränke): Nahrung, Getraenke, Kraeuter, Elixiere, Traenke, auch
##   Gift trinken. Belege: `docs/regeln/ITEM_WIRKUNGEN.md` Abschnitt „Essen und Trinken (DSA2)“.
## - `weapon_poison` (Handler 8): Waffengift auf die Waffe in der rechten Hand.
## - `poison_hero` (Handler 9 ausserhalb des Kampfs) und `throw_effect` (im Kampf): Goldleim,
##   Lotosgift, Bannstaub, Miasthmaticum, Hylailer Feuer.
## Die Texte sind die des Originals (USE.LTX, ueber `NltTexts`), Krankheiten, Gifte und Zeiteffekte
## laufen ueber `Ruleset.conditions`. `docs/regeln/USE_BEDINGUNGEN.md`.

const RIGHT_HAND := "03_HandRSlot"

## Waffengifte: Gegenstand → Gifttyp der Waffe (KAMPF.md 15.4)
const WEAPON_POISONS := {55: 1, 56: 2, 57: 3, 58: 4, 144: 6, 142: 8, 166: 10, 168: 11}
## Dosen: eine einzelne Waffe 5, ein Stapel 10 (dazu die Dosen desselben Gifts, hoechstens die
## Stueckzahl)
const SINGLE_WEAPON_DOSES := 5
const STACK_DOSES := 10
## Waffen, die sich nicht vergiften lassen: Bogen, Armbrust, Schleuder …
const UNPOISONABLE: Array[int] = [9, 317, 256, 19, 12, 257]
## Nach Expurgicum und Vomicum bleibt eine Bronzeflasche
const BRONZE_BOTTLE_POISONS: Array[int] = [166, 168]
## Wurfgegenstaende: Miasthmaticum, Hylailer Feuer, Goldleim, Lotosgift, Bannstaub, Ring
const THROWABLES: Array[int] = [238, 239, 59, 141, 143, 251]
## Gifte, die beim Benutzen fragen, ob man sie trinkt oder auf die Waffe streicht
const ASK_DRINK_OR_WEAPON: Array[int] = [55, 56, 57, 58, 142, 144]

## Leere Flaschen, die nach dem Trinken bleiben
const GLASS_BOTTLE := 31
const BRONZE_BOTTLE := 42
## Getraenke: Wasserschlauch (halb, dann leer), magischer Wasserschlauch (wird nie leer), Flaschen
## mit Alkohol (Schnaps, Wein, Bier: betrunken, Glasflasche bleibt), Wein ohne Flasche
const WATERSKIN := 30
const MAGIC_WATERSKIN := 185
const ALCOHOL_BOTTLES: Array[int] = [92, 91, 23]
const WINE := 322
## Der magische Brotbeutel wird beim Essen nicht verbraucht
const MAGIC_BREAD_BAG := 184
## Kraeuter, die man nicht isst bzw. die giftig sind
const INEDIBLE_HERBS: Array[int] = [128, 129, 130, 157, 156, 124]
const POISONOUS_HERBS: Array[int] = [122, 126, 132, 62]
## Elixiere MU..KK und ihre verdorbenen Gegenstuecke: Eigenschaft +5 bzw. -7
## fuer eine Stunde
const ELIXIRS: Array[int] = [147, 148, 149, 150, 151, 152, 153]
const SPOILED_ELIXIRS: Array[int] = [226, 227, 228, 229, 230, 231, 232]
const ELIXIR_BONUS := 5
const BAD_ELIXIR_MALUS := -7
const HOUR := 3600
## Gifte, die man trinken kann; NPCs weigern sich (USE 81)
const DRINKABLE_POISONS: Array[int] = [55, 56, 57, 58, 59, 141, 142, 143, 144]
## Getrunkenes Gift → Gift am Helden
const DRUNK_POISON := {55: Hero.Poison.SHURIN, 56: Hero.Poison.ARAX, 57: Hero.Poison.FEAR,
	58: Hero.Poison.SLEEP, 142: Hero.Poison.KUKRIS, 144: Hero.Poison.TOADSTOOL}

## USE.LTX
const TEXT_CANNOT_EAT := 28
const TEXT_EATEN := 30
const TEXT_DRUNK := 31
const TEXT_EMPTY := 32
const TEXT_INEDIBLE_HERB := 33
const TEXT_POISONOUS_HERB := 34
const TEXT_GULMOND := 35
const TEXT_BERRY := 36
const TEXT_MENTAL := 37
const TEXT_ATMON := 38
const TEXT_WIRSEL := 39
const TEXT_POINT := 42
const TEXT_PLURAL_E := 43
const TEXT_HEALING := 44
const TEXT_MIRACLE_CURE := 45
const TEXT_SLEEP_DRAUGHT := 46
const TEXT_MANA := 47
const TEXT_NO_EFFECT := 48
const TEXT_MANA_FULL := 49
const TEXT_CURED := 50
const TEXT_PLURAL_EN := 51
const TEXT_POINT_CAPITAL := 52
const TEXT_CANNOT_USE_NOW := 66
const TEXT_CLEAR_LIQUID := 67
const TEXT_OLD_BERRY := 68
const TEXT_GULMOND_NOTHING := 74
const TEXT_GOLD_PASTE := 76
const TEXT_LOTOS := 77
const TEXT_BANEDUST := 78
const TEXT_BANEDUST_NOTHING := 79
const TEXT_NPC_REFUSES := 81
const TEXT_DRINKS_POISON := 83
const TEXT_TARNELE := 86
const TEXT_THONNYS := 87
const TEXT_ANTIDOTE_WEAK := 89
const TEXT_NOT_POISONED := 91
const TEXT_PLURAL_E2 := 92
const TEXT_UNCONSCIOUS := 95
const TEXT_PHIOLE := 112
const TEXT_FED := 113
const TEXT_MIRACLE_PARTLY := 122
const TEXT_ALREADY_RAISED := 126

const TEXT_POISONED := 19
const TEXT_POISONED_PLURAL := 90
const TEXT_NOTHING_TO_POISON := 20
const TEXT_WHO := 75
const TEXT_HYLAILER := 65


var dice: Dice
var conditions: ConditionRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions


## Gegenstand essen bzw. trinken. `owner` traegt den Gegenstand auf `slot_name` (ohne
## Angabe der Held selbst); verbraucht wird bei ihm, leere Flaschen bekommt er zurueck, die Wirkung
## hat der Held. Ist der Held bewusstlos, fuettert ihn `owner` (ist das er selbst, der erste
## handlungsfaehige Held seiner Gruppe).
func consume(hero: Hero, slot_name: String, owner: Hero = null) -> String:
	var holder := owner if owner != null else hero
	var item := holder.item_at(slot_name)
	if item == null:
		return ""
	var lines: Array[String] = []
	if hero.unconscious and not hero.dead and not hero.petrified:
		var feeder := holder if holder != hero else _first_able(hero)
		if feeder == null:
			return _use(TEXT_UNCONSCIOUS, [hero.character_name])
		lines.append(_use(TEXT_FED, [hero.character_name, feeder.character_name,
			hero.accusative_pronoun()], {1: hero, 2: feeder, 3: hero}))
	elif not hero.can_act():
		var text := TEXT_UNCONSCIOUS if hero.asleep or hero.unconscious else TEXT_CANNOT_USE_NOW
		return _use(text, [hero.character_name])

	if item is Food:
		lines.append(_eat_or_drink(hero, holder, slot_name, item as Food))
	elif item is Consumable and (item as Consumable).kind == Consumable.ConsumableKind.HERB:
		if item.item_index in INEDIBLE_HERBS:
			lines.append(_use(TEXT_INEDIBLE_HERB))
		elif item.item_index in POISONOUS_HERBS:
			lines.append(_use(TEXT_POISONOUS_HERB))
		else:
			holder.remove_one(slot_name)
			_herb(hero, item.item_index, lines)
	elif item is Consumable:
		_potion(hero, holder, slot_name, item, lines)
	else:
		lines.append(_use(TEXT_CANNOT_EAT))
	return "\n".join(PackedStringArray(lines.filter(func(line: String) -> bool:
		return not line.is_empty())))


## Nahrung: Hunger bzw. Durst des Helden sinken um `effectiveness_percent`; verbraucht wird bei `holder`
func _eat_or_drink(hero: Hero, holder: Hero, slot_name: String, food: Food) -> String:
	var index := food.item_index
	if food.satiates == Food.Satiation.HUNGER:
		hero.hunger = maxi(0, hero.hunger - food.effectiveness_percent)
		if index != MAGIC_BREAD_BAG:
			holder.remove_one(slot_name)
		return _use(TEXT_EATEN)
	if food.fill == Food.Fill.EMPTY:
		return _use(TEXT_EMPTY)
	hero.thirst = maxi(0, hero.thirst - food.effectiveness_percent)
	if index == WATERSKIN:
		# eigenes Exemplar, sonst teilten sich alle Wasserschlaeuche den Fuellstand
		var skin := food.duplicate() as Food
		skin.fill = Food.Fill.EMPTY if food.fill == Food.Fill.HALF else Food.Fill.HALF
		holder.set_slot(slot_name, skin, holder.count_at(slot_name))
	elif index in ALCOHOL_BOTTLES:
		conditions.get_drunk(hero)
		_consume_into_bottle(holder, slot_name)
	elif index == WINE:
		# so im Original: Durst ganz weg, betrunken, der Wein bleibt
		hero.thirst = 0
		conditions.get_drunk(hero)
	elif index != MAGIC_WATERSKIN:
		holder.remove_one(slot_name)
		_give(holder, GLASS_BOTTLE)
	return _use(TEXT_DRUNK)


## Kraut gegessen; der Gegenstand ist schon verbraucht
## Beschriftung fürs Würfelprotokoll: „Held, Gegenstand“
func _item_label(hero: Hero, index: int) -> String:
	return "%s, %s" % [hero.character_name, Database.item(index).item_name]


func _herb(hero: Hero, index: int, lines: Array[String]) -> void:
	var name := hero.character_name
	var messages: Array[String] = []
	match index:
		63:  # Gulmond-Blatt: KK +2 fuer 12 Stunden und 2 LE, nicht wenn KK schon erhoeht ist
			if hero.attribute_mods.get("KK", 0) > 0:
				lines.append(_use(TEXT_GULMOND_NOTHING, [name]))
				return
			lines.append(_use(TEXT_GULMOND, [name]))
			conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, "KK", 2, 12 * HOUR, messages)
			_heal(hero, 2)
		60:  # Vierblaettrige Einbeere: W6 LE
			lines.append(_life_text(TEXT_BERRY, _heal(hero, dice.about(_item_label(hero, index)).between(1, 6))))
		61:  # Wirselkraut: 10 LE
			lines.append(_life_text(TEXT_WIRSEL, _heal(hero, 10)))
		267:  # Trockenwirselkraut: W(10..18) LE
			lines.append(_life_text(TEXT_WIRSEL, _heal(hero, dice.about(_item_label(hero, index)).between(10, 18))))
		309:  # getrocknete Einbeere: 2W6 LE
			lines.append(_life_text(TEXT_BERRY, _heal(hero, dice.about(_item_label(hero, index)).sum(2, 6))))
		310:  # alte Einbeere: kostet 2W6 LE
			var loss := dice.about(_item_label(hero, index)).sum(2, 6)
			lines.append(_use(TEXT_OLD_BERRY, [loss, _use(TEXT_POINT),
				_use(TEXT_PLURAL_E2) if loss != 1 else ""]))
			conditions.damage(hero, loss, messages)
		123, 125:  # Belmart (Gift 1–5) bzw. Menchal (jedes Gift) heilt, MR +1 bzw. +2 fuer 24 Stunden
			var poisoned := hero.active_poison()
			if poisoned != 0 and poisoned <= (5 if index == 123 else 9):
				conditions.cure_poison(hero)
			# A52 modern (G20.1c, Forum B-38): je Kraut nur eine Einnahme – eine weitere verlängert sie (Kennung = Kraut)
			var herb_key := "herb_%d" % index
			var running: Array = hero.timed_effects.filter(func(effect: TimedEffect) -> bool:
				return effect.kind == TimedEffect.Kind.MAGIC_RESISTANCE and effect.key == herb_key)
			if not Settings.rules.mr_herbs_stack and not running.is_empty():
				(running[0] as TimedEffect).seconds_left = 24 * HOUR
			else:
				conditions.add_effect(hero, TimedEffect.Kind.MAGIC_RESISTANCE, herb_key,
					1 if index == 123 else 2, 24 * HOUR, messages)
			lines.append(_use(TEXT_MENTAL, [name]))
		127:  # Atmonbluete: alle Koerpertalente (Engine-Index 9–18) +2 fuer 5 Stunden
			for talent in Database.talents(Talent.Category.BODY):
				conditions.add_effect(hero, TimedEffect.Kind.TALENT, talent.talent_name, 2, 5 * HOUR,
					messages)
			lines.append(_use(TEXT_ATMON, [name]))
		64:  # Tarnele: eine ruhige Nacht
			hero.restful_nights = 1
			lines.append(_use(TEXT_TARNELE, [name]))
		131:  # Thonnysbluete: keine Wirkung
			lines.append(_use(TEXT_THONNYS, [name]))
	lines.append_array(messages)


## Trank, Elixier oder Gift getrunken; Flaschen bekommt `holder`
func _potion(hero: Hero, holder: Hero, slot_name: String, item: Item,
		lines: Array[String]) -> void:
	var index := item.item_index
	var name := hero.character_name
	var messages: Array[String] = []
	var elixir := ELIXIRS.find(index)
	var bad_elixir := SPOILED_ELIXIRS.find(index)
	if elixir >= 0:
		var key: String = Character.ATTRIBUTES[elixir]
		if hero.attribute_mods.get(key, 0) > 0:
			lines.append(_use(TEXT_ALREADY_RAISED, [name,
				NltTexts.text("GLOBLTXT", ConditionsDSA2.GLOBL_ATTRIBUTE_NAMES + elixir)]))
			return
		_consume_into_bottle(holder, slot_name)
		conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, key, ELIXIR_BONUS, HOUR, lines)
		return
	if bad_elixir >= 0:
		_consume_into_bottle(holder, slot_name)
		conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, Character.ATTRIBUTES[bad_elixir],
			BAD_ELIXIR_MALUS, HOUR, lines)
		return
	if index in DRINKABLE_POISONS and hero.npc_id != 0:
		lines.append(_use(TEXT_NPC_REFUSES))
		return

	holder.remove_one(slot_name)
	var damage := 0
	match index:
		145, 146, 296:  # Heiltrank 10, starker W20+10, Superheiltrank 40 LE
			var amount: int = dice.about(_item_label(hero, index)).sum(1, 20, 10) if index == 146 else (10 if index == 145 else 40)
			var healed := _heal(hero, amount)
			_give(holder, GLASS_BOTTLE if index == 145 else BRONZE_BOTTLE)
			lines.append(_use(TEXT_HEALING, [name, healed, _use(TEXT_POINT) +
				(_use(TEXT_PLURAL_E) if healed != 1 else "")], {1: hero}))
		154, 155:  # Zaubertrank 10, starker 30 AE, nur fuer Zauberkundige
			_give(holder, GLASS_BOTTLE)
			if not hero.is_spellcaster():
				lines.append(_use(TEXT_NO_EFFECT))
			else:
				var gained := mini(10 if index == 154 else 30, hero.max_astral - hero.astral_energy)
				hero.change_astral(gained)
				if index == 155 and hero.astral_energy >= hero.max_astral:
					lines.append(_use(TEXT_MANA_FULL, [name]))
				else:
					lines.append(_use(TEXT_MANA, [name, gained, _use(TEXT_POINT_CAPITAL) +
						(_use(TEXT_PLURAL_E) if gained != 1 else "")]))
		180:  # Gegengift: heilt Gift 1–4
			var poisoned := hero.active_poison()
			if poisoned == 0:
				lines.append(_use(TEXT_NOT_POISONED, [name]))
			elif poisoned < 5:
				conditions.cure_poison(hero)
				_give(holder, GLASS_BOTTLE)
				lines.append(_use(TEXT_CURED, [name]))
			else:
				lines.append(_use(TEXT_ANTIDOTE_WEAK, [name]))
		223:  # Anti-Krankheitselixier: alle Krankheiten
			while conditions.heal_disease(hero):
				pass
			_give(holder, GLASS_BOTTLE)
			lines.append(_use(TEXT_CURED, [name]))
		236:  # Wunderkur: dauerhaften LE-Verlust zurueck, volle LE, Dumpfschaedel/Blaue Keuche, Gift 1–6
			hero.life_loss = 0
			_heal(hero, hero.max_life)
			if hero.active_disease() in [Hero.Disease.NUMBSKULL, Hero.Disease.BLUE_COUGH]:
				conditions.heal_disease(hero)
			var poisoned := hero.active_poison()
			if poisoned != 0 and poisoned < 7:
				conditions.cure_poison(hero)
			_give(holder, GLASS_BOTTLE)
			if hero.active_disease() == 0 and hero.active_poison() == 0:
				lines.append(_use(TEXT_MIRACLE_CURE, [name]))
			else:
				lines.append(_use(TEXT_MIRACLE_PARTLY, [hero.genitive_name()]))
		237:  # Schlaftrunk: drei ruhige Naechte
			hero.restful_nights = 3
			_give(holder, GLASS_BOTTLE)
			lines.append(_use(TEXT_SLEEP_DRAUGHT, [name]))
		268:  # Klare Fluessigkeit: als Heiltrank getarnt, 30 LE Schaden
			_give(holder, BRONZE_BOTTLE)
			lines.append(_use(TEXT_CLEAR_LIQUID, [hero.genitive_name()]))
			damage = 30
		341:  # Phiole: schuetzt vor dem Gift eines Dungeon-Ereignisses
			hero.poison_protection = true
			lines.append(_use(TEXT_PHIOLE, [name, hero.pronoun()]))
		59:  # Goldleim getrunken
			conditions.poison(hero, Hero.Poison.GOLD_PASTE)
			damage = dice.about(_item_label(hero, index)).between(1, 20)
			_give(holder, GLASS_BOTTLE)
			lines.append(_use(TEXT_GOLD_PASTE, [name, hero.pronoun()], {1: hero, 2: hero}))
		141:  # Lotosgift getrunken
			conditions.poison(hero, Hero.Poison.LOTUS)
			damage = dice.about(_item_label(hero, index)).between(10, 40)
			lines.append(_use(TEXT_LOTOS, [name]))
		143:  # Bannstaub geschluckt: AE -W(10..20)
			if hero.is_spellcaster() and hero.astral_energy > 0:
				hero.change_astral(-dice.about(_item_label(hero, index)).between(10, 20))
				lines.append(_use(TEXT_BANEDUST, [name, hero.possessive_pronoun()]))
			else:
				lines.append(_use(TEXT_BANEDUST_NOTHING, [name]))
		_:
			if index in DRUNK_POISON:
				conditions.poison(hero, DRUNK_POISON[index])
				_give(holder, GLASS_BOTTLE)
				lines.append(_use(TEXT_DRINKS_POISON, [name]))
	lines.append_array(messages)
	conditions.damage(hero, damage, lines)


## Waffengift auf die Waffe in der rechten Hand (Handler 8). Keine vergiftbare Waffe: USE 20.
## Eine einzelne Waffe bekommt 5 Dosen, ein Stapel min(10 + vorhandene Dosen desselben Gifts,
## Stueckzahl); die Waffe bekommt dafuer ein eigenes Exemplar. Auf den Platz des Gifts kommt die leere
## Flasche. Meldung USE 19, bei mehr als einer Dosis USE 90.
func weapon_poison(hero: Hero, slot_name: String) -> String:
	var poison := hero.item_at(slot_name)
	var weapon := hero.body.get(RIGHT_HAND) as Weapon
	if weapon == null or weapon.item_index in UNPOISONABLE:
		return _use(TEXT_NOTHING_TO_POISON, [hero.character_name])
	var count := hero.count_at(RIGHT_HAND)
	var poison_type: int = WEAPON_POISONS[poison.item_index]
	var doses := SINGLE_WEAPON_DOSES
	if weapon.stackable:
		var existing := weapon.poison_doses if weapon.poison_type == poison_type else 0
		doses = mini(STACK_DOSES + existing, count)
	weapon = weapon.duplicate()
	weapon.poison_type = poison_type
	weapon.poison_doses = doses
	hero.set_slot(RIGHT_HAND, weapon, count)
	hero.remove_one(slot_name)
	var bottle := BRONZE_BOTTLE if poison.item_index in BRONZE_BOTTLE_POISONS else GLASS_BOTTLE
	_bottle_into(hero, slot_name, bottle)
	var plural := weapon.stackable and doses > 1
	var text := _use(TEXT_POISONED_PLURAL if plural else TEXT_POISONED,
		[weapon.with_article(Item.Case.NOMINATIVE, true, plural)])
	return text.left(1).to_upper() + text.substr(1)


## Gift auf einen Helden der Gruppe ausserhalb des Kampfs (Handler 9); `target` hat USE 75
## gewaehlt. Der Gegenstand ist danach verbraucht, nach dem Goldleim bleibt die Glasflasche.
func poison_hero(hero: Hero, slot_name: String, target: Hero) -> String:
	var item := hero.item_at(slot_name)
	var name := target.character_name
	var text := ""
	var messages: Array[String] = []
	match item.item_index:
		59:  # Goldleim: Gift, W(1..20) LE
			conditions.poison(target, Hero.Poison.GOLD_PASTE)
			conditions.damage(target, dice.about(_item_label(target, item.item_index)).between(1, 20), messages)
			text = _use(76, [name, target.pronoun()])
		141:  # Lotosgift: Gift, W(10..40) LE
			conditions.poison(target, Hero.Poison.LOTUS)
			conditions.damage(target, dice.about(_item_label(target, item.item_index)).between(10, 40), messages)
			text = _use(77, [name])
		143:  # Bannstaub: Zauberkundige verlieren W(10..20) AE
			if target.is_spellcaster() and target.astral_energy > 0:
				target.change_astral(-dice.about(_item_label(target, item.item_index)).between(10, 20))
				text = _use(78, [name, target.possessive_pronoun()])
			else:
				text = _use(79, [name])
		239:  # Hylailer Feuer
			conditions.damage(target, dice.about(_item_label(target, item.item_index)).between(10, 25), messages)
			text = _use(TEXT_HYLAILER, [name])
		238:  # Miasthmaticum
			conditions.damage(target, dice.about(_item_label(target, item.item_index)).between(5, 10), messages)
			text = _use(80, [name])
	hero.remove_one(slot_name)
	if item.item_index == 59:
		_bottle_into(hero, slot_name, GLASS_BOTTLE)
	messages.push_front(text)
	return "\n".join(PackedStringArray(messages))


## Wurfgegenstand trifft `target` im Kampf (KAMPF.md 15.3): Schaden ohne RS bzw. AE-Verlust. Liefert
## {"text", "damage"}; den Schaden zieht der Aufrufer ab (er zeigt ihn an).
func throw_effect(item: Item, target: FightFigure) -> Dictionary:
	var name := target.display_name()
	var hero := (target as FightHeroSlot).hero if target is FightHeroSlot else null
	var pronoun := hero.pronoun() if hero != null else "er"
	var possessive := hero.possessive_pronoun() if hero != null else "seine"
	match item.item_index:
		238:
			return {"text": _text(item, 0, [name]), "damage": dice.between(5, 10)}
		239:
			return {"text": _text(item, 0, [name]), "damage": dice.between(10, 25)}
		59:
			if target is FightEnemy:
				target.add_modifier(&"rs", -2)
			return {"text": _text(item, 0, [name, pronoun]), "damage": dice.between(1, 20)}
		141:
			return {"text": _text(item, 0, [name]), "damage": dice.between(10, 40)}
		143:
			if target.astral() <= 0:
				return {"text": _text(item, 1, [name]), "damage": 0}
			target.spend_astral(mini(target.astral(), dice.between(10, 20)))
			return {"text": _text(item, 0, [name, possessive]), "damage": 0}
	# Ring (silber) steht in der Liste, hat aber keinen eigenen Fall
	return {"text": "", "damage": 0}


## Leere Flasche auf den Platz, den der Gegenstand freigemacht hat (`item_handover` mit Platz); ist er
## noch belegt (Stapel), in den Rucksack
func _bottle_into(hero: Hero, slot_name: String, bottle: int) -> void:
	if hero.item_at(slot_name) == null:
		hero.set_slot(slot_name, Database.item(bottle))
	else:
		_give(hero, bottle)

## Eine Einheit verbrauchen, die leere Glasflasche nimmt ihren Platz ein; bleibt vom Stapel etwas
## uebrig, kommt die Flasche wie bei `_give` in den Rucksack
func _consume_into_bottle(hero: Hero, slot_name: String) -> void:
	hero.remove_one(slot_name)
	if hero.item_at(slot_name) == null:
		hero.set_slot(slot_name, Database.item(GLASS_BOTTLE))
	else:
		_give(hero, GLASS_BOTTLE)


## Leere Flasche geben (ohne Traglastpruefung): in den ersten
## freien Rucksackplatz; ist keiner frei, entfaellt sie. Im Kampf landet sie also nicht in der Hand.
func _give(hero: Hero, index: int) -> void:
	var item := Database.item(index)
	if item != null:
		hero.add_to_backpack(item)


## Erster handlungsfaehiger Held in der Gruppe von `hero` (fuettert einen Bewusstlosen)
func _first_able(hero: Hero) -> Hero:
	if hero.group < 1 or hero.group > GameState.groups.size():
		return null
	for other in GameState.groups[hero.group - 1].members:
		if other != null and other != hero and other.can_act():
			return other
	return null


## Heilen, hoechstens bis zur vollen LE; liefert die tatsaechlich geheilten Punkte
func _heal(hero: Hero, amount: int) -> int:
	var before := hero.life
	conditions.heal(hero, amount)
	return hero.life - before


## „… verhilft zu %d^Lebens%s%s“: Lebenspunkt bzw. Lebenspunkten
func _life_text(text: int, amount: int) -> String:
	return _use(text, [amount, _use(TEXT_POINT), _use(TEXT_PLURAL_EN) if amount != 1 else ""])


## USE.LTX-Text `index` mit Werten
## `heroes`: deutsches Argument (1-basiert) → Held, für Texte mit anderen Platzhaltern in anderen Sprachen (NltTexts.fill)
func _use(index: int, values: Array = [], heroes := {}) -> String:
	if values.is_empty():
		return NltTexts.text("USE", index)
	return NltTexts.fill("USE", index, values, heroes)


## Benutzungstext `index` des Gegenstands mit so vielen Werten, wie er Platzhalter hat
func _text(item: Item, index: int, values: Array) -> String:
	if index >= item.use_texts.size():
		return ""
	# „^“ ist im Original ein geschuetztes Leerzeichen („10^Punkte“), wie bei NltTexts
	var text := item.use_texts[index].replace("^", NltTexts.NO_BREAK_SPACE)
	var slots := text.count("%s") + text.count("%d")
	return text % values.slice(0, slots) if slots > 0 else text
