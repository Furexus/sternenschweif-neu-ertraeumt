@tool
extends Resource
class_name Affliction
## Verlauf einer Krankheit oder eines Gifts an einem Helden. Das Original fuehrt dafuer je
## Krankheit (7) und je Gift (9) einen 5-Byte-Record
## (`docs/regeln/KRANKHEITEN.md` §1, `docs/regeln/RAST_UND_ZEIT.md`). Im Port steht ein
## `Affliction` nur, solange der Held krank bzw. vergiftet ist oder sich davon erholt
## (`Hero.diseases`, `Hero.poisons`); fehlt der Eintrag, ist der Held frei davon.
## Die Regeln dazu: `ConditionRules`.

## Byte 0: -1 = aktiv, 1 = Genesung (0 = gesund heisst hier: kein Eintrag).
enum State { ACTIVE, RECOVERING }

@export var state: State = State.ACTIVE
## Byte 1, 0-basiert: bei Krankheiten die Tage, bei Giften die 5-Minuten-Schritte seit Beginn.
## Im Original ein vorzeichenbehaftetes Byte: nach 127 springt er wieder auf 0 (`advance`).
@export var counter: int = 0
## Byte 2/3: bereits abgezogene KK bzw. GE, die bei der Genesung zurueckkommen. Beim Bannstaub
## steht in `taken_kk` die abgezogene AE.
@export var taken_kk: int = 0
@export var taken_ge: int = 0
## Byte 4 Bit 0: die Einmalwirkung beim Ausbruch ist angewandt.
@export var onset_done: bool = false
## Byte 4 Bit 1: ein Heiler hat die Krankheit bzw. das Gift erkannt (Talent „Krankheit heilen“ bzw.
## „Gift heilen“, `HealingSkills`). Danach entfaellt die Erkennungsprobe, und der
## Charakterbildschirm nennt den Namen (CMASK 58/84).
@export var diagnosed: bool = false


func active() -> bool:
	return state == State.ACTIVE


## Zaehler um eins weiter, mit dem Ueberlauf des Originals (127 → 0).
func advance() -> void:
	counter = counter + 1 if counter < 127 else 0
