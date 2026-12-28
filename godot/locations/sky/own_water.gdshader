// Bewegtes Wasser der eigenen Böden (Häuserschau): zwei Wellenbilder laufen gegeneinander, die Summe wird auf wenige feste Blautöne
// gebracht. Die Zeit läuft in Schritten wie bei animierten Texturen des Originals.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D waves : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float steps_per_second = 8.0;
uniform vec3 deep : source_color = vec3(0.18, 0.28, 0.48);
uniform vec3 middle : source_color = vec3(0.27, 0.39, 0.64);
uniform vec3 crest : source_color = vec3(0.40, 0.53, 0.76);

void fragment() {
	float time = floor(TIME * steps_per_second) / steps_per_second;
	float first = texture(waves, UV + vec2(0.006, 0.004) * time).r;
	float second = texture(waves, UV * vec2(1.0, 1.0) + vec2(0.37, 0.12) - vec2(0.004, 0.007) * time).g;
	float broad = texture(waves, UV + vec2(-0.002, 0.003) * time).b;
	float height = first * second * 1.05 + (broad - 0.5) * 0.6 + 0.20;
	float level = clamp(floor(height * 8.0) / 7.0, 0.0, 1.0);
	ALBEDO = level < 0.5 ? mix(deep, middle, level * 2.0) : mix(middle, crest, level * 2.0 - 1.0);
}
