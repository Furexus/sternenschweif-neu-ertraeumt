extends Node
## Gebäude über Ereignisse betreten (Knoten `enter_building`, Spielmodus „Gebäude“ `BuildingMode`), über die
## Hauptszene: Die Gruppe steht in Hillhaus (Kreuzung 22), das Punktereignis P22 schickt sie in die Herberge Wegrast
## (Reisezustand 4); nach dem Verlassen geht es zurück auf die Reise, P22 läuft erneut mit dem Rückkehrtext (E22),
## „dem Ort den Rücken kehren“ setzt den Reisezustand 6 und dann 0. Dazu die Gebäudeart je Datensatz und die
## Auflösung eines umbenannten Pfads über Art und Nummer. Ohne --headless Bild der Herberge nach
## screens/village_inn.png. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckVillage.tscn

const HILLHAUS := 22
const WEGRAST := "res://assets/nlt/data/buildings/inn/017 - Wegrast.tres"

var _errors := 0
## Antworten der Ereignisfenster der Reihe nach (Index der Auswahl; −1 = nur weiter)
var _answers: Array[int] = []
var _texts: PackedStringArray = []


func _ready() -> void:
	if not ResourceLoader.exists(WEGRAST):
		print("Gebäude fehlen (tools/referenz_godot.py) – Prüfung übersprungen.")
		get_tree().quit(0)
		return
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	_check_types()
	GameState.world.clear()
	GameState.fill_demo_group()
	GameState.active().travel = null
	World.clock.advance(posmod(10 * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS))
	var travel: TravelMode = SceneRouter.change_mode(&"travel", {"junction": HILLHAUS})
	await _frames(5)
	# Ankunft: E19 mit der Auswahl, ① die Herberge betreten
	_answers.assign([0])
	travel.run_point_events(HILLHAUS)
	await _until(func() -> bool: return SceneRouter.current_mode == &"building", 300)
	var mode := SceneRouter.current as BuildingMode
	var screen: BuildingScreen = mode.get_node("%BuildingScreen") if mode != null else null
	await _frames(5)
	_expect(screen != null and screen.visible and screen.type == BuildingEntrance.Type.INN and screen.data != null
		and screen.data.index == 17 and GameState.active().building == BuildingEntrance.Type.INN
		and GameState.world.flag(TravelPlaces.STATE_FLAG) == TravelPlaces.STATE_BUILDING,
		"Hillhaus ①: in der Herberge Wegrast (Modus Gebäude, Reisezustand 4)")
	if screen == null:
		_finish()
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/village_inn.png"))
	# Hinaus: zurück auf die Reise, P22 mit dem Rückkehrtext, ② dem Ort den Rücken kehren
	_texts.clear()
	_answers.assign([1])
	screen.leave()
	await _until(_back_on_the_road, 300)
	_expect(SceneRouter.current_mode == &"travel" and GameState.active().building == 0
		and GameState.world.flag(TravelPlaces.STATE_FLAG) == 0,
		"hinaus: wieder auf der Reise, P22 erneut, Ort verlassen (Reisezustand 6 → 0)")
	_expect(_texts.size() == 1, "nach der Rückkehr ein Fenster: P22 mit dem Rückkehrtext und der Auswahl")
	_finish()


## Gebäudeart je Datensatz; ein umbenannter Pfad findet das Gebäude über Art und Nummer
func _check_types() -> void:
	var renamed_data := EventPlaceNodes.building_data("res://assets/nlt/data/buildings/inn/017 - umbenannt.tres")
	_expect(BuildingScreen.type_of(load(WEGRAST)) == BuildingEntrance.Type.INN and renamed_data != null and renamed_data.index == 17
		and BuildingScreen.type_of(Database.building("temple", 24)) == BuildingEntrance.Type.TEMPLE
		and EventPlaceNodes.building_data("") == null, "Gebäudeart je Datensatz, Pfad über Art und Nummer")


func _process(_delta: float) -> void:
	for child in Ui.get_children():
		if child is EventWindow and child.visible and not child.get_meta("answered", false):
			child.set_meta("answered", true)
			_texts.append("x")
			var answer: int = _answers.pop_front() if not _answers.is_empty() else -1
			(func() -> void: child._done.emit(answer)).call_deferred()


func _back_on_the_road() -> bool:
	return SceneRouter.current_mode == &"travel" and _answers.is_empty() and GameState.world.flag(TravelPlaces.STATE_FLAG) == 0


func _until(condition: Callable, frames: int) -> void:
	for i in frames:
		if condition.call():
			return
		await get_tree().process_frame


func _finish() -> void:
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
