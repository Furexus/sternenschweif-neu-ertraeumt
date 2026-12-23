@tool
extends Resource
class_name Party
## Eine Heldengruppe: bis zu sechs Helden, die gemeinsam unterwegs sind.
##
## DSA 2 erlaubt es, die Reisegesellschaft aufzuteilen - deshalb fuehrt
## `game_state.gd` sechs solcher Gruppen statt einer einzigen Party.
## Im Normalfall steckt die gesamte Mannschaft in Gruppe 1, die uebrigen
## fuenf sind leer.
##
## Das Original macht es genauso: die `.GAM`-Datei enthaelt genau sechs
## `PART`-Bloecke zu je 73 Byte, von denen im Startspielstand nur der
## erste belegt ist (siehe `docs/formate/CHR_GAM.md`).

## Mehr Mitglieder laesst die Engine nicht zu - `Hero.group_position`
## laeuft von 1 bis 6.
const MAX_MEMBERS := 6

@export var members: Array[Hero] = []

@export_group("Aufenthalt")
## Auf welcher Karte die Gruppe steht. Vorerst der Dateiname der Karte
## (z. B. "KVIRASIM"); sobald es eine Weltkarten-Verwaltung gibt, wird das
## eine ID.
@export var map: String = ""
## Rasterfeld auf dieser Karte.
@export var field: Vector2i = Vector2i.ZERO
## Blickrichtung, gleiche Zaehlung wie bei den Automap-Pfeilen:
## 0 = Nord, 1 = Ost, 2 = Sued, 3 = West.
@export_range(0, 3) var facing: int = 0
## In welcher Gebäudeart die Gruppe gerade ist (`BuildingEntrance.Type`), 0 = draußen;
## setzt `BuildingScreen`. In der Herberge ruhen Hunger und Durst (`NeedsSystem`).
@export var building: int = 0
## Lage auf der Weltkarte der Reise (G10.2); null, solange die Gruppe nie gereist ist
@export var travel: TravelPosition

@export_group("Kasse")
## Gruppenkasse in Hellern: Das Geld gehört der Gruppe; das Geldfeld jedes regulären
## Helden ist im Original nur eine Kopie davon. Beitritt, Austritt, Kaufen und Verkaufen regelt
## `Ruleset.trade`.
@export var money_heller: int = 0

@export_group("Packesel")
## Packesel der Gruppe (A127), null = keiner; nach außen `PackDonkey.of(party)` (Schalter)
@export var donkey: PackDonkey

@export_group("Zustand")
## Merkmale der Gruppe aus Ereignissen (Knoten `party` mit `mark`, Bedingung `party_mark`), z. B. `poltergeist`:
## im Phex-Tempel vom Poltergeist eingesperrt – sperrt Transversalis
@export var marks: Dictionary[StringName, bool] = {}
## Eine geteilte Gruppe wartet irgendwo, waehrend der Spieler die andere
## fuehrt. Nur die aktive Gruppe reagiert auf Eingaben.
@export var waiting: bool = false
## Nur im laufenden Spiel, nicht im Spielstand (G18.4, statt statisch am `Player`): Ging der letzte Schritt rückwärts?
## (Bedingung `movement`, z. B. die Bolzenfalle FN2-2). Eine neue Gruppe (neues Spiel, Laden) beginnt mit false.
var last_step_backward := false


## Ort, Feld, Blick, Gebäude und Lage auf der Reise von `other` übernehmen (beim Teilen kopiert das Original den
## ganzen Gruppensatz)
func copy_place(other: Party) -> void:
	map = other.map
	field = other.field
	facing = other.facing
	building = other.building
	travel = other.travel.duplicate(true) if other.travel != null else null
	waiting = false


func has_members() -> bool:
	return not members.is_empty()


func is_full() -> bool:
	return members.size() >= MAX_MEMBERS


## Alle Mitglieder, die gerade handeln koennen (nicht tot, bewusstlos,
## versteinert oder schlafend).
func able_members() -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in members:
		if hero != null and hero.can_act():
			result.append(hero)
	return result


## Ist niemand mehr handlungsfaehig, ist die Gruppe ausgeschaltet - im
## Original das Spielende, wenn es die einzige Gruppe war.
func defeated() -> bool:
	return has_members() and able_members().is_empty()


## Nummeriert `group_position` von 1 an durch. Nach jeder Aenderung der
## Mitgliederliste aufrufen, damit Marschordnung und Kampfaufstellung
## zusammenpassen.
func renumber_positions() -> void:
	for i in members.size():
		if members[i] != null:
			members[i].group_position = i + 1
