class_name DifficultyEditor
extends VBoxContainer
## Auswahl des Schwierigkeitsgrads mit allen Stellschrauben als Schieber (G13.1d, `Difficulty`): im Startbildschirm
## (Schieber nur bei „Manuell“) und im Optionsmenü (Reiter „Schwierigkeit“, immer sichtbar). Wählt man einen Grad,
## stehen die Schieber auf seinen Werten; bewegt man einen, wird daraus „Manuell“.

signal changed

## Reihenfolge wie `Difficulty.Level`
const LEVEL_ITEMS := ["Leichter", "Mittel (Original DSA)", "Schwerer", "Manuell"]  # TR
## Je Stellschraube Bezeichnung, Anzeige des Werts und Erklärung
const ROWS := {  # TR
	"enemy_life_percent": ["Lebensenergie der Gegner", "%d %%", "LE der Gegner in Prozent ihrer ausgewürfelten LE."],
	"enemy_attack_parry": ["AT und PA der Gegner", "%+d", "Zuschlag auf Attacke und Parade der Gegner."],
	"extra_enemies": ["Zusätzliche Gegner (bis zu)", "%d", "Bis zu so viele Gegner mehr je Kampf, von einer Art, die im Kampf mehrfach vorkommt; nicht in Sonder- und Bosskämpfen. Sie bringen Abenteuerpunkte."],
	"enemy_hit_bonus": ["Schaden der Gegner", "%+d TP", "Zuschlag auf die Trefferpunkte der Gegner; ein Treffer macht vor dem Rüstungsschutz mindestens 1."],
	"disease_percent": ["Chance auf Krankheiten", "%d %%", "Ansteckung, Wundfieber, Schlachtfeldfieber, Frost und Regen in Prozent des Originals."],
	"needs_percent": ["Hunger und Durst", "%d %%", "Wie schnell Hunger und Durst wachsen, in Prozent des Originals."],
	"rest_bonus": ["Erholung bei der Rast", "+%d", "Zusätzliche LE und AE je Schlaf im Lager oder in der Herberge."],
	"trap_damage_percent": ["Schaden von Fallen", "%d %%", "Schaden von Fallen auf dem Feld, an Türen und Truhen in Prozent."],
	"price_percent": ["Kaufpreise in Läden", "%d %%", "Kaufpreise in Läden und auf Märkten in Prozent, vor dem Feilschen."],
}

## Schieber nur bei „Manuell“ zeigen (Startbildschirm)
@export var sliders_only_manual := false

var difficulty: Difficulty
var _choice := OptionButton.new()
var _grid := GridContainer.new()
var _sliders := {}
var _values := {}
var _filling := false


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_choice.focus_mode = Control.FOCUS_NONE
	_choice.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for item: String in LEVEL_ITEMS:
		_choice.add_item(I18n.t(item))
	_choice.item_selected.connect(_on_level_selected)
	add_child(_choice)
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 4)
	add_child(_grid)
	for key: String in ROWS:
		var label := Label.new()
		label.text = I18n.t(ROWS[key][0])
		label.tooltip_text = I18n.t(ROWS[key][2])
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(label)
		var slider := HSlider.new()
		var limits: Array = Difficulty.RANGES[key]
		slider.min_value = limits[0]
		slider.max_value = limits[1]
		slider.step = limits[2]
		slider.custom_minimum_size.x = 120
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.tooltip_text = label.tooltip_text
		slider.value_changed.connect(_on_slider.bind(key))
		_grid.add_child(slider)
		_sliders[key] = slider
		var value := Label.new()
		value.custom_minimum_size.x = 48
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_grid.add_child(value)
		_values[key] = value
	if difficulty == null:
		edit(GameState.difficulty)
	else:
		refresh()


## Diesen Schwierigkeitsgrad bearbeiten (im Spiel `GameState.difficulty`, im Startbildschirm eine eigene Kopie)
func edit(target: Difficulty) -> void:
	difficulty = target
	if is_node_ready():
		refresh()


## Auswahl und Schieber aus `difficulty` füllen
func refresh() -> void:
	_filling = true
	_choice.select(difficulty.level)
	for key: String in _sliders:
		(_sliders[key] as HSlider).value = difficulty.get(key)
		_show_value(key)
	_grid.visible = not sliders_only_manual or difficulty.level == Difficulty.Level.MANUAL
	_filling = false


## Ein Schieber in der Prüfung: wie eine Bewegung mit der Maus
func set_slider(key: String, value: int) -> void:
	(_sliders[key] as HSlider).value = value


## Die Auswahl in der Prüfung: wie ein Klick in die Liste
func choose(level: Difficulty.Level) -> void:
	_choice.select(level)
	_on_level_selected(level)


func _on_level_selected(index: int) -> void:
	if _filling:
		return
	difficulty.select(index as Difficulty.Level)
	refresh()
	changed.emit()


func _on_slider(value: float, key: String) -> void:
	if _filling:
		return
	difficulty.set_value(key, roundi(value))
	_show_value(key)
	_filling = true
	_choice.select(difficulty.level)
	_filling = false
	changed.emit()


func _show_value(key: String) -> void:
	(_values[key] as Label).text = I18n.t(ROWS[key][1]) % difficulty.get(key)
