shader_type canvas_item;
// Gitterlinien der Felder unter der Gardianum-Kuppel (`MagicDome`): dieselbe Kachel wie das Raster des Bretts, die
// schwarzen Linien wechseln langsam zwischen dem Blau der Kuppel und Schwarz.

uniform vec4 color : source_color = vec4(0.3, 0.58, 1.0, 1.0);
// Wechsel je Sekunde (Bogenmaß)
uniform float speed = 1.7;
// So viel Blau bleibt auch im dunkelsten Moment
uniform float lowest : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	float wave = mix(lowest, 1.0, 0.5 + 0.5 * sin(TIME * speed));
	COLOR = vec4(color.rgb * wave, COLOR.a);
}
