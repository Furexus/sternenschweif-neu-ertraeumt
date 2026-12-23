shader_type canvas_item;
// Hagelschlag (A99): Hagelkörner fallen schräg in die Fläche (Raute der 3 × 3 Felder) und springen am Boden auf. Die
// Körner sind kleine Pixelblöcke in Spalten zu 3 px, jede Spalte mit eigener Geschwindigkeit und Phase; `strength`
// blendet das Ganze ein und aus.

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform vec4 stone_color : source_color = vec4(0.88, 0.93, 1.0, 1.0);
uniform vec4 veil_color : source_color = vec4(0.55, 0.62, 0.75, 0.28);

varying vec2 board;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	board = VERTEX;
}

void fragment() {
	vec2 p = floor(board);
	// leichte Schräge: der Wind treibt die Körner nach rechts
	float x = p.x - p.y * 0.25;
	float column = floor(x / 3.0);
	float speed = 70.0 + hash(vec2(column, 1.0)) * 50.0;
	float y = p.y + TIME * speed + hash(vec2(column, 2.0)) * 97.0;
	float slot = floor(y / 11.0);
	float inside = fract(y / 11.0);
	float stone = step(0.62, hash(vec2(column, slot))) * step(inside, 0.2) * step(fract(x / 3.0), 0.67);
	// Aufspritzer: kurz aufblitzende Punkte am Boden
	float splash = step(0.985, hash(vec2(p.x, floor(TIME * 12.0) + p.y * 7.0)));
	vec4 color = mix(veil_color, stone_color, max(stone, splash));
	COLOR = vec4(color.rgb, color.a * strength);
}
