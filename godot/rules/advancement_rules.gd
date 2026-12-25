class_name AdvancementRules
extends RefCounted
## Schnittstelle des Stufenaufstiegs (`Ruleset.advancement`, G2.2): AP-Grenzen, Eigenschaften,
## LE/AE, MR und Steigerungsversuche für Talente und Zauber. Ohne Oberfläche: Wo der Spieler wählt,
## übergibt der Aufrufer die Wahl; jede Wahl gibt es auch als Computerverteilung. Ein Aufstieg
## läuft über eine `Session` (die Zähler je Talent und Zauber gelten nur für diesen Aufstieg).
## Die Umsetzung für DSA2 ist `AdvancementDSA2`.

## Ergebnis eines Steigerungsversuchs
enum Result {
	INCREASED,          ## gelungen, Wert +1
	FAILED,             ## Versuch verbraucht, nicht gelungen
	LIMIT_REACHED,      ## schon so oft gesteigert, wie diese Stufe erlaubt
	TOO_MANY_FAILURES,  ## drei Fehlversuche hintereinander
	NO_INCREASES,       ## keine Versuche mehr übrig
}


## Ein laufender Aufstieg eines Helden
class Session extends RefCounted:
	var hero: Hero
	## Computerverteilung (sonst wählt der Spieler)
	var automatic := false
	## Talent- bzw. Zaubername → Vector2i(Fehlversuche hintereinander, Steigerungen)
	var skill_counters := {}
	var spell_counters := {}
	## Aufstiege, die sich die Zähler teilen (`Hero.level_counter_levels`): Grenze je Eintrag × levels
	var levels := 1

	func _init(session_hero: Hero, session_automatic: bool) -> void:
		hero = session_hero
		automatic = session_automatic


var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


## So viele AP braucht Stufe `level`
func ap_threshold(_level: int) -> int:
	return _missing("ap_threshold")


## Steht für den Helden ein Aufstieg an?
func level_due(_hero: Hero) -> bool:
	_missing("level_due")
	return false


## Alle erreichten Stufen sofort aufsteigen (Stufe +1, Tagebuch); die Schritte bleiben am Helden offen
## (`Hero.open_*`), im Anfängermodus verteilt sie gleich der Computer. Liefert die Zahl der neuen Stufen.
func advance(_hero: Hero) -> int:
	_missing("advance")
	return 0


## Offene Schritte durch den Computer: Eigenschaften mit LE/AE, Talentversuche mit übrigen AT/PA-Punkten, Zauberversuche. Was der Spieler schon
## selbst verteilt hat, bleibt und zählt als verbraucht
func complete_automatically(_hero: Hero, _attributes := true, _skills := true, _spells := true) -> void:
	_missing("complete_automatically")


## Einen übrigen Punkt des Nahkampftalents auf AT bzw. PA legen; er lässt sich wieder wegnehmen, bis der Aufstieg erledigt ist
func place_weapon_point(_hero: Hero, _weapon_type: Hero.WeaponType, _to_attack: bool) -> bool:
	_missing("place_weapon_point")
	return false


## Liegt auf AT bzw. PA ein Punkt aus dem laufenden Aufstieg?
func can_take_weapon_point(_hero: Hero, _weapon_type: Hero.WeaponType, _from_attack: bool) -> bool:
	return false


## Einen solchen Punkt zurücknehmen: Er ist wieder übrig
func take_weapon_point(_hero: Hero, _weapon_type: Hero.WeaponType, _from_attack: bool) -> bool:
	_missing("take_weapon_point")
	return false


## Die verteilten Punkte festschreiben, wenn am Helden nichts mehr offen ist
func settle_weapon_points(hero: Hero) -> void:
	if not has_open_steps(hero) and hero.open_weapon_total() == 0:
		hero.movable_weapon_points.clear()


## Sitzung mit den gespeicherten Zählern des laufenden Aufstiegs (für einzelne Schritte im Inventar)
func session_for(hero: Hero, automatic := false) -> Session:
	var session := Session.new(hero, automatic)
	session.skill_counters = hero.level_skill_counters
	session.spell_counters = hero.level_spell_counters
	session.levels = maxi(1, hero.level_counter_levels)
	return session


## Kann der Talent- bzw. Zaubereintrag `key` gerade einen Steigerungsversuch bekommen? (Versuche übrig, im laufenden
## Aufstieg nicht gesperrt, Wert noch nicht am Ende)
func can_attempt(_hero: Hero, _key: String, _is_skill: bool) -> bool:
	return false


