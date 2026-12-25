shader_type canvas_item;
// Boden rings um das Kampffeld (FightSurroundings, A130). Auf dem Brett zeigt er das Hintergrundbild unverändert; wo es fehlt
// (rechts und unten abgeschnitten) oder das Brett endet, setzt er ganze Bodenstücke aus derselben Tiefe des Bilds ein.

uniform sampler2D background : filter_nearest, repeat_disable;
uniform sampler2D fields : filter_nearest, repeat_disable;   // r = Feld gehört zum Brett, g = Fugen auch außerhalb (Innenräume, Planken)
uniform ivec2 first = ivec2(0);   // Feld im ersten Bildpunkt von fields
uniform float dim = 1.0;          // Helligkeit außerhalb des Bretts

varying vec2 place;
const vec2 ORIGIN = vec2(10.0, 116.0);
const ivec2 PICTURE = ivec2(320, 200);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 57.31);
}

ivec2 center(ivec2 f) {
	return ivec2(10 + 10 * (f.x + f.y), 116 + 5 * (f.x - f.y));
}

bool is_joint(vec3 c) {
	return max(c.r, max(c.g, c.b)) < 0.03;
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	ivec2 px = ivec2(floor(place));
	vec2 d = vec2(px) + 0.5 - ORIGIN;
	vec2 p = vec2(d.x / 10.0 + d.y / 5.0, d.x / 10.0 - d.y / 5.0) / 2.0;
	ivec2 here = ivec2(floor(p + 0.5));
	ivec2 size = textureSize(fields, 0);
	vec2 info = texelFetch(fields, clamp(here - first, ivec2(0), size - ivec2(1)), 0).rg;
	bool on_board = info.r > 0.5;
	int row = here.x - here.y;
	bool painted = here.x >= 0 && here.y >= 0 && here.y <= 23 && row <= 14
			&& px.x >= 0 && px.x < PICTURE.x - 1 && px.y >= 0 && px.y < PICTURE.y;
	vec3 color;
	if (on_board && painted) {
		color = texelFetch(background, px, 0).rgb;
	} else {
		// ein ganz sichtbares Feld derselben Bildzeile (x - y), damit Licht und Tiefe weiterlaufen
		int depth = clamp(row, -21, 14);
		int low = max(0, depth);
		int high = min(23 + depth, (29 + depth) / 2);
		ivec2 source = ivec2(low + int(hash(vec2(here) + 0.5) * float(high - low + 1)), 0);
		source.y = source.x - depth;
		ivec2 offset = px - center(here);
		color = texelFetch(background, center(source) + offset, 0).rgb;
		if (is_joint(color) && !on_board && info.g < 0.5) {   // ohne Raster: Bildpunkt von weiter innen im Bodenstück
			vec2 inner = vec2(offset) * (0.45 + 0.35 * hash(vec2(px)));
			color = texelFetch(background, center(source) + ivec2(round(inner)), 0).rgb;
			if (is_joint(color)) {
				color = texelFetch(background, center(source) + ivec2(round(inner * 0.5)), 0).rgb;
			}
		}
	}
	if (px.y < 0) {   // über dem Bild wird es nach hinten weiter dunkler
		color *= mix(0.45, 1.0, smoothstep(-130.0, 0.0, float(px.y)));
	}
	COLOR = vec4(on_board ? color : color * dim, 1.0);
}
