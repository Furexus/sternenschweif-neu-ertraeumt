class_name FigureHull
extends RefCounted
## Zugriff auf den Shader einer Kampffigur (`figure_hull.gdshader`): legt ihn bei Bedarf an und setzt alle Werte einmal,
## denn ein nie gesetzter Wert lässt sich nicht animieren.

const SHADER := preload("res://combat/magic/figure_hull.gdshader")
const DEFAULTS := {
	&"rim_color": Color(0, 0, 0, 0), &"rim_pulse": 0.0, &"tint": Color(0, 0, 0, 0), &"opacity": 1.0, &"scales": 0.0,
	&"flames": 0.0, &"flash_color": Color.WHITE, &"flash": 0.0, &"stone": -1.0, &"reveal": 1000.0, &"scan": -1.0,
	&"dissolve": 0.0, &"ghost": 0.0, &"waterline": 1000.0,
}


static func of(figure: FightFigure) -> ShaderMaterial:
	var hull := figure.material as ShaderMaterial
	if hull == null or hull.shader != SHADER:
		hull = ShaderMaterial.new()
		hull.shader = SHADER
		for key: StringName in DEFAULTS:
			hull.set_shader_parameter(key, DEFAULTS[key])
		figure.material = hull
	return hull


## Höhe der Figur in Pixeln (Bild ohne den durchsichtigen Rand); ohne Bild ein Mittelwert
static func height(figure: FightFigure) -> float:
	var frames := figure.sprite_frames
	if frames == null or not frames.has_animation(figure.animation) or frames.get_frame_count(figure.animation) == 0:
		return 40.0
	var image := frames.get_frame_texture(figure.animation, mini(figure.frame, frames.get_frame_count(figure.animation) - 1))
	var top := figure.offset.y + ((image as AtlasTexture).margin.position.y if image is AtlasTexture else 0.0)
	return clampf(-top, 12.0, 90.0)
