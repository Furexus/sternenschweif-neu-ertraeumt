class_name SmithService
extends BuildingService
## Die Dienste in der Schmiede (Fahrplan G7.5, Schmiedemenü, `docs/regeln/GEBAEUDE.md` 3):
## Offen von 6 bis 20 Uhr (sonst SMITH 0), Hausverbot SMITH 36, in Schmiede 1 keine Elfen (SMITH 35).
## „Reparatur“ (Icon 18): Hat der Schmied ein Stück in Arbeit, gibt er es nach 6 Stunden zurück
## (SMITH 6), vorher „kommt später wieder“ (SMITH 5); sonst der Reparaturbildschirm (`RepairDeal` im
## `ShopScreen`) und eine halbe Stunde. Zum Feierabend schiebt der Schmied die Gruppe hinaus (SMITH 42).
##
## Noch nicht: mit dem Schmied reden (Gespräche, G6).

const SMITH := "SMITH"
const ICON_REPAIR := 18
const TEXT_CLOSED := 0
const TEXT_LATER := 5
const TEXT_RETURNED := 6
const TEXT_NO_ELVES := 35
const TEXT_BANNED := 36
const TEXT_SMITH := 38
const TEXT_SMITH_CAPITAL := 40
const TEXT_CLOSING := 42
const REPAIR_SECONDS := 30 * 60

## Der Bildschirm des Hauses, der den Reparaturbildschirm zeigt
var screen: BuildingScreen

var smith: SmithData:
	get:
		return data as SmithData


func may_enter() -> bool:
	var rules := _rules()
	if not rules.is_open(World.clock.time_seconds):
		await Ui.message(_text(TEXT_CLOSED))
		return false
	if rules.is_banned(smith):
		await Ui.message(_text(TEXT_BANNED))
		return false
	if rules.refuses(smith, GameState.active()):
		# mit dem Bild der Schmiede und dem Klang 0x97
		screen.show_picture(BuildingScreen.bob_name_for(BuildingEntrance.Type.SMITH, smith))
		Audio.play_fx(Fx.SPELL_HERO)
		await Ui.message(_text(TEXT_NO_ELVES))
		screen.hide_picture()
		return false
	return true


func on_icon(icon: int) -> bool:
	if icon != ICON_REPAIR:
		return false
	var rules := _rules()
	if rules.has_work(smith):
		await _collect()
	else:
		await screen.open_deal(RepairDeal.new(smith))
		World.clock.advance(REPAIR_SECONDS)
		if not screen.visible:
			return true
	await closing_time()
	return true


## Feierabend: nach 20 Uhr hinaus
func closing_time() -> void:
	if wants_leave or _rules().is_open(World.clock.time_seconds):
		return
	await Ui.message(NltTexts.format(_text(TEXT_CLOSING), [_smith(TEXT_SMITH), _pronoun()]))
	wants_leave = true


## Das Stück aus der Werkstatt
func _collect() -> void:
	var rules := _rules()
	if not rules.is_ready(smith):
		await Ui.message(NltTexts.format(_text(TEXT_LATER), [_smith(TEXT_SMITH)]))
		return
	var item := rules.take_back(smith, GameState.active())
	if item != null:
		await Ui.message(NltTexts.format(_text(TEXT_RETURNED), [_smith(TEXT_SMITH_CAPITAL),
			item.with_article(Item.Case.ACCUSATIVE, true)]))


func _smith(base: int) -> String:
	return _text(base + (1 if smith.owner_gender == BuildingData.OwnerGender.FEMALE else 0))


func _pronoun() -> String:
	return "sie" if smith.owner_gender == BuildingData.OwnerGender.FEMALE else "er"


func _rules() -> SmithRules:
	return GameState.rules.smith


func _text(index: int) -> String:
	return NltTexts.text(SMITH, index)
