@tool
extends EditorPlugin
## Meldet den Vorschau-Erzeuger für IsoFigure an (Inspector, Dateisystem-Dock).

var generator: EditorResourcePreviewGenerator


func _enter_tree() -> void:
	generator = preload("res://addons/iso_figure_preview/preview_generator.gd").new()
	EditorInterface.get_resource_previewer().add_preview_generator(generator)


func _exit_tree() -> void:
	EditorInterface.get_resource_previewer().remove_preview_generator(generator)
