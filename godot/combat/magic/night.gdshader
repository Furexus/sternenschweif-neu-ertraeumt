shader_type canvas_item;
// Zauber Dunkelheit: Nacht über dem ganzen Kampfbild, um jede Figur bleibt ein schwacher Schein (`SpellVisuals`).

const int MAX_LIGHTS = 32;
uniform vec2 lights[MAX_LIGHTS];
uniform int light_count = 0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(0.02, 0.02, 0.09, 1.0);

varying vec2 board;

void vertex() {
	board = VERTEX;
}

void fragment() {
	vec2 p = floor(board / 2.0) * 2.0;
	float light = 0.0;
	for (int i = 0; i < light_count; i++) {
		vec2 away = p - lights[i];
		light = max(light, 1.0 - smoothstep(14.0, 46.0, length(vec2(away.x, away.y * 1.6))));
	}
	COLOR = vec4(color.rgb, strength * mix(0.8, 0.2, light));
}
