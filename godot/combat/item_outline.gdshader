shader_type canvas_item;
// Form der Textur in einer Farbe (Farbe des Zeichenbefehls), siehe item_outline.gd

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, tint.a * step(0.5, texture(TEXTURE, UV).a));
}
