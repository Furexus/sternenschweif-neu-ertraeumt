class_name BuildingMode
extends Node
## Spielmodus „Gebäude“: ein Haus außerhalb einer Stadtkarte, z. B. die Herberge eines Dorfs an der Reise
## (Punktereignis P22 ff., Knoten „Gebäude betreten“ `enter_building`). Wie in der Erkundung läuft der
## `BuildingScreen` mit HUD und Portraits; verlässt die Gruppe das Haus, geht es zurück in den Modus, aus
## dem sie kam (meist die Reise, `SceneRouter.change_mode(&"building", {"type", "data", "back"})`).
## Auf der Reise läuft danach das Punktereignis der Kreuzung erneut (Reisezustand 4, `TravelMode`).

var _type := BuildingEntrance.Type.NONE
var _data: BuildingData = null
var _back := &"travel"
## Gespeicherter Besuch (`BuildingScreen.save_state`): wieder hinein ohne Einlass und Begrüßung
var _restore: Variant = null

@onready var _screen: BuildingScreen = %BuildingScreen


## `type` (`BuildingEntrance.Type`), `data` (der Datensatz des Hauses), `back` (Modus danach)
func configure(options: Dictionary) -> void:
	_type = options.get("type", BuildingEntrance.Type.NONE)
	_data = options.get("data")
	_back = options.get("back", &"travel")
	_restore = options.get("restore")


func back_mode() -> StringName:
	return _back


func _ready() -> void:
	_screen.hud = $Hud
	_screen.position = ExplorationMode.VIEW_AREA.position
	_screen.size = ExplorationMode.VIEW_AREA.size
	_screen.left.connect(_leave)
	_enter.call_deferred()


func map_name() -> String:
	return TravelMode.MAP_NAME if _back == &"travel" or _back == &"camp" else GameState.active().map


## Hinein; lässt das Haus niemanden hinein (geschlossen, Hausverbot), gleich wieder zurück
func _enter() -> void:
	await _screen.enter(_type, _data, 0, _restore)
	if not _screen.visible:
		_leave()


func _leave() -> void:
	if SceneRouter.slot != null and SceneRouter.current == self:
		SceneRouter.change_mode(_back)
