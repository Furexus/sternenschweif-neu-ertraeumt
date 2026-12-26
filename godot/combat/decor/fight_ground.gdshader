shader_type canvas_item;
// Boden des Kampffelds (FightGround): je Feld eine Art (fields.r) und ob es zum Brett gehört (fields.g). Ufer und Wegränder
// entstehen aus einer weichen Verteilung über die Nachbarfelder, gezeichnet wird in ganzen Bildpunkten und festen Farbstufen.

uniform sampler2D fields : filter_nearest, repeat_disable;   // b = außerhalb des Bretts (FightSurroundings)
uniform ivec2 corner = ivec2(-1);   // Feld im ersten Bildpunkt von fields
uniform float outer_dim = 1.0;     // Helligkeit außerhalb des Bretts
uniform float snow = 0.0;
uniform float frozen = 0.0;   // Wasser als Eis, Löcher (Art 6) bleiben offen
// Schiff (FightSurroundings): Umriss des Rumpfs [links x, rechts x, Beginn des Bugs y, Bugspitze y], ringsum offenes Wasser ohne Ufer
uniform bool at_sea = false;
uniform vec4 hull = vec4(0.0);
uniform vec2 upper = vec2(0.0);   // Achterdeck: ab dieser Zeile y, so viele Bildpunkte höher
uniform float clouds = 0.0;   // Stärke der ziehenden Wolkenschatten

varying vec2 place;
const vec2 ORIGIN = vec2(10.0, 116.0);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 57.31);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

ivec2 field(ivec2 cell) {
	ivec2 size = textureSize(fields, 0);
	vec4 v = texelFetch(fields, clamp(cell - corner, ivec2(0), size - ivec2(1)), 0);
	return ivec2(int(v.r * 255.0 + 0.5), int(v.g + 0.5));
}

// Pflastersteine: x = Abstand zur Fuge, y = Zufall je Stein
vec2 stones(vec2 p, float spread) {
	vec2 i = floor(p);
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = i + vec2(float(x), float(y));
			vec2 m = c + 0.5 + (vec2(hash(c), hash(c + 71.0)) - 0.5) * spread;
			float d = distance(m, p);
			if (d < first) {
				second = first;
				first = d;
				id = hash(c + 13.0);
			} else {
				second = min(second, d);
			}
		}
	}
	return vec2(second - first, id);
}

vec3 step5(float v, vec3 a, vec3 b, vec3 c, vec3 d, vec3 e) {
	return v < 0.2 ? a : v < 0.4 ? b : v < 0.6 ? c : v < 0.8 ? d : e;
}

// Liegt der Bildpunkt mit Brettkoordinaten p auf dem Schiff?
bool on_ship(vec2 p) {
	if (p.y >= hull.z) {
		return p.x >= hull.x && p.x <= hull.y;
	}
	if (p.y <= hull.w) {
		return false;
	}
	float along = (p.y - hull.w) / (hull.z - hull.w);
	return abs(p.x - (hull.x + hull.y) / 2.0) <= (hull.y - hull.x) / 2.0 * pow(sin(along * 1.5707963), 0.8);
}

