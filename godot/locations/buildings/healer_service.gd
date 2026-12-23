class_name HealerService
extends BuildingService
## Die Dienste beim Heiler (Fahrplan G7.5, Heilermenü, `docs/regeln/GEBAEUDE.md` 1): Wunden
## behandeln (Icon 30), Krankheit heilen (31), Gift neutralisieren (32) und, wo der Heiler es kann,
## Entsteinern (59). Je Behandlung: Held wählen (HEALER 6), was ihm fehlt, Preis nennen und fragen,
## zahlen; Preise und Erfolg aus `GameState.rules.healer`.
##
## Kommt die Gruppe spät (nach 21 Uhr, vor 6 Uhr), begrüßt sie der Heiler mit HEALER 0 und nimmt den
## ganzen Besuch über den doppelten Preis. Versteinerte Helden behandelt er nur gegen die Versteinerung
## (HEALER 31), Tote gar nicht (HEALER 15).
##
## Noch nicht: mit dem Heiler reden (Gespräche, G6).

const HEALER := "HEALER"
## Icons (ICONS.NVF) des Heilermenüs
const ICON_WOUNDS := 30
const ICON_DISEASE := 31
const ICON_POISON := 32
const ICON_PETRIFICATION := 59
const ICONS: Array[int] = [21, 30, 31, 32, 8]
## HEALER.LTX
const TEXT_LATE := 0
const TEXT_WHO := 6
const TEXT_HEALTHY := 7
const TEXT_NO_DISEASE := 8
const TEXT_NOT_POISONED := 9
const TEXT_WOUND_PRICE := 10
const TEXT_DISEASE_PRICE := 11
const TEXT_POISON_PRICE := 12
const TEXT_DISEASE_CURED := 13
const TEXT_FAILED := 14
const TEXT_DEAD := 15
const TEXT_PETRIFICATION_PRICE := 26
const TEXT_NOT_PETRIFIED := 27
const TEXT_POISON_CURED := 28
const TEXT_PETRIFICATION_CURED := 29
const TEXT_WOUNDS_HEALED := 30
const TEXT_PETRIFIED := 31
## GLOBLTXT: kein Geld, Krankheitsnamen (+ Krankheit), „der“/„die“
const GLOBL_NO_MONEY := 4
const GLOBL_DISEASE_NAMES := 43
const GLOBL_ARTICLE_MALE := 253
const GLOBL_ARTICLE_FEMALE := 254
const SILVER := 10
const DUCAT := 100
## A74 modern: bleibende Krankheitsschäden (Name, Dukaten bzw. Name)
const TEXT_LASTING_PRICE := "%s ist gesund, trägt aber noch die Spuren einer schweren Krankheit. Ich kann sie tilgen – das kostet allerdings %d Dukaten. Einverstanden?"
const TEXT_LASTING_HEALED := "%s fühlt sich wieder so kräftig und gewandt wie vor der Krankheit."

## Nachtzuschlag für diesen Besuch
var late := false


func save_state() -> Dictionary:
	return {"late": late}


func restore(state: Dictionary) -> void:
	late = bool(state.get("late", false))

var healer: HealerData:
	get:
		return data as HealerData


func entered() -> void:
	late = _rules().is_late(World.clock.time_seconds)
	if late:
		await Ui.message(_text(TEXT_LATE))


func icons() -> Array[int]:
	var result := ICONS.duplicate()
	if healer != null and healer.cures_petrification:
		result.insert(result.size() - 1, ICON_PETRIFICATION)
	return result


func on_icon(icon: int) -> bool:
	match icon:
		ICON_WOUNDS:
			await treat_wounds()
		ICON_DISEASE:
			await treat_disease()
		ICON_POISON:
			await treat_poison()
		ICON_PETRIFICATION:
			if not healer.cures_petrification:
				return false
			await treat_petrification()
		_:
			return false
	return true


## Wunden behandeln
func treat_wounds() -> void:
	var hero := await _patient(false)
	if hero == null:
		return
	var rules := _rules()
	var price := rules.wound_price(healer, hero, late)
	if price == 0:
		await Ui.message(_text(TEXT_HEALTHY) % hero.character_name)
		return
	if not await _agree(_say(TEXT_WOUND_PRICE, [hero.genitive_name(), _silver(price)]), price):
		return
	GameState.rules.trade.pay(GameState.active(), price)
	var seconds := rules.heal_wounds(hero)
	await Ui.message(_text(TEXT_WOUNDS_HEALED) % hero.genitive_name())
	World.clock.advance(seconds)


