@tool
class_name BuildingData
extends Resource
## Daten eines Gebaeudes aus den DAT-Tabellen des Originals (`docs/regeln/GEBAEUDE.md`,
## `tools/daten/*.json`): je Laden, Herberge, Taverne, Heiler, Schmiede, Tempel und
## Bordell ein Datensatz. Die Unterklassen tragen die Werte der jeweiligen Art. Im Ort zeigt
## spaeter ein Eingang auf seinen Datensatz (G3/G7), die Gebaeudeszene der Art liest ihn.
## Erzeugt von `tools/referenz_godot.py` nach `assets/nlt/data/buildings/<art>/NNN - Name (Stadt).tres`, abgefragt
## ueber `Database.building()`.

## Wer das Gebaeude fuehrt (fuer die Texte: „der Wirt“/„die Wirtin“)
enum OwnerGender { MALE, FEMALE }

## Nummer des Datensatzes in seiner DAT-Datei (INN.DAT, SHOP.DAT …)
@export var index := 0
@export var owner_gender := OwnerGender.MALE
