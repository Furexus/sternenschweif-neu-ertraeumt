class_name BrothelService
extends BuildingService
## Die Dienste im Bordell (Fahrplan G7.5, Bordellmenü, `docs/regeln/GEBAEUDE.md` 7): Gleich an
## der Tür nennt die Puffmutter den Preis (BROTHEL 4); wer ablehnt (6), geht wieder. Dann Amüsieren
## (Icon 60) oder Übernachten (17); danach wird gezahlt, und die Gruppe ist wieder auf der Straße.
## Regeln aus `GameState.rules.brothel`.

const BROTHEL := "BROTHEL"
const ICON_AMUSE := 60
const ICON_NIGHT := 17
## BROTHEL.LTX
const TEXT_PRICE := 4
const TEXT_ACCEPT := 5
const TEXT_DECLINE := 6
const TEXT_BANNED := 7
const TEXT_AMUSED := 8
const TEXT_NIGHT := 9
const TEXT_UNPAID := 10
const TEXT_PAID := 11

var brothel: BrothelData:
	get:
		return data as BrothelData


## Hausverbot: BROTHEL 7 und 1–2 LE
func may_enter() -> bool:
	var rules := _rules()
	if brothel == null or not rules.is_banned(brothel):
		return true
	await Ui.message(_text(TEXT_BANNED))
	var messages: Array[String] = []
	rules.thrown_out(GameState.active(), messages)
	await _show(messages)
	return false


## Der Preis an der Tür; ablehnen heißt gehen
func entered() -> void:
	var question := NltTexts.format(_text(TEXT_PRICE), [_rules().price_per_head(brothel)])
	if await Ui.choose(question, [_text(TEXT_ACCEPT), _text(TEXT_DECLINE)]) != 0:
		wants_leave = true


func on_icon(icon: int) -> bool:
	match icon:
		ICON_AMUSE:
			await amuse()
		ICON_NIGHT:
			await stay_overnight()
		_:
			return false
	return true


## Ein Stündchen
func amuse() -> void:
	var party := GameState.active()
	var seconds := _rules().amuse(party)
	await Ui.message(_text(TEXT_AMUSED))
	World.clock.advance(seconds)
	await _pay(false)


## Eine heiße Nacht bis 8 Uhr
func stay_overnight() -> void:
	var rules := _rules()
	var party := GameState.active()
	var hour := World.clock.hour()
	rules.go_to_bed(party)
	await Ui.message(_text(TEXT_NIGHT))
	var morning := rules.wake_hour() * Clock.HOUR_SECONDS
	World.clock.advance(posmod(morning - World.clock.time_seconds, Clock.DAY_SECONDS))
	var messages: Array[String] = []
	rules.night(brothel, party, hour, messages)
	await _show(messages)
	await _pay(true)


## Zahlen: BROTHEL 11, sonst BROTHEL 10 mit Prügel und Hausverbot; danach hinaus
func _pay(overnight: bool) -> void:
	var rules := _rules()
	var party := GameState.active()
	var price := rules.price(brothel, party, overnight)
	var messages: Array[String] = []
	if rules.pay(brothel, party, price, messages):
		await Ui.message(NltTexts.format(_text(TEXT_PAID), [GameState.rules.trade.money_text(price)]))
	else:
		await Ui.message(_text(TEXT_UNPAID))
		await _show(messages)
	wants_leave = true


func _show(messages: Array[String]) -> void:
	if not messages.is_empty():
		await Ui.message("\n".join(messages))


func _rules() -> BrothelRules:
	return GameState.rules.brothel


func _text(index: int) -> String:
	return NltTexts.text(BROTHEL, index)
