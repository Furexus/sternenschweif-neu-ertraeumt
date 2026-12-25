shader_type canvas_item;
// Form der Textur in einer Farbe (Farbe des Zeichenbefehls), siehe item_outline.gd

// Kampffigur im Wasser: Umriss nur darüber (`FightWaterline`)
uniform float waterline = 1000.0;

varying vec4 tint;
varying float row;

void vertex() {
	tint = COLOR;
	row = VERTEX.y;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * step(0.5, texture(TEXTURE, UV).a) * step(floor(row), waterline - 0.5));
}
