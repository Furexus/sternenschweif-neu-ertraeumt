// Glut (`TextureAnimation`, Feuer „Modern“): die roten Stellen der Originaltextur glühen und pulsieren unregelmäßig,
// Steine und Ränder bleiben, wie sie sind.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform float glow = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 color = texture(albedo_texture, UV).rgb;
	float hot = smoothstep(0.02, 0.3, color.r - max(color.g, color.b) * 1.4);
	// in Texturpixeln rechnen, damit die Glut nicht feiner ist als das Bild
	vec2 p = floor(UV * vec2(textureSize(albedo_texture, 0)));
	float beat = noise(p * 0.09 + vec2(TIME * 0.5, -TIME * 0.35)) * 0.65 + noise(p * 0.3 + vec2(-TIME * 1.3, TIME * 0.9)) * 0.35;
	beat = smoothstep(0.25, 0.8, beat);
	ALBEDO = color * (1.0 - hot * 0.5);
	EMISSION = hot * mix(color * vec3(0.7, 0.4, 0.4), color * vec3(1.6, 1.0, 0.8) + vec3(0.35, 0.13, 0.01), beat) * glow;
}
