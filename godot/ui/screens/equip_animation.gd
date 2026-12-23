class_name EquipAnimation
extends Control
## Anlege-Animation des Charakterbildschirms wie im Original (Auswahl):
## Wer einen Helm, Armschutz, Beinschutz, Armreif, Ring, Kette, Gürtel oder Stiefel an den Körper legt, sieht in
## einem Fenster, wie der Held ihn anzieht. Das Fenster wächst in 16 Schritten aus dem Körperplatz auf (im Original
## nur mit „Grafik-FX“), die ACE-Animation läuft einmal, nach einer kurzen Pause (10 Bildwechsel)
## schrumpft es auf seine Mitte zusammen. Ein Klick oder eine Taste bricht ab (nicht im Original).
## Abschaltbar mit `Settings.equip_animations`. Details: `docs/formate/CHARACTER_SCREEN.md`.
##
##     await equip_animation.play(item.item_index, slot_name, hero.uses_female_forms(), slot_rect)

signal done

## Teil der Animation je Körperplatz; ohne Eintrag (Hände, Beine, Schultern, Torso) keine
const SLOT_ANIMATIONS := {
	"00_HeadSlot": "HELMET", "01_UpperarmsSlot": "ARMPAD", "02_WristRSlot": "BANGLE", "10_WristLSlot": "BANGLE",
	"04_FingerRSlot": "RING", "12_FingerLSlot": "RING", "06_ThighSlot": "LEGPAD", "14_BellySlot": "BELT",
	"07_NeckSlot": "CHAIN", "13_FootSlot": "BOOTS",
}
## Stirnreife und Stirnband (silber, blau, grün; Stirnband) zeigen am Kopf FRONTL statt HELMET
const FRONTLETS: Array[int] = [171, 217, 245, 265]
## Ohne Animation: Hose
const NO_ANIMATION: Array[int] = [49]
## Für Mann und Frau dieselbe Datei
const SHARED := ["BELT"]

## Fenster im Original: 105×69 Pixel (Rand und Fläche in Farbe 0x21 = schwarz der ACE-Palette), Animation 1 Pixel
## eingerückt. Im Port rechts neben der Körperansicht über dem Eigenschaftenpapier, doppelt so groß.
const WINDOW_SIZE := Vector2(105, 69)
const WINDOW_CENTER := Vector2(459, 150)
const SCALE := 2.0
const STEPS := 16
## Dauer eines Schritts beim Auf- und Zuziehen (Vermutung im Original: ein Bildwechsel bei 70 Hz; der Port zieht halb so
## schnell auf, Nutzerwunsch 19.12.2026, Playtest PT36)
const STEP_SECONDS := 2.0 / 70.0
## Pause nach der Animation (Original vermutlich 10 Bildwechsel, im Port doppelt so lang)
const PAUSE_SECONDS := 20.0 / 70.0
## Bilder je Sekunde der Animation (Abspielrate des Originals nicht gemessen, auf 12 geschätzt; im Port langsamer, PT36)
const FPS := 8.0

## In Prüfszenen (`res://tests/…`) ohne Warten: Fenster und Animation laufen ohne Zeit durch (die eigene Prüfung
## schaltet das Warten ein)
static var instant := Array(OS.get_cmdline_args()).any(func(arg: String) -> bool: return arg.begins_with("res://tests/"))

var _window := ColorRect.new()
var _player: AcePlayer
var _aborted := false
var _active := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_window.color = Color.BLACK
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)


## Name der Animation für Gegenstand `item_index` auf Körperplatz `slot`, "" = keine
static func animation_for(item_index: int, slot: String, female: bool) -> String:
	if item_index in NO_ANIMATION or not SLOT_ANIMATIONS.has(slot):
		return ""
	var part: String = SLOT_ANIMATIONS[slot]
	if part == "HELMET" and item_index in FRONTLETS:
		part = "FRONTL"
	if part in SHARED:
		return part
	return ("F_" if female else "M_") + part


## Läuft gerade eine Animation (der Charakterbildschirm gibt dann Klicks und Tasten an `abort`)
func is_active() -> bool:
	return _active


## Abbrechen: das Fenster verschwindet sofort
func abort() -> void:
	if not _active:
		return
	_aborted = true
	if _player != null:
		_player.stop()


## Die Animation zu Gegenstand `item_index` auf `slot` zeigen, das Fenster wächst aus `from` (Rechteck des
## Körperplatzes im Bildschirm). Kehrt zurück, wenn sie vorbei oder abgebrochen ist; false, wenn es keine gibt.
func play(item_index: int, slot: String, female: bool, from: Rect2) -> bool:
	var animation := animation_for(item_index, slot, female)
	if animation.is_empty() or not Settings.equip_animations or _active:
		return false
	_player = AcePlayer.new()
	_player.position = Vector2.ONE * Settings.animation_scale(SCALE)
	_player.scale = Vector2.ONE * Settings.animation_scale(SCALE)
	if not _player.load_only(animation):
		_player.free()
		_player = null
		return false
	_window.add_child(_player)
	_active = true
	_aborted = false
	visible = true
	var scale_factor: float = Settings.animation_scale(SCALE)
	var final := Rect2(WINDOW_CENTER - WINDOW_SIZE * scale_factor / 2.0, WINDOW_SIZE * scale_factor)
	var start := Rect2(from.get_center() - Vector2.ONE, Vector2.ONE * 2.0)
	_player.visible = false
	# Aufziehen: Ecke und Größe gleichmäßig vom Körperplatz zum Fenster
	for step in range(1, STEPS + 1):
		if _aborted:
			break
		_set_window(start, final, float(step) / STEPS)
		await _wait(STEP_SECONDS)
	if not _aborted:
		_set_window(start, final, 1.0)
		_player.visible = true
		if not instant:
			await _player.play_loaded(FPS)
	if not _aborted:
		await _wait(PAUSE_SECONDS)
	# Zuziehen auf die Mitte des Fensters
	var center := Rect2(final.get_center() - Vector2.ONE, Vector2.ONE * 2.0)
	_player.visible = false
	for step in range(STEPS - 1, -1, -1):
		if _aborted:
			break
		_set_window(center, final, float(step) / STEPS)
		await _wait(STEP_SECONDS)
	_player.queue_free()
	_player = null
	visible = false
	_active = false
	done.emit()
	return true


func _set_window(from: Rect2, to: Rect2, t: float) -> void:
	_window.position = from.position.lerp(to.position, t).round()
	_window.size = from.size.lerp(to.size, t).round()


func _wait(seconds: float) -> void:
	if instant or _aborted or not is_inside_tree():
		return
	await get_tree().create_timer(seconds).timeout
