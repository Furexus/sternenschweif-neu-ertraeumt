class_name CreationRules
extends RefCounted
## Schnittstelle der Charaktererschaffung (`Ruleset.creation`, G2.3): Eigenschaften würfeln und
## ändern, Klasse festlegen (Startwerte, LE/AE, Größe, Gewicht, Geld, Schutzgott, AT/PA), Zufallsheld,
## Startsteigerungen. Ohne Oberfläche: Wahlen des Spielers sind Parameter. Eine Erschaffung läuft
## über eine `Session` (Markierungen der geänderten Eigenschaften, Zähler je Talent und Zauber).
## Die Umsetzung für DSA2 ist `CreationDSA2`.


class Session extends RefCounted:
	var hero: Hero
	## Eigenschaftskürzel → +1/−1, wie es „Werte ändern“ verschoben hat
	var marks := {}
	## Talent- bzw. Zaubername → Vector2i(Fehlversuche hintereinander, Steigerungen)
	var skill_counters := {}
	var spell_counters := {}
	## Freie Verteilung (A34 aus): Punkte aus gesenkten guten Eigenschaften, die noch auf eine gute gehören
	var free_points := 0
	## Schlechte Eigenschaft → Punkte, um die sie mit freien Punkten gesenkt ist (Nutzerwunsch 19.12.2026; ein Punkt
	## senkt zwei, Nutzerentscheidung 20.12.2026); nur so weit lässt sie sich wieder heben (der Punkt kommt zurück)
	var lowered_negatives := {}
	## Schlechte Eigenschaft → Punkte, um die sie gehoben ist, um gute zu bekommen (Playtest 20.12.2026: je zwei gehobene
	## schlechte Punkte ein Punkt im Vorrat, wie „Werte ändern“ im Original); ein ungerader Rest ist ein halber Punkt
	var raised_negatives := {}

	## Zusammen gehobene schlechte Punkte
	func raised_total() -> int:
		var total := 0
		for count: int in raised_negatives.values():
			total += count
		return total

	## Zusammen mit Punkten aus dem Vorrat gesenkte schlechte Punkte (ein Punkt reicht für zwei, wie im Original)
	func lowered_total() -> int:
		var total := 0
		for count: int in lowered_negatives.values():
			total += count
		return total

	func _init(session_hero: Hero) -> void:
		hero = session_hero


var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


## Neue Erschaffung für `hero` (Name und Geschlecht gesetzt): alles andere zurück, Stufe 1
func begin(hero: Hero) -> Session:
	_missing("begin")
	return Session.new(hero)


## Ein Wurf für eine gute bzw. schlechte Eigenschaft; der Spieler legt ihn auf eine freie Eigenschaft
func roll_attribute() -> int:
	return _missing("roll_attribute")


func roll_negative() -> int:
	return _missing("roll_negative")


func set_attribute(_session: Session, _abbr: String, _value: int) -> void:
	_missing("set_attribute")


## „Werte ändern“: gute Eigenschaft `abbr` um 1 heben (`raise`) oder senken; im Ausgleich zwei
## Punkte auf die schlechten Eigenschaften `negatives` (zwei Kürzel, auch zweimal dasselbe)
func can_change_attribute(_session: Session, _abbr: String, _raise: bool) -> bool:
	_missing("can_change_attribute")
	return false


func change_attribute(_session: Session, _abbr: String, _raise: bool, _negatives: PackedStringArray) -> bool:
	_missing("change_attribute")
	return false


## Freie Verteilung (A34 aus): gute Eigenschaft senken legt einen Punkt in den Vorrat, heben nimmt einen heraus
func can_free_change(_session: Session, _abbr: String, _raise: bool) -> bool:
	_missing("can_free_change")
	return false


func free_change(_session: Session, _abbr: String, _raise: bool) -> bool:
	_missing("free_change")
	return false


## Klassen, deren Voraussetzungen der Held erfüllt
func allowed_classes(_hero: Hero) -> Array[Hero.HeroClass]:
	_missing("allowed_classes")
	return []


## Klasse festlegen; `school` ist die Magierschule (nur Magier)
func set_class(_session: Session, _hero_class: Hero.HeroClass, _school := 0) -> void:
	_missing("set_class")


## Zufallsheld: Eigenschaften würfeln, an die Klasse anpassen, Klasse festlegen
func random_hero(_session: Session, _hero_class: Hero.HeroClass, _school := 0) -> void:
	_missing("random_hero")


## Nur die Eigenschaften des Zufallshelden (an die Klasse angepasst), ohne die Klasse festzulegen
func random_attributes(_session: Session, _hero_class: Hero.HeroClass) -> void:
	_missing("random_attributes")


## Darf der Held Zauberversuche gegen AE tauschen (Frage bei der Erschaffung)?
func can_trade_for_astral(_session: Session) -> bool:
	_missing("can_trade_for_astral")
	return false


## So viele Versuche dürfen zwischen Talenten und Zaubern wechseln (0 = keine Wahl)
func transferable_increases(_session: Session) -> int:
	return _missing("transferable_increases")


## Einen Punkt eines Kampftalents auf die Attacke (`to_attack`) bzw. Parade: zuerst einen offenen
## (`Hero.open_weapon_points`), sonst vom anderen Wert herüber
func shift_weapon_point(_hero: Hero, _weapon_type: Hero.WeaponType, _to_attack: bool) -> bool:
	_missing("shift_weapon_point")
	return false


## Ein eben gestiegener Kampftalentpunkt (liegt nach dem Steigern auf der AT) wird offen und vom Spieler verteilt
func open_weapon_point(_hero: Hero, _weapon_type: Hero.WeaponType) -> void:
	_missing("open_weapon_point")


## Alle offenen Punkte verteilt der Computer (wie die Startverteilung: halb und halb, ein Rest auf die AT)
func assign_open_weapon_points(_hero: Hero) -> void:
	_missing("assign_open_weapon_points")


func increase_skill(_session: Session, _skill_name: String) -> AdvancementRules.Result:
	_missing("increase_skill")
	return AdvancementRules.Result.NO_INCREASES


func increase_spell(_session: Session, _spell_name: String) -> AdvancementRules.Result:
	_missing("increase_spell")
	return AdvancementRules.Result.NO_INCREASES


## Verteilt der Computer die Startsteigerungen (Anfängermodus)?
func distributes_automatically() -> bool:
	_missing("distributes_automatically")
	return true


## Alle Startsteigerungen nach der Computerverteilung
func distribute_increases(_session: Session) -> void:
	_missing("distribute_increases")


## Startausrüstung beim ersten Eintritt ins Spiel (neue Gruppe, Erschaffung im Tempel, wartender Held kommt dazu);
## einmal je Held (`Hero.starting_gear`)
func give_starting_gear(_hero: Hero) -> void:
	pass


## Grenzen der schlechten Eigenschaften beim Verschieben in der Erschaffung (x = untere, y = obere; S4, G18.9)
func good_limits() -> Vector2i:
	_missing("good_limits")
	return Vector2i.ZERO


func bad_limits() -> Vector2i:
	_missing("bad_limits")
	return Vector2i.ZERO


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return 0
