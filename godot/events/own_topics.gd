class_name OwnTopics
extends RefCounted
## Eigene Stichwörter des Ports, die an einem Schalter der Regeloptionen hängen (Nutzerwunsch 22.12.2026, zuerst „Esel“, A127).
## Beschrieben in `data/dsa/dialogs/own_topics.json`; der Dialogeditor kennt sie aus derselben Datei. Je Thema:
##
## - `rule_option`, `rule_value`: Das Thema gibt es nur, wenn die Regeloption diesen Wert hat.
## - `questions`: Fragen der Helden; `excluded`: Gespräche ohne dieses Thema.
## - Antwort: der Zweig des Stichworts im Gespräch selbst (`.dtlk`, im Editor gebaut), sonst `people` (nach Gespräch), sonst
##   `answers` nach der Rolle des Gesprächspartners (`DialogRunner.role`). Wer dieselbe Person noch einmal fragt, hört dasselbe.
##
## Angeboten wird es in jedem Gespräch mit Fragemenü, nach den Stichwörtern des Originals.

const FILE := "res://data/dsa/dialogs/own_topics.json"

static var _topics := {}


static func _all() -> Dictionary:
	if _topics.is_empty() and FileAccess.file_exists(FILE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			for topic: Dictionary in data.get("topics", []):
				_topics[StringName(topic.id)] = topic
	return _topics


static func has(id: StringName) -> bool:
	return _all().has(id)


## Die Themen, die das Gespräch `dialog_id` gerade anbietet
static func offered(dialog_id: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in _all():
		var topic: Dictionary = _all()[id]
		var option := str(topic.get("rule_option", ""))
		if (option.is_empty() or Settings.rules.get(option) == topic.get("rule_value", false)) and not dialog_id in topic.get("excluded", []):
			result.append(id)
	return result


static func topic_name(id: StringName) -> String:
	return I18n.t(_all()[id].name)


static func question(id: StringName) -> String:
	return I18n.t((_all()[id].questions as Array).pick_random())


## Antwort auf das Thema `id` im Gespräch `dialog_id`; `role` leer = nach dem Ort des Gesprächs
static func answer(id: StringName, dialog_id: String, role: StringName, partner: String) -> String:
	var topic: Dictionary = _all()[id]
	var texts: Array = topic.get("people", {}).get(dialog_id, [])
	if texts.is_empty():
		var by_role: Dictionary = topic.get("answers", {})
		var wanted := role if not role.is_empty() else _role_of(dialog_id, partner)
		if PackDonkey.of() != null and by_role.has(String(wanted) + "_owner"):
			wanted = StringName(String(wanted) + "_owner")
		texts = by_role.get(String(wanted), by_role.get("town", []))
	return I18n.t(texts[posmod(hash(dialog_id + String(id)), texts.size())]) if not texts.is_empty() else NltTexts.common_answer(&"ignorance")


static func _role_of(dialog_id: String, partner: String) -> StringName:
	var place := dialog_id.get_slice(".", 0)
	if place == "finsterkoppen" or ", Sohn de" in partner or ", Tochter de" in partner:
		return &"dwarf"
	return &"traveller" if place in ["reise", "suempfe", "binge"] else &"town"
