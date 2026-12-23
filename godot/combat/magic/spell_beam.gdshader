shader_type canvas_item;
// Strahl vom Zaubernden zum Ziel (`SpellVisuals`): `wave` = 0 Flammenlanze (Ignifaxius), 1 Druckwelle (Fulminictus,
// nur eine Verzerrung des Bilds). Rechnet in ganzen Pixeln des Bretts.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 from_point;
uniform vec2 to_point;
uniform float head : hint_range(0.0, 1.3) = 0.0;
uniform float tail : hint_range(0.0, 1.3) = 0.0;
uniform float width = 6.0;
uniform float wave = 0.0;

varying vec2 board;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	board = VERTEX;
}

void fragment() {
	vec2 p = floor(board) + 0.5;
	vec2 way = to_point - from_point;
	float reach = max(length(way), 1.0);
	vec2 dir = way / reach;
	float along = dot(p - from_point, dir);
	float across = dot(p - from_point, vec2(-dir.y, dir.x));
	if (wave > 0.5) {
		// mehrere Fronten hintereinander, gewölbt
		float front = head * reach - across * across * 0.02;
		float behind = front - along;
		float ripple = sin(behind * 0.55) * exp(-max(behind, 0.0) * 0.045) * step(0.0, behind);
		float side = 1.0 - smoothstep(width * 0.6, width * 1.3, abs(across));
		float inside = step(0.0, along) * step(along, reach + 6.0);
		float amount = ripple * side * inside * (1.0 - tail);
		vec4 seen = textureLod(screen_texture, SCREEN_UV - round(dir * amount * 5.0) * SCREEN_PIXEL_SIZE, 0.0);
		COLOR = vec4(seen.rgb + max(amount, 0.0) * 0.16, step(0.02, abs(amount)));
	} else {
		float n = noise(vec2(along * 0.11 - TIME * 13.0, across * 0.28 + TIME * 2.0)) * 0.65
				+ noise(vec2(along * 0.3 - TIME * 21.0, across * 0.6)) * 0.35;
		float grow = width * (0.35 + 0.65 * smoothstep(0.0, 0.8, along / reach));
		float edge = abs(across) / grow + (n - 0.45) * 1.1;
		float on = step(edge, 1.0) * step(tail * reach + n * 9.0, along) * step(along, min(head * reach + n * 9.0 - 4.0, reach + 2.0));
		vec3 color = edge < 0.25 ? vec3(1.0, 0.98, 0.8) : (edge < 0.5 ? vec3(1.0, 0.82, 0.28)
				: (edge < 0.78 ? vec3(0.98, 0.48, 0.08) : vec3(0.75, 0.16, 0.05)));
		COLOR = vec4(color, on * (edge < 0.78 ? 1.0 : 0.75));
	}
}
