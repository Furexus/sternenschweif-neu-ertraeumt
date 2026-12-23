shader_type sky;
// Moderner Himmel (G3.5d): Farbverlauf nach Sonnenstand (Tag, Dämmerung mit Orange und Rot zur Sonne
// hin, Nacht), Sonne und Mond als Scheiben, Sterne wie im klassischen Himmel (flach, 1:1 auf den
// Fensterpixeln), Wolken als Rauschen auf einer Ebene über der Szene, Bedeckung und Dunkelheit nach
// Wetterstufe, Blitze hellen alles auf. `LocationSky` setzt die Werte.
// Der Verlauf hängt an der Bildschirmzeile: Mit Palettenbegrenzer werden die Stufen waagerechte Streifen statt Bögen
// um die Blickrichtung. Zusatzfarben und Dithering macht der Begrenzer (`palette_limit_3d.gdshader`, `SkySteps`).

uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
// 0 = Nacht, 1 = Tag; Dämmerung 0–1 (am stärksten, wenn die Sonne den Horizont kreuzt)
uniform float day = 1.0;
uniform float dusk = 0.0;

uniform vec3 day_zenith : source_color = vec3(0.16, 0.32, 0.72);
uniform vec3 day_horizon : source_color = vec3(0.62, 0.74, 0.9);
uniform vec3 night_zenith : source_color = vec3(0.01, 0.015, 0.05);
uniform vec3 night_horizon : source_color = vec3(0.04, 0.06, 0.14);
uniform vec3 dusk_horizon : source_color = vec3(0.98, 0.5, 0.18);
uniform vec3 dusk_glow : source_color = vec3(0.85, 0.2, 0.12);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.75);
uniform vec3 moon_color : source_color = vec3(0.85, 0.88, 0.95);
uniform float sun_size = 0.025;
uniform float moon_size = 0.02;

// Wolken: Bedeckung 0–1, Dunkelheit 0–1 (Gewitter), Maßstab und Wind
uniform float cloud_coverage = 0.3;
uniform float cloud_darkness = 0.0;
uniform float cloud_scale = 1.2;
uniform vec2 wind = vec2(0.012, 0.004);
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shadow : source_color = vec3(0.45, 0.48, 0.55);

// Sterne wie classic_sky.gdshader
uniform sampler2D night_sky : source_color, filter_nearest, repeat_enable;
uniform float yaw = 0.0;
uniform float aspect = 1.78;
uniform float star_columns_per_radian = 200.0;
uniform float star_rows = 258.0;

// Blitz: 0 = keiner, 1 = voll
uniform float flash = 0.0;

// Gerader Verlauf: Bildschirmzeile des Horizonts (0–1 von oben) und Höhe (sin) am oberen Bildrand
uniform float horizon_v = 0.5;
uniform float top_height = 0.57;
// Rauschen mit Periode NOISE_PERIOD: Die Gitterpunkte bleiben klein (mod), der Hash kommt ohne sin aus
// (Dave Hoskins, „Hash without Sine“). Der übliche sin-Hash verliert bei großen Koordinaten (zum Horizont
// hin, Wind über lange Zeit) auf der Grafikkarte Genauigkeit und zeichnet Wolken mit eckigen Kanten.
const float NOISE_PERIOD = 256.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	p = mod(p, NOISE_PERIOD);
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 j = mod(i + 1.0, NOISE_PERIOD);
	return mix(mix(hash(i), hash(vec2(j.x, i.y)), u.x), mix(hash(vec2(i.x, j.y)), hash(j), u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amplitude *= 0.5;
	}
	return value;
}

vec3 view_color(vec3 eyedir, vec2 screen_uv, float time) {
	vec3 dir = normalize(eyedir);
	// Höhe über dem Horizont nach der Bildschirmzeile (gerade Stufen), am oberen Rand `top_height`
	float height = clamp((horizon_v - screen_uv.y) / max(horizon_v, 0.001), 0.0, 1.0) * top_height;
	// Verlauf Horizont -> Zenit, Tag und Nacht gemischt
	vec3 day_color = mix(day_horizon, day_zenith, pow(height, 0.6));
	vec3 night_color = mix(night_horizon, night_zenith, pow(height, 0.5));
	vec3 color = mix(night_color, day_color, day);
	// Dämmerung: Orange am Horizont, zur Sonne hin rot glühend
	float toward_sun = max(dot(dir, normalize(vec3(sun_direction.x, 0.0, sun_direction.z))), 0.0);
	float low = 1.0 - smoothstep(0.0, 0.45, height);
	color = mix(color, dusk_horizon, dusk * low * (0.35 + 0.65 * toward_sun));
	color = mix(color, dusk_glow, dusk * low * pow(toward_sun, 6.0) * 0.7);
	// Sterne nachts
	float star_amount = (1.0 - day) * (1.0 - cloud_coverage);
	if (star_amount > 0.0) {
		vec2 size = vec2(textureSize(night_sky, 0));
		vec2 pixel = floor(vec2(screen_uv.x * star_rows * aspect - yaw * star_columns_per_radian, screen_uv.y * star_rows));
		color += texture(night_sky, (mod(pixel, size) + 0.5) / size).rgb * star_amount;
	}
	// Sonne und Mond
	float sun = smoothstep(cos(sun_size), cos(sun_size * 0.8), dot(dir, sun_direction));
	float sun_halo = pow(max(dot(dir, sun_direction), 0.0), 64.0) * 0.35;
	vec3 sun_tint = mix(sun_color, dusk_horizon, dusk);
	float moon = smoothstep(cos(moon_size), cos(moon_size * 0.8), dot(dir, moon_direction)) * (1.0 - day);
	vec3 bodies = sun_tint * (sun + sun_halo) * step(-0.02, sun_direction.y) + moon_color * moon;
	// Wolken auf einer Ebene über der Szene
	float density = 0.0;
	vec3 cloud_color = vec3(0.0);
	if (cloud_coverage > 0.0 && dir.y > 0.0) {
		vec2 uv = dir.xz / (dir.y + 0.15) * cloud_scale + mod(wind * time, NOISE_PERIOD);
		float n = fbm(uv);
		float threshold = 1.0 - cloud_coverage;
		density = smoothstep(threshold - 0.05, threshold + 0.3, n) * smoothstep(0.0, 0.12, dir.y);
		density = max(density, cloud_coverage > 0.8 ? (cloud_coverage - 0.8) * 5.0 * smoothstep(0.0, 0.1, dir.y) : 0.0);
		float lit = clamp(n * 1.6 - 0.3, 0.0, 1.0);
		vec3 light = mix(night_horizon * 2.0, mix(cloud_light, dusk_horizon, dusk * 0.8), day);
		vec3 shadow = mix(night_zenith, cloud_shadow * mix(vec3(1.0), dusk_glow * 1.4, dusk * 0.5), day);
		cloud_color = mix(shadow, light, lit) * (1.0 - cloud_darkness * 0.8);
	}
	color = mix(color + bodies, cloud_color, clamp(density, 0.0, 1.0));
	// Bedeckter Himmel: grauer und dunkler, auch zwischen den Wolken
	color = mix(color, color * (1.0 - cloud_darkness) * vec3(0.8, 0.82, 0.86), cloud_coverage * 0.5);
	color += vec3(0.75, 0.8, 1.0) * flash;
	return color;
}

void sky() {
	// Nur für Spiegelungen (abgeschaltet): einfache Farbe statt Wolken in jedem Bild
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(night_horizon, day_horizon, day);
	} else {
		COLOR = view_color(EYEDIR, SCREEN_UV, TIME);
	}
}
