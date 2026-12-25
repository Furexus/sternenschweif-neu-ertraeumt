shader_type canvas_item;
// Hülle der modernen Zauberdarstellung auf der Kampffigur selbst (`FigureHull`): Umriss, Färbung, Durchsichtigkeit,
// Schuppen und Flammen für Dauerzustände (`StatusVisuals`); Aufleuchten, Versteinern, Auflösen, Aufsteigen und
// Abtasten für den Augenblick des Zaubers (`SpellVisuals`). Die Animation der Figur bleibt, wie sie ist.

group_uniforms state;
uniform vec4 rim_color : source_color = vec4(0.0);
uniform float rim_pulse = 0.0;
uniform vec4 tint : source_color = vec4(0.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float scales : hint_range(0.0, 1.0) = 0.0;
uniform float flames : hint_range(0.0, 1.0) = 0.0;
// Geist (Nachtalp): halb durchsichtig, wabernd, nach unten ausfransend
uniform float ghost : hint_range(0.0, 1.0) = 0.0;
// Im Wasser (`FightWaterline`): Was tiefer liegt als diese Zeile, ist nicht zu sehen
uniform float waterline = 1000.0;
group_uniforms moment;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// Höhe in Pixeln über dem Fuß: bis hier Stein, bis hier sichtbar, hier der Abtaststrahl (−1 = aus)
uniform float stone = -1.0;
uniform float reveal = 1000.0;
uniform float scan = -1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec2 local;
varying vec4 vertex_color;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	local = VERTEX;
	vertex_color = COLOR;
}

float solid(sampler2D tex, vec2 uv) {
	return uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 ? 0.0 : step(0.5, textureLod(tex, uv, 0.0).a);
}

void fragment() {
	vec4 base = COLOR;
	vec2 p = floor(local);
	float height = -p.y;
	float veil = 1.0;
	if (ghost > 0.0) {
		// ganze Zeilen schwanken gegeneinander, unten stärker; der Pixel-Look bleibt
		float sway = sin(p.y * 0.23 + TIME * 2.6) * 1.6 + sin(p.y * 0.61 - TIME * 4.1) * 0.8;
		vec2 moved = UV + vec2(floor(sway * (1.4 - clamp(height / 45.0, 0.0, 1.0)) + 0.5) * TEXTURE_PIXEL_SIZE.x, 0.0) * ghost;
		base = moved.x < 0.0 || moved.x > 1.0 ? vec4(0.0) : textureLod(TEXTURE, moved, 0.0) * vertex_color;
		float breath = 0.8 + 0.13 * sin(TIME * 1.7) + 0.05 * sin(TIME * 7.3);
		float mist = 0.88 + 0.12 * sin(p.x * 0.31 + p.y * 0.17 - TIME * 3.0);
		float hem = mix(0.45, 1.0, smoothstep(0.0, 12.0, height));
		// was leuchtet (Augen, Lichtfäden), bleibt deutlich
		float glow = smoothstep(0.45, 0.8, max(base.r, base.b) - base.g * 0.35);
		veil = mix(1.0, max(breath * mist * hem, glow * 0.95), ghost);
		base.rgb = mix(base.rgb, base.rgb * 1.25 + vec3(0.04, 0.07, 0.14), ghost);
	}
	vec3 color = base.rgb;
	float grey = dot(color, vec3(0.3, 0.59, 0.11));

	color = mix(color, tint.rgb * (0.35 + grey * 1.3), tint.a);

	// Schuppen: versetzte Reihen, über die ein Glanz wandert
	float row = floor(p.y / 4.0);
	float bow = abs(mod(p.x + mod(row, 2.0) * 3.0, 6.0) - 2.5);
	float scale_edge = step(abs(mod(p.y, 4.0) - 3.0 + floor(bow)), 0.5);
	float gleam = smoothstep(0.75, 1.0, sin((p.x + p.y) * 0.12 - TIME * 2.2));
	color = mix(color, vec3(0.75, 0.85, 1.0), scales * (scale_edge * 0.35 + gleam * 0.45));

	// Umriss: Randpixel der Figur
	vec2 px = TEXTURE_PIXEL_SIZE;
	float around = solid(TEXTURE, UV + vec2(px.x, 0.0)) * solid(TEXTURE, UV - vec2(px.x, 0.0))
			* solid(TEXTURE, UV + vec2(0.0, px.y)) * solid(TEXTURE, UV - vec2(0.0, px.y));
	float rim = 1.0 - around;
	float beat = rim_pulse > 0.0 ? 0.55 + 0.45 * sin(TIME * rim_pulse) : 1.0;
	color = mix(color, rim_color.rgb, rim * rim_color.a * beat);

	// Flammenmantel: züngelnde kühle Pixel am Rand und darunter
	float lick = hash(vec2(p.x, floor(p.y * 0.5 + TIME * 14.0)));
	color = mix(color, mix(vec3(0.35, 0.65, 1.0), vec3(0.95, 1.0, 1.0), lick), flames * step(0.45, lick) * (0.12 + rim * 0.75));

	// Versteinern von den Füßen nach oben, mit heller Kante
	float is_stone = step(height, stone) * step(0.0, stone);
	color = mix(color, vec3(0.62, 0.62, 0.6) * (0.35 + grey * 1.1), is_stone);
	color = mix(color, vec3(0.95), step(0.0, stone) * step(abs(height - stone), 1.0) * 0.8);

	// Abtaststrahl
	float scan_on = step(0.0, scan);
	color = mix(color, vec3(0.55, 0.85, 1.0), scan_on * (1.0 - smoothstep(0.0, 4.0, abs(height - scan))) * 0.85);

	color = mix(color, flash_color.rgb, flash * flash_color.a);

	float seen = step(height, reveal) * step(dissolve, hash(vec2(floor(p.x / 2.0), p.y)) * 0.98 + 0.01);
	COLOR = vec4(color, base.a * opacity * seen * veil * step(p.y, waterline - 0.5));
}
