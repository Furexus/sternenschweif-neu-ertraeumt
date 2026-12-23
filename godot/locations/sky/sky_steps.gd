@tool
class_name SkySteps
extends Resource
## Zusätzliche Farben für den Himmel je Wetterstufe (0 klar … 4 Unwetter), wenn der Palettenbegrenzer an ist
## (`Settings.palette_limit`). Der Begrenzer bleibt: Jedes Pixel der 3D-Ansicht wird auf die Szenenpalette des Orts
## gelegt; Himmelspixel (moderner Himmel) dürfen zusätzlich diese Farben nehmen – die jeweils nächste gewinnt. So
## bekommt der Verlauf mehr Stufen als die wenigen Blautöne der Palette (weniger Banding).
##
## - `gradient_colors`: so viele Zusatzfarben gleichmäßig entlang des aktuellen Verlaufs Horizont → Zenit (sie folgen
##   Tageszeit, Dämmerung und Bewölkung); 0 = keine.
## - `cloud_colors`: so viele Zusatzfarben zwischen Wolkenschatten und Wolkenlicht; 0 = keine.
## - `manual_colors`: eigene Zusatzfarben je Wetterstufe (fest, von Hand im Inspector).
## - `dither`: geordnetes Dithering (Bayer 4 × 4) zwischen den zwei nächsten Farben statt harter Kanten.
##
## Eingestellt wird in `locations/sky/SkyPreview.tscn` (alle Wetterstufen nebeneinander im Editor); das Spiel liest
## dieselbe Datei `sky_steps.tres` (`LocationSky.steps`). Zusammen höchstens `MAX_COLORS` Zusatzfarben.

const LEVELS := 5
const MAX_COLORS := 64

@export var gradient_colors: PackedInt32Array = PackedInt32Array([8, 8, 6, 6, 6]):
	set(value):
		gradient_colors = value
		emit_changed()
@export var cloud_colors: PackedInt32Array = PackedInt32Array([0, 4, 4, 4, 4]):
	set(value):
		cloud_colors = value
		emit_changed()
@export var manual_colors: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray(),
		PackedColorArray(), PackedColorArray()]:
	set(value):
		manual_colors = value
		emit_changed()
@export var dither: Array[bool] = [true, true, true, true, true]:
	set(value):
		dither = value
		emit_changed()


func gradient(level: int) -> int:
	return gradient_colors[level] if level >= 0 and level < gradient_colors.size() else 0


func clouds(level: int) -> int:
	return cloud_colors[level] if level >= 0 and level < cloud_colors.size() else 0


func manual(level: int) -> PackedColorArray:
	return manual_colors[level] if level >= 0 and level < manual_colors.size() else PackedColorArray()


func dithered(level: int) -> bool:
	return dither[level] if level >= 0 and level < dither.size() else false


## Gibt es für diese Wetterstufe überhaupt Zusatzfarben?
func any(level: int) -> bool:
	return gradient(level) > 0 or clouds(level) > 0 or not manual(level).is_empty()
