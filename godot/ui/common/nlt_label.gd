@tool
class_name NltLabel
extends Label
## Label mit einem Text aus einer Original-LTX-Datei (NltTexts). Der Text wird nicht in der Szene
## gespeichert, nur Datei und Nummer; `format_args` füllt Platzhalter wie %d.

@export var text_file := "FIGHT":
	set(value):
		text_file = value
		refresh()
@export var text_index := -1:
	set(value):
		text_index = value
		refresh()

var format_args: Array = []:
	set(value):
		format_args = value
		refresh()


func _validate_property(property: Dictionary) -> void:
	if property.name == "text":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func refresh() -> void:
	var raw := NltTexts.text(text_file, text_index)
	text = NltTexts.format(raw, format_args)
