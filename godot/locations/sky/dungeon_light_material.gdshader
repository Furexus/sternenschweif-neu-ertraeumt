// Material der Original-Modelle im modernen Dungeonlicht (Nutzerwunsch 28.11.2026, `MapLoader.set_modern_materials`):
// wie das Standardmaterial (Textur mit Nearest-Filter, beidseitig, Ausschnitt per Alpha), aber sehr dunkle Texturfarben
// (Fugen, Risse) bekommen kein Licht – sie bleiben dunkel statt im Fackelschein grau zu werden. Zwischen `dark_low` und
// `dark_high` (lineare Helligkeit der Texturfarbe) steigt der Lichtanteil weich von 0 auf 1.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
// Nur die großen Texturen nehmen Mipmaps (`MapLoader.size_material`), die des Originals bleiben immer in voller Schärfe
uniform bool mipmaps = false;
// Ausschnitt (Gitter, Zäune): Pixel mit Alpha unter 0,5 fallen weg
uniform bool scissor = false;
// Vorrücken entlang der Normalen (`MapLoader.BEHIND_WALL`)
uniform float grow = 0.0;
uniform float dark_low = 0.0012;
uniform float dark_high = 0.005;
// Ausgleich zum Standardmaterial (Burley mit Glanz), damit eine Fackel gleich hell wirkt
uniform float light_gain = 2.2;

void vertex() {
	VERTEX += NORMAL * grow;
}

void fragment() {
	vec4 color = (mipmaps ? texture(albedo_texture, UV) : textureLod(albedo_texture, UV, 0.0)) * albedo;
	ALBEDO = color.rgb;
	ALPHA = scissor ? color.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

void light() {
	float brightness = dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722));
	float lit = smoothstep(dark_low, dark_high, brightness);
	DIFFUSE_LIGHT += light_gain * lit * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
