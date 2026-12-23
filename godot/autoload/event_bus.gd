extends Node
## Autoload `EventBus`: nur Signale, keine Logik (`docs/GODOT_FAHRPLAN.md` 2.2). Lose
## Kopplung zwischen Systemen: Wer etwas meldet, muss nicht wissen, wer zuhoert.

## Eine Meldung an den Spieler (Originaltext), z. B. aus dem Gift- oder Krankheitsverlauf
@warning_ignore("unused_signal")
signal message(text: String)

## Das Inventar eines Helden hat sich geaendert (aufgenommen, abgegeben, weggeworfen, verbraucht,
## verschoben); `Hero.set_slot` meldet jede Aenderung, die Bewegungspunkte stimmen dann schon
@warning_ignore("unused_signal")
signal inventory_changed(hero: Hero)

## Ein tollwuetiger Held hat einen Anfall (`ConditionsDSA2.daily`); `World/Conditions` laesst die
## Gruppe eingreifen (`RabiesAttack`)
@warning_ignore("unused_signal")
signal rabies_attack(hero: Hero)

## Transversalis (`MagicDSA2`): die Gruppe steht wieder am Eingang des Orts; der Erkundungsmodus lädt
## die Karte neu
@warning_ignore("unused_signal")
signal party_to_entrance()

## Das Spiel ist zu Ende (Gefangenschaft, Gruppe tot, Salamanderstein verloren, Ingramosch tot); `reason` wie
## `GameOver.Reason`, den Bildschirm zeigt `GameOver` (G13.2)
@warning_ignore("unused_signal")
signal game_over(reason: int)

## Das Spiel ist gewonnen: das Outro ist gelaufen (Ereignis FN1-2, Ende `game_won`, G13.3)
@warning_ignore("unused_signal")
signal game_won()

## Die Gunst eines Gottes hat sich geändert (`WorldState.change_favour`; Würfelprotokoll `RollLog`)
signal favour_changed(god: int, amount: int, value: int)
## Tagebuch-Auslöser (`DiarySystem`, G6.7): ein Held hat einen Gegenstand bekommen (Ereignis, Truhe, Kauf, Beute –
## nicht beim Umpacken; im Original `item_handover`, Tagebuch nur für die Gegenstände aus I_ENTRY.DAT, einmal)
@warning_ignore("unused_signal")
signal item_received(hero: Hero, item_index: int)

## Ein Held ist eine Stufe aufgestiegen (`AdvancementRules.begin`, Stufe und AP sind schon neu)
@warning_ignore("unused_signal")
signal level_reached(hero: Hero)

## Ein Held hat Abenteuerpunkte dazubekommen (`Hero.adventure_points`); `LevelUpSystem` prüft den Aufstieg
@warning_ignore("unused_signal")
signal adventure_points_gained(hero: Hero)

## Ein Held ist außerhalb des Kampfs gestorben (`ConditionsDSA2.damage`)
@warning_ignore("unused_signal")
signal hero_died(hero: Hero)

## Im Gespräch die letzte Antwort fürs Tagebuch notiert (Buchsymbol bzw. Gesprächs-Optionen); `topic` = Name des
## Stichworts, leer bei Dialogbäumen
@warning_ignore("unused_signal")
signal dialog_noted(partner: String, topic: String, answer: String)

## Die Gruppe hat eine Stadt über die Reise betreten (`TravelPlaces.enter_at`; `map` = Stadtkarte)
@warning_ignore("unused_signal")
signal town_entered(map: String)


## Dienste der Ereignisschicht (G18.10, S5; `EventServices`): Name → Callable. Regeln und Weltsysteme rufen die
## Ereignisschicht nicht selbst, sie fragen mit `await request(...)` und warten auf das Ergebnis
var _services := {}
const SERVICES := "res://events/event_services.gd"


func provide(service: StringName, callable: Callable) -> void:
	_services[service] = callable


## Dienst `service` mit `args` ausführen und abwarten; ohne angemeldeten Dienst eine Warnung und null
func request(service: StringName, args: Array = []) -> Variant:
	if _services.is_empty():
		# die einzige Stelle, an der die Ereignisschicht erst bei Bedarf geladen wird: ein fester Verweis aus einem frühen
		# Autoload zöge beim Start `World` über die Ereignisse nach (Ladezyklus)
		load(SERVICES).install()
	var callable: Callable = _services.get(service, Callable())
	if not callable.is_valid():
		push_warning("EventBus: kein Dienst %s angemeldet" % service)
		return null
	return await callable.callv(args)
