shader_type sky;
// Klassischer Himmel (G3.5b, docs/regeln/HIMMEL_UND_LICHT.md 2): BLUESKY als flaches Bild hinter der
// Szene (in Bildschirmpixeln, nicht auf eine Kugel gelegt), waagerecht nach Blickwinkel verschoben und endlos gekachelt, senkrecht gespiegelt wiederholt.
// In der Dämmerung abgedunkelt (auf der letzten Stufe jedes zweite Pixel schwarz), Sterne kommen additiv
// dazu. Gerechnet wird in Pixeln des Originals (3D-Fenster 134 Zeilen hoch), `LocationSky` setzt die
// Werte.

uniform sampler2D day_sky : source_color, filter_nearest, repeat_enable;
uniform sampler2D night_sky : source_color, filter_nearest, repeat_enable;
// Blickwinkel der Kamera (Radiant) und Seitenverhältnis des Fensters
uniform float yaw = 0.0;
uniform float aspect = 1.78;
// Versatz in Spalten des Originals je Radiant Blickwinkel (eine volle Drehung = ganze Zahl von Bildbreiten)
uniform float columns_per_radian = 70.0;
// Zeilen des Originals über die Höhe des Fensters
uniform float rows = 134.0;
// Langsames Weiterwandern in Spalten
uniform float drift = 0.0;
// Helligkeit des Tageshimmels: 1 = voll, 0 = aus (Nacht)
uniform float day_amount = 1.0;
// Letzte Dämmerungsstufe: Schachbrett aus Himmel und Schwarz
uniform bool dither = false;
// Sterne: 0 = keine, 1 = voll. Sie liegen Pixel für Pixel auf den Pixeln des Fensters (gekachelt, nicht
// gestreckt): eigene Dichte in Fensterpixeln je Radiant und Fensterhöhe in Pixeln
uniform float stars_amount = 0.0;
uniform float star_columns_per_radian = 200.0;
uniform float star_rows = 258.0;

// Größe des Fensters in Pixeln und Verschiebung in ganzen Fensterpixeln (Blickwinkel und Wandern): Das Bild rückt
// starr um ganze Pixel. Ein Pixel des Originals ist hier nicht ganzzahlig breit (258 / 134 Zeilen); würde die
// Verschiebung in Bruchteilen gerechnet, wechselte das Muster aus 1 und 2 Pixel breiten Spalten jedes Bild – Schlieren.
uniform vec2 view_size = vec2(460.0, 258.0);
uniform float shift_pixels = 0.0;

void sky() {
	vec2 pixel = floor(SCREEN_UV * view_size);
	float scale = view_size.y / rows;
	float column = floor((pixel.x + shift_pixels) / scale);
	float row = floor(pixel.y / scale);
	vec3 color = vec3(0.0);
	if (day_amount > 0.0) {
		vec2 size = vec2(textureSize(day_sky, 0));
		float mirrored = mod(row, 2.0 * size.y);
		if (mirrored >= size.y) {
			mirrored = 2.0 * size.y - 1.0 - mirrored;
		}
		vec2 uv = (vec2(mod(column, size.x), mirrored) + 0.5) / size;
		color = texture(day_sky, uv).rgb * day_amount;
		if (dither && mod(column + row, 2.0) > 0.5) {
			color = vec3(0.0);
		}
	}
	if (stars_amount > 0.0) {
		vec2 size = vec2(textureSize(night_sky, 0));
		vec2 pixel = floor(vec2(SCREEN_UV.x * star_rows * aspect - yaw * star_columns_per_radian, SCREEN_UV.y * star_rows));
		color += texture(night_sky, (mod(pixel, size) + 0.5) / size).rgb * stars_amount;
	}
	COLOR = color;
}
