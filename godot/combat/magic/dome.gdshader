shader_type canvas_item;
// Schutzkuppel (Gardianum, A2): eine durchsichtige, bläuliche Halbkugel über dem Kampfbrett. Der Ursprung liegt am Fuß
// des Zaubernden; oben begrenzt sie der Kreis mit `radius`, unten die flache Ellipse der Grundfläche (Brett 2:1).
// Der Rand leuchtet, über die Fläche ziehen Schleier und Längen-/Breitenlinien, einzelne Punkte funkeln.

uniform float radius = 85.0;
uniform vec4 color : source_color = vec4(0.3, 0.58, 1.0, 1.0);
uniform vec4 spark_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
// Grunddeckung der Fläche
uniform float body : hint_range(0.0, 1.0) = 0.1;
// Aufbau vom Boden zur Spitze (0 … 1)
uniform float rise : hint_range(0.0, 1.0) = 1.0;
// Aufleuchten beim Abfangen eines Zaubers (1 = voll)
uniform float flare : hint_range(0.0, 1.0) = 0.0;
// Restliche Schildstärke: eine schwache Kuppel ist blasser
uniform float power : hint_range(0.0, 1.0) = 1.0;

varying vec2 board;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	board = VERTEX;
}

void fragment() {
	// ganze Pixel des Bretts, damit die Kuppel zur Pixelgrafik passt
	vec2 p = (floor(board) + 0.5) / radius;
	vec2 flat_p = vec2(p.x, p.y > 0.0 ? p.y * 2.0 : p.y);
	float dist = length(flat_p);
	float inside = step(dist, 1.0) * step(-p.y, rise * 1.02);

	// Rand der Kugel und Ring am Boden
	float rim = pow(clamp(dist, 0.0, 1.0), 7.0);
	float ground = abs(length(vec2(p.x, p.y * 2.0)) - 0.97);
	float ring = (1.0 - smoothstep(0.0, 0.05, ground)) * (p.y > 0.0 ? 1.0 : 0.35);

	// Schleier: zwei gegenläufige Wellen auf der gewölbten Fläche
	float bulge = sqrt(max(0.0, 1.0 - dot(p, p)));
	vec2 dome = p / (0.45 + bulge);
	float veil = sin(dome.x * 7.0 + TIME * 0.9 + sin(dome.y * 5.0 - TIME * 0.7) * 1.6)
			* sin(dome.y * 8.0 - TIME * 1.1 + sin(dome.x * 4.0 + TIME * 0.5) * 1.4);
	veil = smoothstep(0.35, 1.0, veil);

	// Funkeln: je Zelle von 5 px zeitweise ein Punkt (hell mit schwachem Kreuz)
	vec2 pixel = floor(board);
	vec2 cell = floor(pixel / 5.0);
	float beat = TIME * (0.5 + hash(cell + 3.0) * 0.8) + hash(cell) * 40.0;
	float shows = step(0.93, hash(cell + floor(beat) * 17.0));
	vec2 local = abs(pixel - cell * 5.0 - 2.0);
	float glow = sin(fract(beat) * PI);
	float spark = shows * glow * (local.x + local.y < 0.5 ? 1.0 : (min(local.x, local.y) < 0.5 && local.x + local.y < 1.5 ? 0.45 : 0.0));

	// Oberkante beim Aufbau
	float edge = (1.0 - smoothstep(0.0, 0.06, abs(-p.y - rise))) * step(rise, 0.99);

	float strength = 0.55 + 0.45 * power;
	float alpha = (body + rim * 0.38 + ring * 0.4 + veil * 0.14) * strength + edge * 0.5 + flare * (0.18 + rim * 0.5);
	vec3 tint = mix(color.rgb, spark_color.rgb, clamp(rim * 0.25 + veil * 0.2 + flare * 0.45 + edge * 0.5, 0.0, 1.0));
	COLOR = vec4(mix(tint, spark_color.rgb, spark), max(clamp(alpha, 0.0, 0.85), spark * 0.95) * inside);
}
