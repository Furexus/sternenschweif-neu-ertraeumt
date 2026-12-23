class_name TavernRules
extends RefCounted
## Schnittstelle der Tavernen (`Ruleset.tavern`, G7.4): Öffnungszeiten, Gäste, Bier, Wein, Essen,
## Zeche, Zechen und Rausch, eine Runde ausgeben, Platz wechseln, Hausverbot. Das Menü baut
## `TavernService` darauf, ein Besuch steht in `Visit`. Die Umsetzung für DSA2 ist `TavernDSA2`.

## Wo die Gruppe sitzt
enum Seat { NONE, COUNTER, FREE_TABLE, OCCUPIED_TABLE }
## Was auf die Zeche kommt
enum Drink { BEER, WINE, MILK = 4 }

## Ein Besuch (im Original die Tavernenstruktur, nicht gespeichert)
class Visit:
	var tavern: TavernData
	var seat := Seat.NONE
	## Runden bisher: erschweren die Zechen-Probe, Essen senkt sie
	var rounds := 0
	## Platzwechsel: ab dem dritten fällt es auf, beim fünften ist Schluss
	var seat_changes := 0
	## bezahlte Runden: +1 je bezahlter Runde; erst gedrückt und doch gezahlt: −1 bzw. weitere −2.
	## Ein Wirtsgespräch fragt „mindestens zwei“ ab (Kuslik in Gashok, Formelwert `tmp_tavern_rounds_paid`)
	var rounds_paid := 0
	## offene Zeche in Hellern, bezahlt beim Gehen
	var bill := 0
	## andere Gäste 1–3
	var crowd := 1
	## die Gruppe ist draußen (hinausgeworfen, betrunken, Sperrstunde)
	var over := false

	func _init(data: TavernData) -> void:
		tavern = data


var dice: Dice
var checks: CheckRules
var conditions: ConditionRules
var trade: TradeRules
var needs: NeedsRules


func _init(ruleset_dice: Dice, ruleset_checks: CheckRules, ruleset_conditions: ConditionRules,
		ruleset_trade: TradeRules, ruleset_needs: NeedsRules) -> void:
	dice = ruleset_dice
	checks = ruleset_checks
	conditions = ruleset_conditions
	trade = ruleset_trade
	needs = ruleset_needs


## Schenkt keinen Alkohol aus (Gashok)?
func is_teetotal(_tavern: TavernData) -> bool:
	return false


## Nur verdünnter Wein, kein Essen (Belagerung)?
func is_siege(_tavern: TavernData) -> bool:
	return false


## Ein Text der Taverne mit dem Wirt bzw. der Wirtin eingesetzt
func text(_visit: Visit, _index: int) -> String:
	_missing("text")
	return ""


## Setzen sich Reisende zu der Gruppe? Nur am freien Tisch, mit der Wahrscheinlichkeit der Taverne
func travellers_arrive(_visit: Visit) -> bool:
	_missing("travellers_arrive")
	return false


## Hat die Taverne um `hour` Uhr zu? Dann die Nummer des Schilds (TAVERN.LTX), sonst −1
func closed_text(_tavern: TavernData, _hour: int) -> int:
	_missing("closed_text")
	return -1


## Ist um `hour` Uhr Sperrstunde (der Wirt schließt, die Zeche wird fällig)?
func closing_time(_tavern: TavernData, _hour: int) -> bool:
	_missing("closing_time")
	return false


## Wie viele andere Gäste gerade da sind (1–3) um `seconds` nach Mitternacht
func crowd(_tavern: TavernData, _seconds: int) -> int:
	_missing("crowd")
	return 1


## Bedient die Taverne die Gruppe nicht (Hausverbot, Zwerge)? Dann der Text, sonst −1
func refusal_text(_tavern: TavernData, _party: Party) -> int:
	_missing("refusal_text")
	return -1


func ban(_tavern: TavernData) -> void:
	_missing("ban")


## Bier bzw. Wein für die Gruppe: Durst sinkt, die Zeche wächst, die Zechen-Probe; Meldungen nach
## `messages`
func serve(_visit: Visit, _party: Party, _drink: Drink, _messages: Array[String]) -> void:
	_missing("serve")


## Das erste Bier gleich an der Tür (nur Zeche und Zechen)
func serve_at_door(_visit: Visit, _party: Party, _messages: Array[String]) -> void:
	_missing("serve_at_door")


## Essen für die Gruppe: Preis in Silber
func meal_price(_party: Party, _tavern: TavernData) -> int:
	_missing("meal_price")
	return 0


## Die Gruppe isst (wird gleich bezahlt); liefert die Meldung. Reicht das Geld nicht, ist sie
## Zechpreller (`Visit.over`).
func eat(_visit: Visit, _party: Party, _messages: Array[String]) -> void:
	_missing("eat")


## Preis einer Runde für das ganze Lokal in Silber (würfelt)
func round_price(_visit: Visit) -> int:
	_missing("round_price")
	return 0


## Eine Runde bezahlen (`silver`)
func pay_round(_visit: Visit, _party: Party, _silver: int, _messages: Array[String]) -> void:
	_missing("pay_round")


## Die Runde doch noch zahlen, nachdem es still geworden ist
func pay_round_late(_visit: Visit, _party: Party, _silver: int, _messages: Array[String]) -> void:
	_missing("pay_round_late")


## Eine angekündigte Runde nicht zahlen: fliehen (true) oder sich herausreden; Prügel, Hausverbot
func refuse_round(_visit: Visit, _party: Party, _flee: bool) -> void:
	_missing("refuse_round")


## Was dabei geschieht (fliehen bzw. herausreden)
func refuse_text(_flee: bool) -> String:
	_missing("refuse_text")
	return ""


## A97 (T-05): Kann die Gruppe hier heute noch eine Runde erschnorren (nicht in Gashok und im belagerten Lowangen)?
func can_charm_round(_visit: Visit) -> bool:
	return false


## A97 (T-05): `hero` versucht, mit Betören eine Runde zu erschnorren; true, wenn es gelingt (dann ist der Ärger im
## Gespräch `host_dialog` mit dem Wirt vergessen). Meldungen nach `messages`
func charm_round(_visit: Visit, _party: Party, _hero: Hero, _host_dialog: StringName, _messages: Array[String]) -> bool:
	_missing("charm_round")
	return false


## Platz wechseln; liefert die Meldung (TAVERN.LTX-Nummer)
func change_seat(_visit: Visit, _seat: Seat, _party: Party) -> int:
	_missing("change_seat")
	return -1


## Die Zeche beim Gehen zahlen; false, wenn das Geld nicht reicht (Zechpreller). Meldung nach
## `messages`
func pay_bill(_visit: Visit, _party: Party, _messages: Array[String]) -> bool:
	_missing("pay_bill")
	return false


## Sperrstunde: der Wirt schließt, die Zeche wird fällig
func close(_visit: Visit, _party: Party, _messages: Array[String]) -> void:
	_missing("close")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
