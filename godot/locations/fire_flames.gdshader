// Flamme auf einem aufrechten Rechteck, das sich um die Hochachse zur Kamera dreht (`TextureAnimation`, Feuer
// „Modern“): aufsteigendes Rauschen, in wenige Farbstufen und grobe Pixel zerlegt, damit sie zur Pixelgrafik passt.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform vec2 pixels = vec2(22.0, 30.0);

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
	vec3 away = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	away.y = 0.0;
	vec3 front = normalize(away + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), front));
	float size = length(MODEL_MATRIX[1].xyz);
	mat4 turned = mat4(vec4(side * size, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(front * size, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
}

void fragment() {
	vec2 p = (floor(UV * pixels) + 0.5) / pixels;
	float height = 1.0 - p.y;
	float rise = TIME * 1.9 + seed;
	float n = noise(vec2(p.x * 4.0 + seed, p.y * 3.0 + rise)) * 0.6 + noise(vec2(p.x * 9.0 - seed, p.y * 6.0 + rise * 1.7)) * 0.4;
	float sway = (noise(vec2(height * 2.0, rise)) - 0.5) * 0.3 * height;
	float body = 1.0 - abs(p.x - 0.5 + sway) * 2.0 / mix(0.95, 0.35, height);
	float heat = body * 0.9 + n * 0.75 - height * 0.85;
	if (heat < 0.3) {
		discard;
	}
	vec3 color = heat > 0.95 ? vec3(1.0, 0.93, 0.6) : (heat > 0.7 ? vec3(1.0, 0.66, 0.16)
			: (heat > 0.48 ? vec3(0.95, 0.33, 0.05) : vec3(0.55, 0.09, 0.02)));
	ALBEDO = color;
}