vec2 board_of(vec2 px) {
	vec2 d = px - ORIGIN;
	return vec2(d.x / 10.0 + d.y / 5.0, d.x / 10.0 - d.y / 5.0) / 2.0;
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 px = floor(place) + 0.5;
	vec2 d = px - ORIGIN;
	vec2 p = vec2(d.x / 10.0 + d.y / 5.0, d.x / 10.0 - d.y / 5.0) / 2.0;   // Brettkoordinaten, Feldmitte = ganze Zahl
	ivec2 here = ivec2(floor(p + 0.5));
	ivec2 own = field(here);
	vec4 color = vec4(0.0);
	if (own.y == 1) {
		vec2 f = p + 0.5 - floor(p + 0.5);
		vec3 wx = vec3(0.5 * (1.0 - f.x) * (1.0 - f.x), 0.75 - (f.x - 0.5) * (f.x - 0.5), 0.5 * f.x * f.x);
		vec3 wy = vec3(0.5 * (1.0 - f.y) * (1.0 - f.y), 0.75 - (f.y - 0.5) * (f.y - 0.5), 0.5 * f.y * f.y);
		float wet = 0.0;
		float ford = 0.0;
		float marsh = 0.0;
		float way = 0.0;
		float hole = 0.0;
		float paved = 0.0;
		for (int x = 0; x < 3; x++) {
			for (int y = 0; y < 3; y++) {
				int k = field(here + ivec2(x - 1, y - 1)).x;
				float w = wx[x] * wy[y];
				wet += ((k >= 1 && k <= 3) || k == 6) ? w : 0.0;
				hole += k == 6 ? w : 0.0;
				ford += k == 2 ? w : 0.0;
				marsh += k == 3 ? w : 0.0;
				way += (k == 4 || k == 5 || k == 2) ? w : 0.0;
				paved += k == 5 ? w : 0.0;
			}
		}
		float n = noise(p * 2.3) * 0.6 + noise(p * 6.1 + 40.0) * 0.4;
		float grain = hash(px);
		if (snow > 0.5) {
			float s = noise(p * 0.42 + 5.0) * 0.6 + noise(p * 1.3 + 9.0) * 0.3 + grain * 0.10;
			if (s > 0.44) {
				color = vec4(step5((s - 0.44) * 3.2 + grain * 0.15, vec3(0.50, 0.50, 0.58), vec3(0.62, 0.62, 0.72), vec3(0.74, 0.74, 0.83),
						vec3(0.85, 0.85, 0.92), vec3(0.95, 0.95, 0.99)), 1.0);
			}
		}
		float edge = way + (n - 0.5) * 0.30;
		if (way > 0.02 && edge > 0.42 && (edge > 0.5 || grain > 0.45)) {
			if (paved > 0.2) {
				vec2 s = stones(p * 2.7, 0.55);
				float v = s.x < 0.13 ? 0.05 : 0.30 + s.y * 0.45 + min(s.x, 0.4) * 0.5;
				color = vec4(step5(v + (grain - 0.5) * 0.12, vec3(0.13, 0.11, 0.10), vec3(0.28, 0.27, 0.27), vec3(0.40, 0.39, 0.38),
						vec3(0.51, 0.50, 0.47), vec3(0.62, 0.60, 0.56)), 1.0);
			} else {
				vec2 s = stones(p * 3.6 + 7.0, 1.0);
				float v = 0.45 + (n - 0.5) * 0.9 + (grain - 0.5) * 0.3 + smoothstep(0.42, 0.75, edge) * 0.12;
				v = s.y > 0.93 && s.x > 0.25 ? 0.95 : v;
				color = vec4(step5(v, vec3(0.30, 0.19, 0.08), vec3(0.42, 0.28, 0.13), vec3(0.54, 0.38, 0.20), vec3(0.66, 0.50, 0.29),
						vec3(0.78, 0.63, 0.41)), 1.0);
			}
		}
		float level = wet + (n - 0.5) * 0.16;
		if (at_sea) {
			vec2 raised = board_of(px + vec2(0.0, upper.y));
			bool ship = on_ship(p) || upper.y > 0.0 && raised.y >= upper.x - 0.5 && on_ship(raised);
			wet = ship ? 0.0 : 1.0;
			level = wet;
		}
		if (wet > 0.02 && level > 0.27) {
			float t = floor(TIME * 5.0) / 5.0;
			bool bog = marsh > ford && marsh > wet * 0.5;
			if (level < 0.50) {   // Ufer
				float v = (0.50 - level) * 4.6 + (grain - 0.5) * 0.35;
				if (level > 0.33 || grain > 0.5) {
					color = vec4(bog ? step5(v, vec3(0.10, 0.09, 0.03), vec3(0.16, 0.15, 0.05), vec3(0.22, 0.24, 0.07), vec3(0.22, 0.32, 0.06), vec3(0.28, 0.40, 0.08))
							: step5(v, vec3(0.25, 0.18, 0.09), vec3(0.55, 0.45, 0.27), vec3(0.72, 0.62, 0.40), vec3(0.60, 0.52, 0.28), vec3(0.24, 0.40, 0.08)), 1.0);
				}
			} else if (frozen > 0.5 && hole + (n - 0.5) * 0.25 < 0.42) {   // Eis: helle Fläche, Risse, angewehter Schnee
				vec2 crack = stones(p * 0.62 + (n - 0.5) * 0.25, 1.0);
				vec2 fine = stones(p * 1.7 + 11.0, 1.0);
				float gloss = noise(vec2(px.x * 0.05 + px.y * 0.16, px.y * 0.05 - px.x * 0.02));
				float v = 0.42 + (gloss - 0.5) * 0.9 + (grain - 0.5) * 0.12;
				v = fine.x < 0.035 && fine.y > 0.45 ? v + 0.22 : v;
				v = crack.x < 0.03 ? 0.95 : crack.x < 0.065 ? v - 0.2 : v;
				color = vec4(bog ? step5(v, vec3(0.24, 0.31, 0.28), vec3(0.33, 0.41, 0.37), vec3(0.43, 0.52, 0.47), vec3(0.56, 0.64, 0.59), vec3(0.76, 0.82, 0.78))
						: step5(v, vec3(0.30, 0.44, 0.60), vec3(0.41, 0.56, 0.71), vec3(0.53, 0.68, 0.81), vec3(0.67, 0.80, 0.90), vec3(0.86, 0.93, 0.98)), 1.0);
				if (noise(p * 1.1 + 21.0) + grain * 0.12 > 0.74) {
					color.rgb = grain > 0.5 ? vec3(0.95, 0.95, 0.99) : vec3(0.85, 0.85, 0.92);
				}
				if (hole > 0.02 && hole + (n - 0.5) * 0.25 > 0.32) {   // Bruchkante
					color.rgb = grain > 0.3 ? vec3(0.95, 0.97, 1.0) : vec3(0.67, 0.80, 0.90);
				}
			} else {
				float wave = noise(vec2(px.x * 0.14 + t * 0.9, px.y * 0.42 - t * 0.35)) * 0.6 + noise(vec2(px.x * 0.31 - t * 0.7, px.y * 0.8 + t * 0.5)) * 0.4;
				float v = 0.78 - smoothstep(0.5, 0.95, level) * 0.55 + (wave - 0.5) * 0.75;
				if (level < 0.545 && wave > 0.38) {
					v = 0.95;   // Schaum am Rand
				}
				if (bog) {
					vec2 s = stones(p * 1.9 + 3.0, 1.0);
					color = vec4(step5(v - 0.12, vec3(0.05, 0.08, 0.03), vec3(0.09, 0.14, 0.05), vec3(0.14, 0.20, 0.07), vec3(0.21, 0.28, 0.10),
							vec3(0.34, 0.40, 0.18)), 1.0);
					if (s.y > 0.62 && s.x > 0.30 && level > 0.6) {   // Entengrütze
						color.rgb = grain > 0.4 ? vec3(0.22, 0.46, 0.10) : vec3(0.14, 0.33, 0.06);
					}
				} else {
					color = vec4(step5(v, vec3(0.05, 0.12, 0.25), vec3(0.08, 0.20, 0.38), vec3(0.13, 0.31, 0.53), vec3(0.24, 0.47, 0.69),
							vec3(0.58, 0.78, 0.90)), 1.0);
					float shallow = ford / max(wet, 0.01);
					if (shallow > 0.45) {   // Furt: Kiesgrund und Trittsteine
						vec2 s = stones(p * 1.7 + 1.0, 0.7);
						color.rgb = mix(color.rgb, vec3(0.50, 0.50, 0.36), 0.45);
						if (s.x > 0.26 && s.y > 0.25) {
							color.rgb = step5(0.35 + s.x * 0.8 + (grain - 0.5) * 0.25, vec3(0.20), vec3(0.32, 0.32, 0.31), vec3(0.45, 0.44, 0.42),
									vec3(0.58, 0.57, 0.53), vec3(0.72, 0.71, 0.66));
						}
					}
				}
			}
		}
		if (clouds > 0.0) {   // Wolkenschatten, in zwei Stufen, ziehen langsam nach links unten
			vec2 drift = vec2(TIME * 0.16, TIME * -0.05);
			float c = noise(p * 0.21 + drift) * 0.65 + noise(p * 0.5 + drift * 1.4 + 30.0) * 0.35;
			float shade = c > 0.56 ? 0.34 : c > 0.49 ? 0.19 : 0.0;
			shade *= clouds;
			if (color.a > 0.0) {
				color.rgb *= 1.0 - shade;
			} else {
				color = vec4(0.0, 0.0, 0.04, shade);
			}
		}
		color.rgb *= mix(0.62, 1.0, smoothstep(0.0, 95.0, px.y));   // hinten dunkler wie der Boden des Originals
		if (texelFetch(fields, here - corner, 0).b > 0.5) {
			color.rgb *= outer_dim * mix(0.45, 1.0, smoothstep(-130.0, 0.0, px.y));
		}
	}
	COLOR = color;
}
