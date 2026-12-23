class_name BrothelDSA2
extends BrothelRules
## Bordelle nach DSA2 (`docs/regeln/GEBAEUDE.md` 7, Bordellmenü):
## - Beim Hereinkommen nennt die Puffmutter 10 Dukaten + Aufschlag je Kopf; wer ablehnt,
##   geht. Gezahlt wird für die marschfähigen Helden.
## - Amüsieren: eine Stunde, danach satt und ohne Durst. A22: kostet ein Zehntel.
## - Übernachten: satt, Schlaf bis 8 Uhr mit der Schlafqualität Stunden · (100 + Zuschlag
##   des Hauses)/100; A23: die Stunden als 32 − Stunde auch nach Mitternacht.
## - Danach zahlen; reicht das Geld nicht, 2–4 LE Prügel und Hausverbot. Wer mit
##   Hausverbot wiederkommt, bekommt 1–2 LE.

const BASE_DUCATS := 10
const DUCAT := 100
const SILVER := 10
const WAKE_HOUR := 8
## Stundenformel des Originals: 8 bzw. 32 minus die Stunde
const NEXT_DAY_HOURS := 32
const SAME_DAY_HOURS := 8
const AMUSE_SECONDS := Clock.HOUR_SECONDS
const FULL := 100
const BEATING := Vector2i(2, 4)
const THROWN_OUT := Vector2i(1, 2)


func price_per_head(brothel: BrothelData) -> int:
	@warning_ignore("integer_division")
	return BASE_DUCATS + BASE_DUCATS * brothel.price_percent / 100


## Der Preis je Kopf · 10 · Marschfähige, mit Übernachtung noch einmal · 10 (Heller)
func price(brothel: BrothelData, party: Party, overnight: bool) -> int:
	var amount := price_per_head(brothel) * SILVER * party.able_members().size()
	if overnight or not Settings.rules.brothel_amuse_tenth:
		amount *= SILVER
	return amount


func amuse(party: Party) -> int:
	needs.feed_group(party.members, FULL, FULL)
	return AMUSE_SECONDS


func go_to_bed(party: Party) -> void:
	needs.feed_group(party.members, FULL, FULL)


func night(brothel: BrothelData, party: Party, hour: int, messages: Array[String]) -> void:
	rest.sleep_group(party.members, sleep_quality(brothel, hour), 0, messages)
	needs.feed_group(party.members, FULL, FULL)


## Stunden · (100 + Zuschlag des Hauses)/100
func sleep_quality(brothel: BrothelData, hour: int) -> int:
	var hours := _hours(hour)
	@warning_ignore("integer_division")
	return hours + hours * brothel.regeneration_bonus / 100


func wake_hour() -> int:
	return WAKE_HOUR


func pay(brothel: BrothelData, party: Party, amount: int, messages: Array[String]) -> bool:
	if amount > party.money_heller:
		GameState.world.banned_brothels[brothel.index] = true
		conditions.damage_group(party.members, BEATING, messages)
		return false
	trade.pay(party, amount)
	return true


func is_banned(brothel: BrothelData) -> bool:
	return GameState.world.banned_brothels.has(brothel.index)


func thrown_out(party: Party, messages: Array[String]) -> void:
	conditions.damage_group(party.members, THROWN_OUT, messages)


## Schlafstunden: Original `(−Stunde > 8 ? 8 : 32) − Stunde`, also immer 32 − Stunde (A23)
func _hours(hour: int) -> int:
	if Settings.rules.brothel_hours_after_midnight or hour >= WAKE_HOUR:
		return NEXT_DAY_HOURS - hour
	return SAME_DAY_HOURS - hour
