class_name DialogTopicList
extends Resource
## Gesprächsthemen eines Orts (Nutzerwunsch 20.11.2026): Regeln, die bei jedem Gesprächsbeginn der Reihe nach gelten
## (`DialogTopicRule`). Die Ortsszene trägt sie als `MapLoader.topics`; Dörfer, Dungeons und Reise stehen in
## `GameContent` (`village_topics`, `default_topics`), zuletzt gilt überall `common_topics`. Erzeugt aus dem Original
## von `tools/gespraechsthemen_godot.py`; danach frei im Inspector änderbar.

## Wozu die Liste gehört (nur zur Übersicht)
@export_multiline var note := ""
## Ersetzt die Vorgabe (`GameContent.default_topics`) ganz – so die Städte und Dörfer des Originals. Aus: erst die
## Vorgabe, dann diese Regeln dazu (eigene Karten, die nur ein paar Themen ergänzen oder verbieten)
@export var replaces_default := true
@export var rules: Array[DialogTopicRule] = []


## Regeln anwenden: setzt Merker in `world`, trägt Themen in `status` ein (true = angeboten, false = verboten)
func apply(world: WorldState, status: Dictionary) -> void:
	for rule in rules:
		if rule == null or not rule.applies(world):
			continue
		if not rule.set_flag.is_empty():
			world.set_flag(rule.set_flag, 1)
		if rule.topic >= 0:
			status[rule.topic] = not rule.blocked
