class_name HealerDSA2
extends HealerRules
## Heiler nach DSA2 (`docs/regeln/GEBAEUDE.md` 1, Heilermenü):
## - Preise mit dem Aufschlag des Heilers (p + p · Mod/100), doppelt, wenn die
##   Gruppe nach 21 Uhr oder vor 6 Uhr hereinkommt.
## - Wunden: (LE-Maximum − LE) · 5 + dauerhafter LE-Verlust · 50 Silber; heilt alles samt
##   dauerhaftem Verlust und dauert so viele Minuten, wie LE fehlen.
## - Krankheit und Gift: Grundpreis der Krankheit · 10 bzw. des Gifts · 20 Silber;
##   gelingt bei W100 ≤ 120 − 10 · Fehlschlag% (Gift: 5 · Fehlschlag%) + Zuschlag der Krankheit bzw.
##   des Gifts.
## - Versteinerung: 5000 Heller, gelingt bei W20 > 1.
## Misslungen kostet es den halben Preis; jede dieser Behandlungen dauert eine Stunde.
## - Port, A74 modern (G21.1, Forum B-55): bleibende Krankheitsschäden (`Hero.disease_damage`) für 100 Dukaten mit
##   dem Aufschlag des Heilers; gelingt immer.

## Nachtzuschlag: nach 21 Uhr, vor 6 Uhr (Ticks 0x1BAF8, 0x7E90)
const LATE_AFTER := 21 * Clock.HOUR_SECONDS
const LATE_BEFORE := 6 * Clock.HOUR_SECONDS
## Silber je fehlendem LE, je dauerhaft verlorenem LE
const WOUND_SILVER := 5
const LOST_LIFE_SILVER := 50
## Krankheiten und Gifte: Grundpreis und Zuschlag, Index =
## `Hero.Disease` bzw. `Hero.Poison`
const DISEASE_PRICE: Array[int] = [0, 6, 4, 9, 8, 8, 7, 10]
const DISEASE_BONUS: Array[int] = [0, -10, 20, -20, -30, -20, 0, -30]
const POISON_PRICE: Array[int] = [0, 6, 5, 4, 5, 5, 4, 10, 12, 15]
const POISON_BONUS: Array[int] = [0, -30, -25, -20, -25, -25, -20, -50, -60, -75]
const DISEASE_FACTOR := 10
const POISON_FACTOR := 20
const CURE_BASE := 120
const DISEASE_FAILURE_WEIGHT := 10
const POISON_FAILURE_WEIGHT := 5
## Entsteinern: Preis in Hellern, gelingt bei W20 über dem Merker des Heilers (1)
const PETRIFICATION_HELLER := 5000
const PETRIFICATION_FAILS_AT := 1
const SILVER := 10
## Bleibende Krankheitsschäden heilen: 100 Dukaten in Hellern
const LASTING_DAMAGE_HELLER := 10000


func is_late(time_seconds: int) -> bool:
	return time_seconds > LATE_AFTER or time_seconds < LATE_BEFORE


func wound_price(healer: HealerData, hero: Hero, late: bool) -> int:
	if hero.missing_life() <= 0 and hero.life_loss == 0:
		return 0
	var silver := (hero.max_life - hero.life) * WOUND_SILVER + hero.life_loss * LOST_LIFE_SILVER
	return _price(healer, silver, late) * SILVER


func disease_price(healer: HealerData, hero: Hero, late: bool) -> int:
	var kind := hero.active_disease()
	if kind == 0:
		return 0
	hero.diseases[kind].diagnosed = true
	return _price(healer, DISEASE_PRICE[kind] * DISEASE_FACTOR, late) * SILVER


func poison_price(healer: HealerData, hero: Hero, late: bool) -> int:
	var kind := hero.active_poison()
	if kind == 0:
		return 0
	hero.poisons[kind].diagnosed = true
	return _price(healer, POISON_PRICE[kind] * POISON_FACTOR, late) * SILVER


## Preis für die bleibenden Krankheitsschäden (0 = keine oder DSA2)
func lasting_damage_price(healer: HealerData, hero: Hero, late: bool) -> int:
	if Settings.rules.disease_damage_lasting or hero.disease_damage.is_empty():
		return 0
	return _price(healer, LASTING_DAMAGE_HELLER, late)


## Bleibende Krankheitsschäden zurückgeben: Eigenschaften (höchstens 20) und LE-Maximum
func heal_lasting_damage(hero: Hero) -> void:
	var messages: Array[String] = []
	for key: String in hero.disease_damage:
		if key == "LE":
			hero.max_life += hero.disease_damage[key]
		else:
			conditions.change_attribute_permanent(hero, key, hero.disease_damage[key], messages)
	hero.disease_damage.clear()


func petrification_price(healer: HealerData, late: bool) -> int:
	return _price(healer, PETRIFICATION_HELLER, late)


## LE auffüllen bis zum Maximum, vorher den dauerhaften Verlust zurück
func heal_wounds(hero: Hero) -> int:
	var minutes := hero.missing_life()
	hero.life_loss = 0
	conditions.heal(hero, hero.max_life)
	return minutes * 60


func treat_disease(healer: HealerData, hero: Hero) -> bool:
	var kind := hero.active_disease()
	var chance := CURE_BASE - DISEASE_FAILURE_WEIGHT * healer.failure_percent + DISEASE_BONUS[kind]
	return dice.about(I18n.t("%s: Heiler behandelt die Krankheit") % hero.character_name, chance).roll(100) <= chance and conditions.heal_disease(hero)


func treat_poison(healer: HealerData, hero: Hero) -> bool:
	var kind := hero.active_poison()
	var chance := CURE_BASE - POISON_FAILURE_WEIGHT * healer.failure_percent + POISON_BONUS[kind]
	return dice.about(I18n.t("%s: Heiler behandelt die Vergiftung") % hero.character_name, chance).roll(100) <= chance and conditions.cure_poison(hero)


func treat_petrification(_healer: HealerData, hero: Hero) -> bool:
	if dice.about(I18n.t("%s: Heiler löst die Versteinerung") % hero.character_name, -1, PETRIFICATION_FAILS_AT + 1).roll(20) <= PETRIFICATION_FAILS_AT:
		return false
	hero.petrified = false
	return true


func failed_price(price: int) -> int:
	return price >> 1


func treatment_seconds() -> int:
	return Clock.HOUR_SECONDS


## Aufschlag des Heilers, nachts doppelt
func _price(healer: HealerData, base: int, late: bool) -> int:
	@warning_ignore("integer_division")
	var price := base + base * healer.price_percent / 100
	return price * 2 if late else price
