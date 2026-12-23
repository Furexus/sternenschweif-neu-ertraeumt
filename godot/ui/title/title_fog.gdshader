shader_type canvas_item;
// Animierter Bodennebel über dem Hintergrund des Hauptmenüs (Nutzerwunsch 19.12.2026): nur im unteren Teil des Bilds
// (`height`, Anteil von unten), nach oben weich ausgeblendet, leicht durchsichtig; zwei Schichten Rauschen ziehen
// verschieden schnell seitwärts. Im Raster des Spielbilds gerechnet (pixelig wie das Bild).

uniform vec2 pixel_size = vec2(640.0, 360.0);
uniform vec4 fog_color : source_color = vec4(0.72, 0.79, 0.80, 1.0);
// Höchste Deckkraft (ganz unten, an dichten Stellen)
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
// Höhe des Nebels als Anteil des Bilds von unten
uniform float height : hint_range(0.0, 1.0) = 0.3;
// Seitwärtszug in Pixeln je Sekunde
uniform float drift = 9.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = floor(UV * pixel_size);
	float from_bottom = 1.0 - UV.y;
	// oben klar: nur im unteren Anteil, zum oberen Rand des Nebels weich auslaufend
	float mask = 1.0 - smoothstep(height * 0.25, height, from_bottom);
	if (mask <= 0.0) {
		discard;
	}
	float t = TIME;
	float a = fbm(vec2(p.x + t * drift, p.y * 2.2) / 70.0);
	float b = fbm(vec2(p.x - t * drift * 0.6 + 400.0, p.y * 2.6 + t * 1.5) / 45.0);
	float density = smoothstep(0.25, 0.8, a * 0.6 + b * 0.5);
	COLOR = vec4(fog_color.rgb, fog_color.a * opacity * mask * (0.35 + 0.65 * density));
}
