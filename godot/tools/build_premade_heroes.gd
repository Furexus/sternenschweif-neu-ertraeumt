extends Node
## Schreibt die vorgefertigten Helden (`tools/chr.py export` → `assets/nlt/characters/pre-made/heroes/*.tres`) als
## Heldendateien `.d2c` nach `assets/nlt/characters/pre-made/d2c/` (G13.1, `HeroFile`). Die Portraitnummern kommen aus
## `tools/daten/vorgefertigte_portraits.json`.
##
## Aufruf (nach `--import`, Schritt `heldendateien` in `tools/godot_export.py`):
##   Godot_console --headless --path godot res://tools/BuildPremadeHeroes.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const PORTRAITS := "../tools/daten/vorgefertigte_portraits.json"


func _ready() -> void:
	var json_path := ProjectSettings.globalize_path("res://").path_join(PORTRAITS)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	var portraits: Dictionary = data.get("portraits", {}) if data is Dictionary else {}
	var count := HeroFile.write_premade(HEROES, HeroFile.PREMADE_DIR, portraits)
	print("Heldendateien: %d nach %s" % [count, HeroFile.PREMADE_DIR])
	get_tree().quit(0 if count > 0 else 1)
