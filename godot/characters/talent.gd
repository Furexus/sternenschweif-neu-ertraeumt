@tool
class_name Talent
extends Resource
## Ein Talent (Referenzdaten, `tools/daten/talente.json`, `TALENTE.md`). Die Werte
## eines Helden stehen in `Hero.skills` unter `talent_name`; hier steht, was fuer alle gilt:
## Gruppe, Eigenschaftsprobe, Steigerung. Erzeugt von `tools/referenz_godot.py` nach
## `rules/dsa2/talents/`, abgefragt ueber `Database.talent()`.

## Talentgruppen in der Reihenfolge der Engine (`engine_index` laeuft gruppenweise durch)
enum Category { COMBAT, BODY, SOCIAL, NATURE, KNOWLEDGE, CRAFT, INTUITION }

@export var talent_name := ""
## Platz in der Reihenfolge des Originals
@export var engine_index := 0
@export var category := Category.COMBAT
## Die drei Eigenschaften der Probe (MU, KL, CH, FF, GE, IN, KK); leer bei Kampftalenten, die
## nicht gewuerfelt, sondern als Attacke-/Parade-Bonus verteilt werden
@export var trio := PackedStringArray()
## Hoechstens so viele Steigerungen je Stufe
@export var max_increase_per_level := 1
## Nahkampftalent mit eigenem Attacke- und Paradewert (`Hero.attack_values`)
@export var melee := false
