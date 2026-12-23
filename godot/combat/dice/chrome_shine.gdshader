// Chrom-Glanz für Text (Würfelfenster, docs/formate/WUERFELFENSTER.md): Ein heller Lichtstreifen
// wandert schräg über die Schrift. `progress` läuft von 0 (links) bis 1 (rechts); das Skript
// animiert es. `extent` ist die Größe des Labels in Pixeln (Bezug für die Lage des Streifens).
shader_type canvas_item;

uniform float progress = -1.0;
uniform vec2 extent = vec2(100.0, 20.0);
// Breite des Streifens im Verhältnis zur Labelbreite
uniform float band_width = 0.15;
// Schräge: so viel Breite verschiebt sich der Streifen von oben nach unten
uniform float slant = 0.35;
uniform vec4 shine_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.9;

varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec4 color = texture(TEXTURE, UV) * COLOR;
	vec2 p = local_position / extent;
	float position = p.x + (1.0 - p.y) * slant;
	float distance_to_band = abs(position - progress * (1.0 + slant));
	float shine = (1.0 - smoothstep(0.0, band_width, distance_to_band)) * strength;
	color.rgb = mix(color.rgb, shine_color.rgb, shine);
	COLOR = color;
}
