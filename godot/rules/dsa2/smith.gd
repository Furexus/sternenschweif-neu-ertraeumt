class_name SmithDSA2
extends SmithRules
## Schmieden nach DSA2 (`docs/regeln/GEBAEUDE.md` 3, Schmiedemenü):
## - Offen von 6 bis 20 Uhr (Eingang, Feierabend).
## - Schmiede 1 (Gashok) bedient keine Gruppe mit einem verfügbaren Elfen (SMITH 35).
## - Hausverbot nach einem Patzer beim Feilschen.
## - Repariert werden Waffen, die nicht stapelbar sind (ITEMS-Bit 4) und zerbrochen sind oder deren
##   Bruchzähler über dem Bruchfaktor liegt, und abgenutzte Rüstungen (das Bruch-Bit prüft er nur bei Waffen).
##   A44 modern: auch zerbrochene Rüstungen und Schilde (`Armour.broken`; Forum B-04: der goldene Schild).
## - Preis: (Listenpreis + Aufschlag)/2, für nur Beschädigtes noch einmal halbiert, mindestens 1, in
##   der Preiseinheit des Gegenstands.
## - Der Schmied behält das Stück 6 Stunden
##   (`WorldState.smith_repairs`) und gibt danach ein neues zurück – Magie, Gift, Anwendungen und Werte
##   des alten Stücks sind weg (Forum B-04). Port (behoben ohne Schalter, F59, Nutzerentscheidung 22.11.2026): dasselbe
##   Stück, nur heil (`WorldState.smith_items`).

const OPENS := 6 * Clock.HOUR_SECONDS
const CLOSES := 20 * Clock.HOUR_SECONDS
## Nach 14 Uhr angefangen: erst morgen fertig (SMITH 10 statt 11)
const TOMORROW_AFTER := 14 * Clock.HOUR_SECONDS
const REPAIR_SECONDS := 6 * Clock.HOUR_SECONDS
const NO_ELVES_SMITH := 1
const ELVES: Array[Hero.HeroClass] = [Hero.HeroClass.MEADOW_ELF, Hero.HeroClass.FIRN_ELF, Hero.HeroClass.WOOD_ELF]


func is_open(time_seconds: int) -> bool:
	return time_seconds >= OPENS and time_seconds <= CLOSES


## Ein verwandelter Elf (Harmlose Gestalt, Adler/Wolf) fällt nicht auf
func refuses(smith: SmithData, party: Party) -> bool:
	return smith.index == NO_ELVES_SMITH and party.members.any(func(hero: Hero) -> bool:
		return (hero != null and hero.is_available() and hero.hero_class in ELVES
			and not hero.has_spell_state(TimedEffect.Kind.CHILD_FORM)
			and not hero.has_spell_state(TimedEffect.Kind.DOG_FORM)))


func is_banned(smith: SmithData) -> bool:
	return GameState.world.banned_smiths.has(smith.index)


func ban(smith: SmithData) -> void:
	GameState.world.banned_smiths[smith.index] = true


func needs_repair(item: Item) -> bool:
	if item is Weapon:
		var weapon := item as Weapon
		return not item.stackable and (weapon.broken or _damaged(weapon))
	return item is Armour and ((item as Armour).wear != 0
			or (item as Armour).broken and not Settings.rules.smith_refuses_broken_armour)


func repair_price(smith: SmithData, item: Item) -> int:
	var price := trade.list_price(item)
	@warning_ignore("integer_division")
	price = (price + price * smith.price_percent / 100) >> 1
	if (item is Weapon and _damaged(item as Weapon)) or (item is Armour and (item as Armour).wear != 0):
		price >>= 1
	return maxi(1, price) * item.price_unit


func done_tomorrow(time_seconds: int) -> bool:
	return time_seconds > TOMORROW_AFTER


func hand_over(smith: SmithData, item: Item, count := 1) -> void:
	GameState.world.smith_repairs[smith.index] = {"item": item.item_index, "since": World.clock.now(), "count": count}
	GameState.world.smith_items[smith.index] = item


func has_work(smith: SmithData) -> bool:
	return GameState.world.smith_repairs.has(smith.index)


func is_ready(smith: SmithData) -> bool:
	return has_work(smith) and World.clock.now() - int(GameState.world.smith_repairs[smith.index].since) > REPAIR_SECONDS


func take_back(smith: SmithData, party: Party) -> Item:
	var work: Dictionary = GameState.world.smith_repairs[smith.index]
	var item: Item = GameState.world.smith_items.get(smith.index)
	if item == null:
		item = Database.item(int(work.item))
		if items.give_group(party.members, item, 1) == 0:
			return null
	else:
		# F59: dasselbe Stück, nur heil (eine eigene Kopie, damit kein geteiltes Exemplar verändert wird)
		item = item.duplicate()
		_mend(item)
		if not items.give_instance(party.members, item, int(work.get("count", 1))):
			return null
	GameState.world.smith_repairs.erase(smith.index)
	GameState.world.smith_items.erase(smith.index)
	return item


## Heil machen: Waffe nicht zerbrochen, Bruchzähler zurück auf 0 (wie ein neues Stück); Rüstung ohne Abnutzung
func _mend(item: Item) -> void:
	if item is Weapon:
		var weapon := item as Weapon
		weapon.broken = false
		if weapon.break_counter > 0:
			weapon.break_counter = 0
	elif item is Armour:
		(item as Armour).broken = false
		(item as Armour).wear = 0


## Bruchzähler über dem Bruchfaktor (unzerbrechlich: −99, nie)
func _damaged(weapon: Weapon) -> bool:
	return weapon.break_counter > weapon.break_factor
