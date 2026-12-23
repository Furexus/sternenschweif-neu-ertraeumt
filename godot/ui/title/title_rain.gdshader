shader_type canvas_item;
// Animierter Regen über dem Hintergrund des Hauptmenüs (Nutzerwunsch 19.12.2026): dünne, schräg fallende Striche wie
// im gemalten Regen, in drei Tiefen (fern: kurz, langsam, blass; nah: lang, schnell, kräftiger). Gerechnet im Raster
// des Spielbilds (640 × 360), damit die Striche pixelscharf bleiben.

// Neigung gegen die Senkrechte in Grad; positiv = von rechts oben nach links unten
uniform float angle_deg = 30.0;
// Größe des Rasters in Pixeln (Spielbild)
uniform vec2 pixel_size = vec2(640.0, 360.0);
uniform vec4 rain_color : source_color = vec4(0.80, 0.84, 0.88, 1.0);
// Gesamtdeckkraft
uniform float intensity : hint_range(0.0, 1.0) = 0.42;
// Fallgeschwindigkeit der nahen Tiefe in Pixeln je Sekunde
uniform float speed = 520.0;

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

// Eine Tiefe: Spalten im Abstand `spacing`, je Spalte Striche der Länge `len`, `density` = Anteil belegter Plätze
float rain_layer(vec2 q, float t, float spacing, float len, float spd, float density, float seed) {
	float col = floor(q.x / spacing);
	float h = hash(col + seed);
	// Strich 1 Pixel breit, zufällig in der Spalte versetzt
	float x_in = q.x - col * spacing - floor(h * (spacing - 1.0));
	if (x_in < 0.0 || x_in >= 1.0) {
		return 0.0;
	}
	float period = len / density;
	float y = q.y - t * spd * (0.85 + 0.3 * h) + h * 997.0;
	float cell = floor(y / period);
	if (hash(cell * 7.31 + col * 3.17 + seed) > 0.75) {
		return 0.0;
	}
	float local = y - cell * period;
	if (local > len) {
		return 0.0;
	}
	// Kopf (unten) hell, Schwanz verblasst
	return local / len;
}

void fragment() {
	vec2 p = floor(UV * pixel_size) + 0.5;
	float a = radians(angle_deg);
	vec2 down = vec2(-sin(a), cos(a));
	vec2 across = vec2(down.y, -down.x);
	vec2 q = vec2(dot(p, across), dot(p, down));
	float t = TIME;
	float r = 0.0;
	r = max(r, rain_layer(q, t, 7.0, 7.0, speed * 0.55, 0.22, 11.0) * 0.45);
	r = max(r, rain_layer(q + vec2(3.0, 0.0), t, 11.0, 12.0, speed * 0.8, 0.25, 23.0) * 0.7);
	r = max(r, rain_layer(q + vec2(5.0, 0.0), t, 17.0, 20.0, speed, 0.28, 37.0));
	COLOR = vec4(rain_color.rgb, rain_color.a * r * intensity);
}
