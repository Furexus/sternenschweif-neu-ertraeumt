class_name ItemRules
extends RefCounted
## Schnittstelle der Gegenstandsregeln (`Ruleset.items`, G2.6): was auf welchen Körperplatz darf,
## Anschauen, Benutzen, Essen und Trinken, Wurfgegenstände im Kampf, Licht, das mit der Zeit
## abbrennt. Die Gegenstände selbst sind Daten (`Item` und Unterklassen); was ein Exemplar im
## Inventar trägt (Anwendungen in `Hero.*_counts`, Brenndauer, angehängte Schlüssel), ändern nur diese
## Regeln. Die Umsetzung für DSA2 ist `ItemsDSA2`.

var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


# --- Körperplätze --------------------------------------------------------------------------------

## Höchstens so viele Stück auf einem Platz
func max_stack() -> int:
	_missing("max_stack")
	return 99


## Meldung, wenn `item` nicht auf den Körperplatz `slot_name` von `hero` darf; "" = erlaubt.
## `other_hand`: was nach dem Zug in der anderen Hand liegt.
func body_slot_error(_hero: Hero, _item: Item, _slot_name: String, _other_hand: Item) -> String:
	_missing("body_slot_error")
	return ""


# --- Anschauen, Benutzen, Essen ------------------------------------------------------------------

## Der Text zum Anschauen von `count` Stück `item` im Besitz von `hero`
func examine(_hero: Hero, _item: Item, _count := 1, _slot_name := "") -> String:
	_missing("examine")
	return ""


## Gegenstand auf `slot_name` benutzen, mit allen Rückfragen und Meldungen. `target_slot`: der
## Platz eines zweiten Gegenstands, auf den er angewandt wird (Fackel an Laterne, Schlüssel an
## Schlüsselbund), sonst "". `ui`: die Fenster dafür (`message`, `confirm`, `choose` wie `Ui`, das
## ohne Angabe gilt); der Kampf reicht seine Hinweise durch, Prüfungen ein Double. `in_fight`: im
## Kampfbildschirm.
func use(_hero: Hero, _slot_name: String, _target_slot := "", _ui: Object = null,
		_in_fight := false) -> void:
	_missing("use")


## Gegenstand essen bzw. trinken; `owner` trägt ihn (ohne Angabe der Held selbst). Liefert die
## Meldung, die Rückgabe kann leer sein.
func consume(_hero: Hero, _slot_name: String, _owner: Hero = null) -> String:
	_missing("consume")
	return ""


## Wird der Gegenstand im Kampf auf ein Ziel geworfen?
func is_throwable(_item: Item) -> bool:
	_missing("is_throwable")
	return false


## Wurfgegenstand trifft `target` im Kampf: {"text", "damage"}; den Schaden zieht der Kampf ab
func throw_effect(_item: Item, _target: FightFigure) -> Dictionary:
	_missing("throw_effect")
	return {"text": "", "damage": 0}


# --- Besitz und Zeit -----------------------------------------------------------------------------

## Trägt der Held den Gegenstand, auch an einem Behälter wie dem Schlüsselbund (Türen, Truhen)?
func carries(_hero: Hero, _item_index: int) -> bool:
	_missing("carries")
	return false


## Bis zu `count` Stück `item` ins Gepäck von `hero` legen (Kauf, Beute, Fund); liefert, wie viele
## er genommen hat (Platz, Traglast)
func give(_hero: Hero, _item: Item, _count := 1) -> int:
	_missing("give")
	return 0


## Wie `give`, verteilt auf die Helden der Gruppe der Reihe nach
func give_group(_heroes: Array[Hero], _item: Item, _count := 1) -> int:
	_missing("give_group")
	return 0


## Ein Fund an den Handelnden: erst `finder`, dann die übrigen Helden der Reihe nach; {"given": n, "passed": bool}
func give_finder(_finder: Hero, _heroes: Array[Hero], _item: Item, _count := 1) -> Dictionary:
	_missing("give_finder")
	return {"given": 0, "passed": false}


## Genau dieses Exemplar (mit seinem Zustand) und `charges` Anwendungen dem ersten Helden geben, der es tragen kann
## (Lagerhaus, F57); false, wenn keiner Platz hat
func give_instance(_heroes: Array[Hero], _item: Item, _charges: int) -> bool:
	_missing("give_instance")
	return false


## Stückzahl bzw. Anwendungen eines Exemplars, das neu ins Gepäck kommt (Kauf, Beute, Fund)
func initial_count(_item: Item) -> int:
	_missing("initial_count")
	return 1


## Abstand der Zeitschritte für Gegenstände in Spielsekunden (Licht brennt ab)
func time_step_seconds() -> int:
	_missing("time_step_seconds")
	return 900


## Ein Zeitschritt für das Gepäck des Helden
func time_step(_hero: Hero) -> void:
	_missing("time_step")


## Rüstung am Platz `slot_name` um `amount` abnutzen (Ignifaxius auf einen Helden), höchstens bis
## ihr Schutz 0 ist; der RS des Helden sinkt mit
func wear_armour(_hero: Hero, _slot_name: String, _amount: int) -> void:
	_missing("wear_armour")


## Eigenes Exemplar des Gegenstands auf `slot_name`, damit sich sein Zustand ändern lässt
func own(_hero: Hero, _slot_name: String) -> Item:
	_missing("own")
	return null


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