## Ist am Helden noch etwas zu verteilen? Im Profi-Modus zählen die Steigerungsversuche mit
func has_open_steps(hero: Hero) -> bool:
	if hero.open_attribute_raises > 0 or hero.open_negative_lowers > 0 or hero.open_life_astral > 0:
		return true
	return GameState.game_mode == GameState.GameMode.ADVANCED and hero.level > 1 \
			and (hero.skill_increases > 0 or (hero.is_spellcaster() and hero.spell_increases > 0))


## Aufstieg beginnen: Stufe +1, liefert die Sitzung für die folgenden Schritte
func begin(hero: Hero, automatic: bool) -> Session:
	_missing("begin")
	return Session.new(hero, automatic)


## Gute Eigenschaften, die steigen dürfen
func raisable_attributes(_hero: Hero) -> PackedStringArray:
	_missing("raisable_attributes")
	return PackedStringArray()


func raise_attribute(_hero: Hero, _abbr: String) -> void:
	_missing("raise_attribute")


## Wahl der Computerverteilung für `raise_attribute` ("" = keine)
func choose_attribute(_hero: Hero) -> String:
	return _missing_text("choose_attribute")


## Schlechte Eigenschaften, die sinken dürfen
func lowerable_negatives(_hero: Hero) -> PackedStringArray:
	_missing("lowerable_negatives")
	return PackedStringArray()


## Versuch, die schlechte Eigenschaft `abbr` zu senken; true = gesunken
func lower_negative(_hero: Hero, _abbr: String) -> bool:
	_missing("lower_negative")
	return false


## Wahl der Computerverteilung für `lower_negative` ("" = keine)
func choose_negative(_hero: Hero) -> String:
	return _missing_text("choose_negative")


## Wurf für LE/AE; davon hängt ab, was `gain_life_astral` verteilt
func roll_life_astral(_hero: Hero) -> int:
	return _missing("roll_life_astral")


## So viele Punkte darf ein Zauberkundiger selbst auf LE und AE verteilen (0 = keine Wahl)
func free_points(_hero: Hero, _roll: int) -> int:
	return _missing("free_points")


## LE/AE gewinnen; `life_share` = selbst gewählter LE-Anteil der freien Punkte (−1 = Computer).
## Liefert Vector2i(LE, AE).
func gain_life_astral(_hero: Hero, _roll: int, _life_share := -1) -> Vector2i:
	_missing("gain_life_astral")
	return Vector2i.ZERO


## Darf der Held Zauberversuche gegen AE tauschen (Frage beim Aufstieg)?
func can_trade_for_astral(_session: Session) -> bool:
	_missing("can_trade_for_astral")
	return false


## Zauberversuche gegen AE tauschen; liefert die gewonnene AE
func trade_for_astral(_hero: Hero) -> int:
	return _missing("trade_for_astral")


func update_magic_resistance(_hero: Hero) -> void:
	_missing("update_magic_resistance")


## Neue Steigerungsversuche dieser Stufe zu den aufgesparten
func add_increases(_hero: Hero) -> void:
	_missing("add_increases")


## So viele Versuche dürfen zwischen Talenten und Zaubern wechseln (0 = keine Wahl)
func transferable_increases(_session: Session) -> int:
	return _missing("transferable_increases")


## `amount` Versuche von Talenten zu Zaubern verschieben (negativ: umgekehrt)
func transfer_increases(_hero: Hero, _amount: int) -> void:
	_missing("transfer_increases")


## Verteilt der Computer die Versuche (sonst der Spieler mit `increase_skill`/`increase_spell`)?
func distributes_automatically(_session: Session) -> bool:
	_missing("distributes_automatically")
	return true


func increase_skill(_session: Session, _skill_name: String) -> Result:
	_missing("increase_skill")
	return Result.NO_INCREASES


func increase_spell(_session: Session, _spell_name: String) -> Result:
	_missing("increase_spell")
	return Result.NO_INCREASES


## Alle übrigen Versuche nach der Computerverteilung
func distribute_increases(_session: Session) -> void:
	_missing("distribute_increases")


## Ein ganzer Aufstieg als Computerverteilung
func advance_automatically(hero: Hero) -> void:
	var session := begin(hero, true)
	var attribute := choose_attribute(hero)
	if not attribute.is_empty():
		raise_attribute(hero, attribute)
	var negative := choose_negative(hero)
	if not negative.is_empty():
		lower_negative(hero, negative)
	update_magic_resistance(hero)
	gain_life_astral(hero, roll_life_astral(hero))
	add_increases(hero)
	distribute_increases(session)


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return 0


## Grenzen der Steigerung (S4, G18.9): Fehlversuche je Wert und Höchstwert eines Talents/Zaubers
func max_failures() -> int:
	return _missing("max_failures")


func max_value() -> int:
	return _missing("max_value")


func _missing_text(method: String) -> String:
	_missing(method)
	return ""
