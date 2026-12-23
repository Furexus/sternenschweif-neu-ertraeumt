class_name TitleSequence
extends CanvasLayer
## Titelablauf beim Programmstart (G9.2, Nutzerentscheidungen 07.11.2026 und 19.12.2026): „Made with Godot“ → Hinweise
## (Marken, Urheber, Nachbau) → Studio → eigenes Titelbild mit Version unten links. Das Titelbild bleibt stehen, bis der
## Spieler eine Taste drückt bzw. klickt („Drücke eine beliebige Taste …“, damit der Titeltrack ganz zu hören ist);
## danach öffnet `main.gd` das Hauptmenü. Aufbau und Texte stehen in `TitleSequence.tscn`; das Skript blendet nur. Ein
## Klick bzw. eine Taste springt zum nächsten Schritt, Esc gleich zum Titelbild.
##
##     await title.play()

signal finished

## Hinweis auf dem Titelbild (Nutzerwunsch 19.12.2026)
const TEXT_PROMPT := "Drücke eine beliebige Taste, um fortzusetzen."
## Musik des Vorspanns (THETRAIL)
const TITLE_MUSIC := 45

## Titelbild (eigene Grafik, `assets/eigen/title/`); fehlt es, bleibt der erste Schritt schwarz
@export_file("*.png") var title_image_path := "res://assets/eigen/title/dsa2_title.png"
## Dauer der Schritte (Sekunden), der Blenden und die Mindestzeit, bevor ein Klick weiterschaltet
@export var logo_seconds := 3.0
@export var notice_seconds := 10.0
@export var studio_seconds := 3.5
@export var fade_seconds := 0.8
@export var min_seconds := 0.4

var _skip_step := false
var _skip_all := false
var _shown_for := 0.0

@onready var _fade: ColorRect = %Fade
@onready var _steps: Array[Control] = [%GodotLogo, %Notice, %Studio, %TitleImage]
## Läuft das Titelbild (letzter Schritt, wartet auf eine Taste)?
var _waiting := false
var _blink := 0.0


func _ready() -> void:
	if ResourceLoader.exists(title_image_path):
		(%TitleImage as TextureRect).texture = load(title_image_path)
	for step in _steps:
		step.visible = false
	(%Version as Label).text = "Version " + GameVersion.text()
	(%Prompt as Label).text = tr(TEXT_PROMPT)
	_fade.color.a = 1.0


## Alle Schritte nacheinander; endet schwarz
func play() -> void:
	# erst nach dem Einhängen (`_ready`) laufen lassen
	if not is_node_ready():
		await ready
	# Musik 45 (THETRAIL) wie im Original: läuft während des Vorspanns und endet danach
	Music.play_id(TITLE_MUSIC)
	for step in _steps.slice(0, -1):
		if _skip_all:
			break
		await _show(step)
	# Esc überspringt nur bis zum Titelbild; das wartet immer auf eine Taste
	_skip_all = false
	await _show(%TitleImage)
	_fade.color.a = 1.0
	Music.stop()
	finished.emit()


func _show(step: Control) -> void:
	for other in _steps:
		other.visible = other == step
	await _blend(0.0)
	_skip_step = false
	_shown_for = 0.0
	var hold: float = {%GodotLogo: logo_seconds, %Notice: notice_seconds}.get(step, studio_seconds)
	_waiting = step == %TitleImage
	while (_waiting or _shown_for < hold) and not _skip_step and not _skip_all:
		await get_tree().process_frame
		_shown_for += get_process_delta_time()
		if _waiting:
			# Hinweis sanft pulsieren lassen
			_blink += get_process_delta_time()
			(%Prompt as Label).modulate.a = 0.55 + 0.45 * cos(_blink * 2.5)
	_waiting = false
	await _blend(1.0)
	step.visible = false


func _blend(alpha: float) -> void:
	if _skip_all:
		_fade.color.a = 1.0
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, fade_seconds)
	await tween.finished


func _input(event: InputEvent) -> void:
	var pressed := (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel") and not _waiting:
		_skip_all = true
	elif _shown_for >= min_seconds:
		_skip_step = true
