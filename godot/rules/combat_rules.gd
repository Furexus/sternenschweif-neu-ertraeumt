class_name CombatRules
extends RefCounted
## Kampfregeln (`Ruleset.combat`, G18.6, Entwurf `docs/regeln/KAMPF_REGELWERK_ENTWURF.md`): Die Regel würfelt und
## rechnet, der Kampfbildschirm zeigt nur an. Eine Kampfhandlung liefert eine Folge von **Schritten** (`Step`) in der
## Reihenfolge, in der der Bildschirm sie zeigt; Schaden wendet erst der Bildschirm an (`take_damage` spielt Ton und
## Sterbeanimation), deshalb rechnet die Regel innerhalb einer Handlung mit dem ausstehenden Schaden (`Context`).
## Die Werte der Figuren (AT, PA, RS, Schadenswurf …) liefern vorerst die Figuren des Bretts selbst.
##
## Umsetzung für DSA2: `CombatDSA2`.

## Arten der Schritte
enum Kind {
	## Angriff (links) und Parade (rechts): `roll`/`value`/`success` des Angriffs, `parries`, `parry_roll`,
	## `parry_value`, `parried`
	ATTACK,
	## Patzerprobe: `roll`, `value` (Schwelle), `success` = Patzer bestätigt
	FUMBLE_CONFIRM,
	## Waffe zerbrochen (Meldung)
	WEAPON_BROKEN,
	## Selbstverletzung von `target`: `roll` = Schaden (ohne RS)
	SELF_INJURY,
	## Zusätzlicher Schlag ohne Parade (Gegenschlag, Nachschlag): `actor` schlägt `target`, `roll` ≤ `value`
	STRIKE,
	## Schaden an `target`: `rolls` (W6), `bonus`, `critical_bonus`, `factor`, `armour`, `total`, `critical`, `notice`
	DAMAGE,
	## Fernkampf eines Helden: `roll`, `success`, `missile` („shot“/„throw“), `too_far`, danach Geschoss `thrown`
	RANGED,
	## Fernkampf eines Gegners: `roll`/`success` (Schuss bzw. Wurf), `parries`/`parry_roll`/`parried` = Ausweichen
	ENEMY_RANGED,
}

## Fenster des Bildschirms: links (Angreifer) und rechts (Verteidiger)
enum Pane { FIRST, SECOND }


class Step extends RefCounted:
	var kind: Kind
	## Fenster des Schritts und ob es für die Helden würfelt (Farbe)
	var window: Pane = Pane.FIRST
	var heroes_roll := true
	## Handelnde Figur (Angreifer, Schläger) und Ziel
	var actor: FightFigure
	var target: FightFigure
	var roll := 0
	var value := 0
	var success := false
	## Angriff: Parade
	var parries := false
	var parry_roll := 0
	var parry_value := 0
	var parried := false
	## Schaden
	var rolls: Array[int] = []
	var bonus := 0
	var critical_bonus := 0
	var factor := 1
	var armour := 0
	var total := 0
	var critical := false
	## Lebensraub (Vampir): so viel LE der Gesamtsumme heilen den Angreifer
	var drain := 0
	## Meldung, die während des Schritts erscheint (z. B. der Totenkopfgürtel zerfällt)
	var notice := ""
	## Titel eines zusätzlichen Schlags (Gegenschlag, Nachschlag)
	var title := ""
	## Fernkampf: Schuss oder Wurf, zu weit, verbrauchtes Geschoss (geworfene Waffen kommen nach dem Sieg zurück)
	var missile := "shot"
	var too_far := false
	var thrown: Item

	func _init(step_kind: Kind) -> void:
		kind = step_kind


## Ergebnis einer Kampfhandlung: die Schritte in Anzeigereihenfolge
class Outcome extends RefCounted:
	var steps: Array[Step] = []

	func add(step: Step) -> Step:
		steps.append(step)
		return step


## Umstände einer Handlung: Kampfrunde, „Kampf berechnen“ und der Schaden, den die Regel schon verteilt, der Bildschirm
## aber noch nicht angewendet hat
class Context extends RefCounted:
	var round_number := 1
	var calculating := false
	var _pending := {}

	func _init(round_value := 1, calculating_value := false) -> void:
		round_number = round_value
		calculating = calculating_value

	func add_damage(figure: FightFigure, amount: int) -> void:
		_pending[figure] = _pending.get(figure, 0) + maxi(amount, 0)

	func pending(figure: FightFigure) -> int:
		return _pending.get(figure, 0)

	## Lebt die Figur noch, wenn der ausstehende Schaden angekommen ist?
	func alive(figure: FightFigure) -> bool:
		return figure.alive_after(pending(figure))


