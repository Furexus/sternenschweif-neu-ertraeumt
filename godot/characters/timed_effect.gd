@tool
extends Resource
class_name TimedEffect
## Eine zeitlich begrenzte Wirkung an einem Helden (Kraeuter, Elixiere, spaeter Zauber). Das
## Original hat 20 Plaetze zu 7 Byte: Restzeit, Typ, Index, Wert
## (`docs/formate/CHR_GAM.md` Abschnitt 2a). Beim Eintragen wird der Wert angewandt, beim Ablauf
## wieder abgezogen (`ConditionRules.add_effect`, `ConditionRules.elapse_time`).

## Effekttyp, Nummern wie im Original: die Typen, die Gegenstaende setzen, AT einer Waffengattung
## (Typ 2) und Zauberwert (Typ 4) aus den Tempelwundern, die Saettigung (Typ 6, Firun-Wunder,
## `Hero.satiation`) und die Zauberzustaende ausserhalb des Kampfs (G2.8,
## `docs/regeln/MAGIE.md` 5): Feuerbann, unsichtbar (Visibili), ueber Eis, Kindgestalt (Harmlos),
## Unterwasseratmen (In See und Fluss), Hundegestalt (Adler, Wolf), Licht (Flim Flam). Die Zustaende
## zaehlt `Hero.spell_states`.
enum Kind { ATTRIBUTE = 0, TALENT = 1, ATTACK = 2, SPELL = 4, MAGIC_RESISTANCE = 5, SATIATION = 6,
	FIRE_WARD = 10, INVISIBLE = 11, ICE_WALK = 12, CHILD_FORM = 13, WATER_BREATHING = 16, DOG_FORM = 17,
	LIGHT = 18, DARKNESS = 19 }
## Die Typen, die nur einen Zustand an- und abschalten
const STATES: Array[Kind] = [Kind.FIRE_WARD, Kind.INVISIBLE, Kind.ICE_WALK, Kind.CHILD_FORM,
	Kind.WATER_BREATHING, Kind.DOG_FORM, Kind.LIGHT, Kind.DARKNESS]

@export var kind: Kind = Kind.ATTRIBUTE
## Eigenschaftskuerzel (`Character.ATTRIBUTES`, `Hero.NEGATIVE_ATTRIBUTES`), Talentname,
## Waffengattung (`Hero.WEAPON_TYPE_NAMES`) bzw. Zaubername; leer bei der Magieresistenz. Das Original speichert hier eine Nummer.
@export var key: String = ""
@export var value: int = 0
## Restzeit in Spielsekunden (Original: Ticks, 90 je Minute).
@export var seconds_left: int = 0
