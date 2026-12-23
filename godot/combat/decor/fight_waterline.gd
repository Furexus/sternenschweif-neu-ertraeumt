class_name FightWaterline
extends Node2D
## Wasser vor den Beinen einer Figur, die im Tiefen steht (`FightTerrain.update`): deckt den unteren Teil ihres Bilds zu,
## mit einem Kräuselring. Reine Anzeige.

const NODE := "Waterline"
const HEIGHT := 8
const HALF_WIDTH := 8.0
const WATER := [Color(0.08, 0.20, 0.38), Color(0.13, 0.31, 0.53), Color(0.58, 0.78, 0.90)]
const BOG := [Color(0.09, 0.14, 0.05), Color(0.14, 0.20, 0.07), Color(0.34, 0.40, 0.18)]

var _colors: Array = WATER
var _time := 0.0


static func show_on(figure: FightFigure, kind: FightGround.Kind) -> void:
	var line := figure.get_node_or_null(NODE) as FightWaterline
	var wet := kind in FightGround.DEEP   # `kind` ist NONE, wo Eis trägt
	if line == null:
		if not wet:
			return
		line = FightWaterline.new()
		line.name = NODE
		figure.add_child(line)
	line.visible = wet
	line._colors = BOG if kind == FightGround.Kind.SWAMP else WATER


func _process(delta: float) -> void:
	var before := int(_time * 5.0)
	_time += delta
	if int(_time * 5.0) != before:
		queue_redraw()


## Zeile für Zeile eine Raute mit runden Ecken, oben der helle Rand
func _draw() -> void:
	var step := int(_time * 5.0)
	for y in range(-HEIGHT, 2):
		var part := (y + HEIGHT / 2.0 - 0.5) / (HEIGHT / 2.0 + 1.0)
		var half := roundf(HALF_WIDTH * sqrt(maxf(1.0 - part * part, 0.0)))
		if half < 1.0:
			continue
		draw_rect(Rect2(-half, y, half * 2.0, 1), _colors[0 if (y + step) % 4 else 1])
		# Kräusel nur, wo die Beine eintauchen
		if y < -HEIGHT + 3:
			var ripple := half - float(step % 3)
			draw_rect(Rect2(-ripple, y, 2, 1), _colors[2])
			draw_rect(Rect2(ripple - 2.0, y, 2, 1), _colors[2])