var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


## Nahkampf: Angriff, Parade, Patzer, Waffenbruch, Schaden
func resolve_melee(_attacker: FightFigure, _defender: FightFigure, _context: Context) -> Outcome:
	_missing("resolve_melee")
	return Outcome.new()


## Fernkampf eines Helden auf `target`, das auf `target_field` steht
func resolve_ranged(_slot: FightHeroSlot, _target: FightFigure, _target_field: Vector2i, _context: Context) -> Outcome:
	_missing("resolve_ranged")
	return Outcome.new()


## Fernkampf eines Gegners (Schuss oder Wurf) auf `target`
func resolve_enemy_ranged(_enemy: FightEnemy, _target: FightFigure, _context: Context) -> Outcome:
	_missing("resolve_enemy_ranged")
	return Outcome.new()


## AP für einen Sieg über `defeated`, verteilt auf `heroes`; merkt neue Arten im Weltzustand. Liefert {"total", "share",
## "new_kinds" (Monsternummern), "new_names" (Anzeigenamen der neuen Arten)}; `fight_id` ist der Kampf, `escaped` die
## Gegner, die aus dem Kampf entkommen sind
func experience(_defeated: Array[FightEnemy], _heroes: Array[Hero], _fight_id := -1,
		_escaped: Array[FightEnemy] = []) -> Dictionary:
	_missing("experience")
	return {"total": 0, "share": 0, "new_kinds": [], "new_names": PackedStringArray()}


## Ein Beutestück (`count` Stück) an die Helden verteilen; liefert, wie viele Stück keinen Platz fanden
func give_loot(_heroes: Array[Hero], _item: Item, count: int) -> int:
	_missing("give_loot")
	return count


## Paradebonus der Handlung „Sichern“ (Tooltip des Kampfmenüs)
func guard_parry_bonus() -> int:
	return 0


# --- Figurenwerte (G18.6, Scheibe 5): die Figuren liefern Grundwerte und Zustände, die Regel rechnet

## AT, PA, RS einer Figur mit Zuständen und Werteänderungen
func attack_value(_figure: FightFigure) -> int:
	return _missing("attack_value")


func parry_value(_figure: FightFigure) -> int:
	return _missing("parry_value")


func armour_value(_figure: FightFigure) -> int:
	return _missing("armour_value")


## Schadenswurf von `attacker` gegen `target` (null: ohne Ziel) vor RS: {"dice": Anzahl W6, "bonus": Zuschlag}
func damage_roll(_attacker: FightFigure, _target: FightFigure) -> Dictionary:
	_missing("damage_roll")
	return {"dice": 1, "bonus": 0}


## Bruchprobe der Heldenwaffe nach gleichen Würfen (`w12` gewürfelt); Waffenbruch beim Patzer. true = gebrochen
func weapon_break_check(_slot: FightHeroSlot, _w12: int) -> bool:
	return _missing("weapon_break_check") != 0


func break_weapon(_slot: FightHeroSlot) -> bool:
	return _missing("break_weapon") != 0


## Folgen eines Treffers für die Waffe; ob die Waffe `target` gar nicht verletzt
func after_weapon_damage(_slot: FightHeroSlot, _target: FightFigure) -> void:
	pass


func harmless_against(_slot: FightHeroSlot, _target: FightFigure) -> bool:
	return false


## Fernkampf des Helden: Zielwert der Trefferprobe, Schadenszuschlag je Entfernungsstufe (−99 = zu weit), Ausweichen
func ranged_target(_slot: FightHeroSlot, _step: int, _size: int) -> int:
	return _missing("ranged_target")


func range_bonus(_slot: FightHeroSlot, _step: int) -> int:
	return _missing("range_bonus")


func dodge_value(_slot: FightHeroSlot) -> int:
	return _missing("dodge_value")


## Zauber im Kampf (G18.6, Scheibe 4): je Kampf ein Objekt mit Spruchwirkungen für `screen`
func new_magic(_screen: FightScreen) -> CombatMagic:
	_missing("new_magic")
	return null


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return 0
