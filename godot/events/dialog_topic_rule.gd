class_name DialogTopicRule
extends Resource
## Eine Regel der Gesprächsthemen eines Orts (`DialogTopicList`, Nutzerwunsch 20.11.2026): bei Gesprächsbeginn ein Thema
## anbieten oder verbieten bzw. einen Merker setzen – nur, wenn alle Merker in `when_set` gesetzt und alle in
## `when_clear` nicht gesetzt sind. Die Regeln einer Liste gelten der Reihe nach; ein gesetzter Merker zählt für die
## folgenden schon.

## Thema (Nummer in TOPICS.TOP, z. B. 14 Salamandersteine); −1 = keins (die Regel setzt nur `set_flag`)
@export var topic := -1
## Name des Themas, nur zur Übersicht im Inspector
@export var label := ""
## Verboten statt angeboten: das Thema fehlt hier im Menü, auch die Grundthemen 0–6 und gelernte Themen
@export var blocked := false
## Merker, der bei Gesprächsbeginn gesetzt wird (im Original die „Ort bekannt“-Hinweise), leer = keiner
@export var set_flag: StringName = &""
## Nur, wenn alle diese Merker gesetzt sind …
@export var when_set: Array[StringName] = []
## … und alle diese nicht
@export var when_clear: Array[StringName] = []


func applies(world: WorldState) -> bool:
	for flag in when_set:
		if world.flag(flag) == 0:
			return false
	for flag in when_clear:
		if world.flag(flag) != 0:
			return false
	return true
