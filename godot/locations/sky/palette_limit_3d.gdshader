shader_type spatial;
// Palettenbegrenzer der 3D-Ansicht (G3.5d), als Vollbild-Viereck vor der Kamera (`LocationSky`): jede Farbe wird durch
// die nächste Farbe der Szenenpalette des Orts ersetzt (Farbtabelle aus tools/palette_godot.py, 32 Stufen je Kanal,
// x = b * 32 + r, y = g). Himmelspixel (über die Tiefe erkannt) dürfen außerdem die Zusatzfarben nehmen
// (`extra_colors`, `SkySteps`) – die nächste Farbe gewinnt, mit `dither` gemischt zwischen den zwei nächsten.
// Durchsichtiges (Regen, Schnee) zeichnet Godot danach; es behält seine Farben.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

const int MAX_EXTRA = 64;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D lut : filter_nearest;
// Zusatzfarben des Himmels (sRGB) und ihre Zahl
uniform vec3 extra_colors[64];
uniform int extra_count = 0;
uniform bool dither = false;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 palette(vec3 srgb) {
	vec3 cell = floor(clamp(srgb, 0.0, 1.0) * 31.999);
	vec2 uv = (vec2(cell.b * 32.0 + cell.r, cell.g) + 0.5) / vec2(1024.0, 32.0);
	return texture(lut, uv).rgb;
}

float bayer(vec2 pixel) {
	ivec2 p = ivec2(mod(pixel, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[p.x + p.y * 4]) + 0.5) / 16.0;
}

void fragment() {
	vec3 srgb = to_srgb(clamp(textureLod(screen_texture, SCREEN_UV, 0.0).rgb, 0.0, 1.0));
	vec3 result = palette(srgb);
	// umgekehrte Tiefe (Godot 4.3+): der Himmel liegt bei 0
	bool sky = textureLod(depth_texture, SCREEN_UV, 0.0).r <= 0.0;
	if (sky && extra_count > 0) {
		// die zwei nächsten Kandidaten: Palettenfarbe und Zusatzfarben
		vec3 best = result;
		float best_d = distance(srgb, result);
		vec3 second = result;
		float second_d = 1e9;
		for (int i = 0; i < MAX_EXTRA; i++) {
			if (i >= extra_count) {
				break;
			}
			float d = distance(srgb, extra_colors[i]);
			if (d < best_d) {
				second = best;
				second_d = best_d;
				best = extra_colors[i];
				best_d = d;
			} else if (d < second_d) {
				second = extra_colors[i];
				second_d = d;
			}
		}
		result = best;
		if (dither && second_d < 1e8) {
			// Anteil der zweiten Farbe nach dem Abstand: genau in der Mitte 50 %
			float share = best_d / max(best_d + second_d, 1e-5);
			if (bayer(FRAGCOORD.xy) < share) {
				result = second;
			}
		}
	}
	ALBEDO = to_linear(result);
}
