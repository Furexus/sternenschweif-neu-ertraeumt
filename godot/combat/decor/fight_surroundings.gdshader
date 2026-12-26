shader_type canvas_item;
// Boden rings um das Kampffeld (FightSurroundings, A130). Auf dem Brett zeigt er das Hintergrundbild unverändert; wo es fehlt
// (rechts und unten abgeschnitten) oder das Brett endet, setzt er ganze Bodenstücke aus derselben Tiefe des Bilds ein.

uniform sampler2D background : filter_nearest, repeat_disable;
uniform sampler2D fields : filter_nearest, repeat_disable;   // r = Feld gehört zum Brett, g = Fugen auch außerhalb (Innenräume, Planken)
uniform ivec2 first = ivec2(0);   // Feld im ersten Bildpunkt von fields
uniform float dim = 1.0;          // Helligkeit außerhalb des Bretts

// Gelände (FightRelief): r = Höhe in Bildpunkten, g = Bewuchs; ramps = Farbstufen (Bewuchs, zweiter Bewuchs, Felskante)
uniform bool has_relief = false;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D ramps : filter_nearest, repeat_disable;
uniform vec2 relief_first = vec2(0.0);
uniform float highest = 0.0;
// Farbtabelle aller Szenenpaletten (tools/palette_godot.py): Das Gelände bleibt in den Farben des Originals
uniform bool has_lut = false;
uniform sampler2D lut : filter_nearest, repeat_disable;
// Erhöhtes Deck: ab dieser Zeile y und so viele Bildpunkte höher (0 = keins)
uniform float upper_from = 0.0;
uniform float upper_height = 0.0;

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

vec2 field_of(vec2 at) {
	vec2 d = at + 0.5 - ORIGIN;
	return vec2(d.x / 10.0 + d.y / 5.0, d.x / 10.0 - d.y / 5.0) / 2.0;
}

