shader_type canvas_item;
// Objekte und Dekoration werden um verdeckte Figuren herum durchsichtig (`DecorFade`), mit weichem Rand. Je Kachel steckt
// die Zeile ihres Fußpunkts im Atlas in COLOR.r (1/1024) und COLOR.g (volle 1024, Achtel): Nur was vor der Figur steht, weicht zurück.

const int MOST = 24;
uniform int count = 0;
// Mitte der Figur (x, y), ihr Fußpunkt (z), Stärke (w); alles im Koordinatensystem der Leinwand
uniform vec4 spots[MOST];
uniform vec2 radii[MOST];
// Was von der Dekoration vor der Figur noch zu sehen bleibt
uniform float rest : hint_range(0.0, 1.0) = 0.22;
// Rand des Kampfbilds (links, oben, rechts, unten; Leinwand): Was darüber hinausragt, ist unsichtbar
uniform vec4 view = vec4(-100000.0, -100000.0, 100000.0, 100000.0);

varying flat float foot_row;
varying flat float unit;
varying vec2 world;

void vertex() {
	foot_row = COLOR.r * 1024.0 + round(COLOR.g * 8.0) * 1024.0;
	unit = length(MODEL_MATRIX[1].xy);
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = texture(TEXTURE, UV);
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	// Mitte des Bildpunkts, damit die Kante im Pixelraster bleibt
	vec2 at = world + (floor(pixel) + 0.5 - pixel) * unit;
	float foot = world.y + (foot_row - pixel.y) * unit;
	float seen = 1.0;
	for (int i = 0; i < count; i++) {
		if (foot > spots[i].z + 0.5 * unit) {
			float d = length((at - spots[i].xy) / radii[i]);
			seen = min(seen, mix(1.0, rest, spots[i].w * (1.0 - smoothstep(0.72, 1.3, d))));
		}
	}
	if (at.x < view.x || at.y < view.y || at.x > view.z || at.y > view.w) {
		seen = 0.0;
	}
	COLOR.a *= seen;
}