## Krankheit heilen
func treat_disease() -> void:
	var hero := await _patient(true)
	if hero == null:
		return
	var rules := _rules()
	var price := rules.disease_price(healer, hero, late)
	if price == 0:
		if rules.lasting_damage_price(healer, hero, late) > 0:
			await treat_lasting_damage(hero)
			return
		await Ui.message(_text(TEXT_NO_DISEASE) % hero.character_name)
		return
	var disease := NltTexts.text("GLOBLTXT", GLOBL_DISEASE_NAMES + hero.active_disease())
	if not await _agree(_say(TEXT_DISEASE_PRICE, [hero.character_name, disease, _silver(price)]), price):
		return
	await _finish(rules.treat_disease(healer, hero), _text(TEXT_DISEASE_CURED) % hero.character_name, price)


## A74 modern (G21.1, Forum B-55): ohne laufende Krankheit bietet der Heiler an, die bleibenden Schäden zu heilen
func treat_lasting_damage(hero: Hero) -> void:
	var rules := _rules()
	var price := rules.lasting_damage_price(healer, hero, late)
	@warning_ignore("integer_division")
	if not await _agree(I18n.t(TEXT_LASTING_PRICE) % [hero.character_name, price / DUCAT], price):
		return
	rules.heal_lasting_damage(hero)
	await _finish(true, I18n.t(TEXT_LASTING_HEALED) % hero.character_name, price)


## Gift neutralisieren
func treat_poison() -> void:
	var hero := await _patient(true)
	if hero == null:
		return
	var rules := _rules()
	var price := rules.poison_price(healer, hero, late)
	if price == 0:
		await Ui.message(_text(TEXT_NOT_POISONED) % hero.character_name)
		return
	if not await _agree(_say(TEXT_POISON_PRICE, [_silver(price), hero.character_name]), price):
		return
	await _finish(rules.treat_poison(healer, hero), _text(TEXT_POISON_CURED) % hero.character_name, price)


## Entsteinern
func treat_petrification() -> void:
	var hero := await choose_hero(_text(TEXT_WHO))
	if hero == null:
		return
	if hero.dead:
		await Ui.message(_text(TEXT_DEAD))
		return
	if not hero.petrified:
		await Ui.message(_text(TEXT_NOT_PETRIFIED) % hero.character_name)
		return
	var rules := _rules()
	var price := rules.petrification_price(healer, late)
	if not await _agree(_say(TEXT_PETRIFICATION_PRICE, [_silver(price), hero.character_name]), price):
		return
	await _finish(rules.treat_petrification(healer, hero), _text(TEXT_PETRIFICATION_CURED) % hero.character_name, price)


## Wer behandelt werden soll; versteinert (HEALER 31) oder tot (15) geht nicht. Den zweiten Platzhalter
## von HEALER 31 füllt das Original bei Wunden mit „er“/„sie“, bei Krankheit und Gift mit „der“/„die“.
func _patient(article: bool) -> Hero:
	var hero := await choose_hero(_text(TEXT_WHO))
	if hero == null:
		return null
	if hero.petrified:
		var female := hero.uses_female_forms()
		var who := NltTexts.text("GLOBLTXT", GLOBL_ARTICLE_FEMALE if female else GLOBL_ARTICLE_MALE) if article \
				else hero.pronoun()
		await Ui.message(_text(TEXT_PETRIFIED) % [hero.character_name, who])
		return null
	if hero.dead:
		await Ui.message(_text(TEXT_DEAD))
		return null
	return hero


## Rückfrage mit Preis; reicht das Geld nicht, GLOBL 4
func _agree(question: String, price: int) -> bool:
	if not await Ui.confirm(question):
		return false
	if price > GameState.active().money_heller:
		await Ui.message(NltTexts.text("GLOBLTXT", GLOBL_NO_MONEY))
		return false
	return true


## Ergebnis einer Behandlung: Text, eine Stunde, zahlen (misslungen den halben Preis, HEALER 14)
func _finish(cured: bool, cured_text: String, price: int) -> void:
	var rules := _rules()
	await Ui.message(cured_text if cured else _text(TEXT_FAILED))
	World.clock.advance(rules.treatment_seconds())
	GameState.rules.trade.pay(GameState.active(), price if cured else rules.failed_price(price))


func _rules() -> HealerRules:
	return GameState.rules.healer


func _text(index: int) -> String:
	return NltTexts.text(HEALER, index)


## Preis in Silberstücken für die Texte (ganzzahlig wie im Original)
func _silver(heller: int) -> int:
	@warning_ignore("integer_division")
	return heller / SILVER


## Text mit den C-Formaten des Originals (`%ld`)
func _say(index: int, args: Array) -> String:
	return NltTexts.format(_text(index), args)
