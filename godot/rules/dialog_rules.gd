class_name DialogRules
extends RefCounted
## Schnittstelle der Gespräche (`Ruleset.dialog`, G15): welche Themen zu Beginn eines Gesprächs zur Wahl stehen.
## Die Umsetzung für DSA2 ist `DialogTopicsDSA2`.


## Themen, deren Status das Regelwerk bei jedem Gesprächsbeginn neu bestimmt (Nummern wie TOPICS.TOP); für alle
## übrigen gilt, was die Gruppe gelernt hat (`WorldState.known_topics`)
func recomputed(_number: int) -> bool:
	return false


## Status der neu bestimmten Themen zu Beginn eines Gesprächs am Ort `map` (Nummer → true); darf Merker setzen
func topics_at_start(_map: String) -> Dictionary:
	return {}
