class_name FightPreloader
extends Node
## Lädt nach dem Spielstart im Hintergrund, was ein Kampf braucht (Nutzerwunsch 25.12.2026): Kampfbildschirm, Kachelsätze
## und alle Gegnerarten mit ihren Figuren, beider Stellungen des Schalters A133. Eins nach dem anderen, damit das Spiel
## flüssig bleibt; was hier liegt, bleibt im Speicher, und der Kampf beginnt ohne Ladepause. Kommt ein Kampf früher, lädt er
## das Fehlende selbst wie bisher.

const SCREEN := "res://combat/FightScreen.tscn"

## Alles Geladene (hält die Ressourcen im Speicher)
var _kept := {}
var _pending := ""
var finished := false
var _start := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start = Time.get_ticks_msec()
	for path in _paths():
		var resource: Resource = await _load(path)
		if not is_inside_tree():
			return
		_kept[path] = resource
		if resource is TileSet and path in [FightDecor.TILESET, FightSceneBuilder.TILESETS + "fight_objects.tres"]:
			await DecorFade.prepare_slowly(resource, get_tree())
			if not is_inside_tree():
				return
	finished = true
	print_verbose("FightPreloader: %d Dateien in %d ms" % [_kept.size(), Time.get_ticks_msec() - _start])


## Zuerst das Gemeinsame aller Kämpfe, dann die Gegner
func _paths() -> PackedStringArray:
	var paths: PackedStringArray = [FightDecor.TILESET]
	for tiles: String in ["fight_objects", "fight_board", "fight_floor"]:
		paths.append(FightSceneBuilder.TILESETS + tiles + ".tres")
	paths.append(SCREEN)
	paths.append_array(Database.enemy_paths())
	for figure_name in EnemyFigures.all_names():
		paths.append(EnemyFigures.path_of(figure_name))
	# Figuren der Helden, auch die Platzhalter in den Kampfszenen
	for figure_name in FigureCatalog.names(0, Hero.Gender.DIVERSE):
		var path := FigureCatalog.path_of(figure_name)
		if not paths.has(path):
			paths.append(path)
	return paths


func _load(path: String) -> Resource:
	if ResourceLoader.has_cached(path):
		return load(path)
	if ResourceLoader.load_threaded_request(path) != OK:
		return null
	_pending = path
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if not is_inside_tree():
			return null
	_pending = ""
	return ResourceLoader.load_threaded_get(path)


## Beim Beenden den laufenden Auftrag abwarten, sonst arbeitet er in die schon abgebaute Engine hinein
func _exit_tree() -> void:
	if not _pending.is_empty():
		ResourceLoader.load_threaded_get(_pending)
		_pending = ""
