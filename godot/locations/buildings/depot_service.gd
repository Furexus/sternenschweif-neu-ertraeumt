class_name DepotService
extends BuildingService
## Die Dienste im Lagerhaus (Fahrplan G7.5, Lagerhausmenü, `docs/regeln/GEBAEUDE.md` 6): Es
## gibt drei Lagerhäuser (DEPOT 31–33), jedes mit eigenem Bestand (`DepotStock`). Offen von 8 bis 18
## Uhr (sonst DEPOT 0, zum Feierabend DEPOT 34). Beim Hereinkommen Unglücke und Lagerkosten
## (`GameState.rules.depot`); dann Einlagern (Icon 48, `DepositDeal`) und Abholen (49,
## `WithdrawDeal`) im Ladenbildschirm, vorher 1 Dukat in der Kasse (DEPOT 8).
##
## Noch nicht: den Verwalter ansprechen (Gespräche 0x9D–0x9F, G6); die Bilder des abgebrannten und
## des geplünderten Hauses (DEPOT3, DEPOT2) zu DEPOT 5/6.

const DEPOT := "DEPOT"
const ICON_DEPOSIT := 48
const ICON_WITHDRAW := 49
const TEXT_CLOSED := 0
const TEXT_BURNED := 5
const TEXT_PLUNDERED := 6
const TEXT_REOPENED := 7
const TEXT_NO_FEE := 8
const TEXT_DEBTS := 17
const TEXT_RUINS := 25
const TEXT_CLOSED_DOWN := 26
const TEXT_CLOSING := 34
const TEXT_FEES_PAID := 37
const VISIT_TEXTS := {DepotRules.Visit.BURNED: TEXT_BURNED, DepotRules.Visit.PLUNDERED: TEXT_PLUNDERED,
	DepotRules.Visit.RUINS: TEXT_RUINS, DepotRules.Visit.CLOSED_DOWN: TEXT_CLOSED_DOWN,
	DepotRules.Visit.REOPENED: TEXT_REOPENED}

const PICTURES := {DepotRules.Visit.BURNED: "DEPOT3", DepotRules.Visit.PLUNDERED: "DEPOT2"}

## Welches Lagerhaus (1–3)
var number := 0
## Der Bildschirm des Hauses, der Einlagern und Abholen zeigt
var screen: BuildingScreen


func _init(depot_number: int) -> void:
	super(null)
	number = depot_number


## Unglück, Trümmer, Öffnungszeit, Lagerkosten
func may_enter() -> bool:
	var rules := _rules()
	var visit := rules.visit(number)
	if VISIT_TEXTS.has(visit):
		# frisches Unglück mit seinem Bild: DEPOT3 abgebrannt, DEPOT2 geplündert
		var picture: String = PICTURES.get(visit, "")
		if not picture.is_empty():
			screen.show_picture(picture)
		await Ui.message(_text(VISIT_TEXTS[visit]))
		if not picture.is_empty():
			screen.hide_picture()
		if visit != DepotRules.Visit.REOPENED:
			return false
	if not rules.is_open(World.clock.time_seconds):
		await Ui.message(_text(TEXT_CLOSED))
		return false
	var fees := rules.fees(number)
	if fees == 0:
		return true
	var party := GameState.active()
	var amount := GameState.rules.trade.money_text(fees)
	if fees > party.money_heller:
		await Ui.message(NltTexts.format(_text(TEXT_DEBTS), [amount]))
		return false
	await Ui.message(NltTexts.format(_text(TEXT_FEES_PAID), [amount]))
	rules.settle_fees(number, party)
	return true


func on_icon(icon: int) -> bool:
	match icon:
		ICON_DEPOSIT:
			if GameState.active().money_heller < _rules().handling_fee():
				await Ui.message(_text(TEXT_NO_FEE))
			else:
				await screen.open_deal(DepositDeal.new(number))
		ICON_WITHDRAW:
			await screen.open_deal(WithdrawDeal.new(number))
		_:
			return false
	if screen.visible and not _rules().is_open(World.clock.time_seconds):
		await Ui.message(_text(TEXT_CLOSING))
		wants_leave = true
	return true


func _rules() -> DepotRules:
	return GameState.rules.depot


func _text(index: int) -> String:
	return NltTexts.text(DEPOT, index)