vec2 relief_at(vec2 field) {
	return texture(relief, ((field - relief_first) * 2.0 + 0.5) / vec2(textureSize(relief, 0))).rg;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Höhe des Geländes, das in diesem Bildpunkt zu sehen ist: Ein Punkt der Höhe h liegt h Bildpunkte über seinem Fuß
float seen_height(ivec2 px) {
	for (float h = ceil(highest); h >= 1.0; h -= 1.0) {
		if (relief_at(field_of(vec2(px) + vec2(0.0, h))).r >= h) {
			return h;
		}
	}
	return 0.0;
}

vec3 ramp(int row, float tone) {
	return texelFetch(ramps, ivec2(int(clamp(tone, 0.0, 0.999) * 7.0), row), 0).rgb;
}

vec3 floor_color(ivec2 px, bool on_board, float joints) {
	ivec2 here = ivec2(floor(field_of(vec2(px)) + 0.5));
	int row = here.x - here.y;
	bool painted = here.x >= 0 && here.y >= 0 && here.y <= 23 && row <= 14
			&& px.x >= 0 && px.x < PICTURE.x - 1 && px.y >= 0 && px.y < PICTURE.y;
	if (on_board && painted) {
		return texelFetch(background, px, 0).rgb;
	}
	// ein ganz sichtbares Feld derselben Bildzeile (x - y), damit Licht und Tiefe weiterlaufen
	int depth = clamp(row, -21, 14);
	int low = max(0, depth);
	int high = min(23 + depth, (29 + depth) / 2);
	ivec2 source = ivec2(low + int(hash(vec2(here) + 0.5) * float(high - low + 1)), 0);
	source.y = source.x - depth;
	ivec2 offset = px - center(here);
	vec3 color = texelFetch(background, center(source) + offset, 0).rgb;
	if (is_joint(color) && !on_board && joints < 0.5) {   // ohne Raster: Bildpunkt von weiter innen im Bodenstück
		vec2 inner = vec2(offset) * (0.45 + 0.35 * hash(vec2(px)));
		color = texelFetch(background, center(source) + ivec2(round(inner)), 0).rgb;
		if (is_joint(color)) {
			color = texelFetch(background, center(source) + ivec2(round(inner * 0.5)), 0).rgb;
		}
	}
	return color;
}

void fragment() {
	ivec2 px = ivec2(floor(place));
	ivec2 here = ivec2(floor(field_of(vec2(px)) + 0.5));
	ivec2 size = textureSize(fields, 0);
	vec2 info = texelFetch(fields, clamp(here - first, ivec2(0), size - ivec2(1)), 0).rg;
	bool on_board = info.r > 0.5;
	vec3 color;
	if (on_board || !has_relief) {
		ivec2 raised = px + ivec2(0, int(upper_height));
		if (!on_board && upper_height > 0.0 && floor(field_of(vec2(raised)).y + 0.5) >= upper_from) {
			px = raised;
		}
		color = floor_color(px, on_board, info.g);
	} else {
		float h = seen_height(px);
		ivec2 ground = px + ivec2(0, int(h));   // Fußpunkt der Stelle
		vec2 field = field_of(vec2(ground));
		color = floor_color(ground, false, info.g);
		float left = relief_at(field - vec2(0.3, 0.0)).r;
		float right = relief_at(field + vec2(0.3, 0.0)).r;
		float front = relief_at(field - vec2(0.0, 0.3)).r;
		float back = relief_at(field + vec2(0.0, 0.3)).r;
		// ein Feld ist 14,14 Einheiten breit, eine Einheit Höhe 0,866 Bildpunkte; Licht wie auf den Bildern der Dekoration
		vec3 normal = normalize(vec3((left - right) / 7.35, (front - back) / 7.35, 1.0));
		float light = dot(normal, vec3(-0.136, -0.708, 0.694));
		float grain = hash(vec2(ground) * 1.7 + 3.0);
		float mottle = noise(vec2(ground) * vec2(0.09, 0.18));
		float cover = relief_at(field).g + (grain - 0.5) * 0.10 + (mottle - 0.5) * 0.16;
		if (cover > 0.24) {
			color = ramp(0, 0.10 + 0.52 * light + (mottle - 0.5) * 0.5 + (grain - 0.5) * 0.34);
		} else if (cover < -0.44) {
			color = ramp(1, 0.02 + 0.52 * light + (mottle - 0.5) * 0.5 + (grain - 0.5) * 0.34);
		} else {
			color *= clamp(0.25 + 1.08 * light, 0.4, 1.35);
		}
		float ledge = noise(vec2((field.x + field.y) * 3.0, h * 0.42)) - 0.5;
		if (normal.z + ledge * 0.12 < 0.66) {   // schroffe Kante: Schichten und Risse
			float crack = noise(vec2((field.x + field.y) * 7.0, h * 0.10));
			color = ramp(2, 0.24 + 0.72 * max(light, 0.0) + ledge * 0.55 - (crack > 0.76 ? 0.22 : 0.0) + (grain - 0.5) * 0.14);
		}
		// Schatten hinter einer Kuppe, damit sie sich vom Boden dahinter abhebt
		float below = seen_height(px + ivec2(0, 2));
		if (below - h > 4.0) {
			color *= 0.62;
		} else if (seen_height(px + ivec2(0, 5)) - h > 7.0) {
			color *= 0.80;
		}
		if (has_lut) {
			ivec3 cell = ivec3(floor(clamp(color, 0.0, 1.0) * 31.999));
			color = texelFetch(lut, ivec2(cell.b * 32 + cell.r, cell.g), 0).rgb;
		}
	}
	if (px.y < 0) {   // über dem Bild wird es nach hinten weiter dunkler
		color *= mix(0.45, 1.0, smoothstep(-130.0, 0.0, float(px.y)));
	}
	COLOR = vec4(on_board ? color : color * dim, 1.0);
}
