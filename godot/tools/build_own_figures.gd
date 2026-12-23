extends Node
## Baut die IsoFigure-Ressourcen der eigenen Kampffiguren (`assets/eigen/fight/iso_chars/<figur>/<figur>.tres`, im Repo)
## aus ihren JSON-Dateien, wie `build_fight_assets.gd` die der Originalfiguren. Nur nach Änderungen an den Bildern nötig:
##   python tools/erzdaemon_grafik.py bzw. baer_, mammut_, spinnendaemon_, morfu_, wildschwein_, amoebe_grafik.py
##   Godot_console --headless --path godot --import
##   Godot_console --headless --path godot res://tools/BuildOwnFigures.tscn

const ROOT := "res://assets/eigen/fight/"
const BUILDER := preload("res://tools/build_fight_assets.gd")


func _ready() -> void:
	for figure in DirAccess.get_directories_at(ROOT + "iso_chars"):
		BUILDER.build_figure(ROOT, figure)
		print("Figur ", figure)
	get_tree().quit()
