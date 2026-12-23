class_name TimeDisplay
extends Control
## Zeitanzeige im Bogen unter dem Schädel (G3.5c, `docs/regeln/HIMMEL_UND_LICHT.md` 4):
## Himmel, Sonne bzw. Mond und Berge aus TIMEDISP.NVF übereinander, Pixel für Pixel wie im Original
## (unten im Bogen, das Originalbild ab `ORIGIN_X`, links und rechts gekachelt). Sonne und Mond wandern
## auf dem Bogen des Originals (`SkyState.display_step`/`display_height`); neu gesetzt wird nur, wenn
## sich der Schritt oder Tag/Nacht ändert. Über dem Bild füllt die oberste Himmelsfarbe den Rest des
## Bogens. Ein Klick öffnet das Menü „Spiel-Optionen“ (`LogoMenu`: Datum und Uhrzeit, Spiel-Optionen, Tagebuch,
## Credits – Nutzerwunsch; Datum und Uhrzeit allein bleiben auf F4).

## Hier beginnt das Originalbild (72 Pixel breit) im Bogen; Sonne bzw. Mond stehen bei ORIGIN_X + Schritt
const ORIGIN_X := 24

## Bilder aus der Pipeline (`tools/icons.py export … --datei TIMEDISP.NVF`)
@export_dir var image_dir := "res://assets/nlt/ui/time_display"

var _frames: Array[Texture2D] = []
## Zuletzt gezeigt: Tag und Schritt (−1 = noch nichts)
var _shown_day := false
var _shown_step := -1

@onready var _fill: ColorRect = $Fill
@onready var _sky: TextureRect = $Picture/Sky
@onready var _body: TextureRect = $Picture/Body
@onready var _front: TextureRect = $Picture/Front


func _ready() -> void:
	for frame in SkyState.DisplayFrame.size():
		var path := "%s/%03d.png" % [image_dir, frame]
		_frames.append(load(path) if ResourceLoader.exists(path) else null)


func _process(_delta: float) -> void:
	show_state(SkyState.now(SkyState.Place.CITY))


## Anzeige für einen Zustand (Prüfszenen rufen das mit festen Zeiten)
func show_state(state: SkyState) -> void:
	if state.display_day == _shown_day and state.display_step == _shown_step:
		return
	_shown_day = state.display_day
	_shown_step = state.display_step
	var sky := _frames[SkyState.DisplayFrame.DAY_SKY if state.display_day else SkyState.DisplayFrame.NIGHT_SKY]
	_sky.texture = sky
	_front.texture = _frames[SkyState.DisplayFrame.DAY_FRONT if state.display_day else SkyState.DisplayFrame.NIGHT_FRONT]
	_body.texture = _frames[state.display_sprite()]
	_body.position = Vector2(ORIGIN_X + state.display_step, state.display_height())
	if sky != null:
		_fill.color = sky.get_image().get_pixel(sky.get_width() >> 1, 0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and (InputManager.is_active(InputManager.Context.EXPLORATION)
				or InputManager.is_active(InputManager.Context.TRAVEL) or InputManager.is_active(InputManager.Context.CAMP)):
		accept_event()
		LogoMenu.run(true)
