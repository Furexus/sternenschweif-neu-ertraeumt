shader_type canvas_item;
// Dekoration rings um das Kampffeld (`FightSurroundings`): Die Kachelfarbe ist keine Farbe, sondern die Fußzeile für
// `DecorFade`; hier zählt nur das Bild, bei Bedarf abgedunkelt.

uniform float dim = 1.0;

void fragment() {
	COLOR = texture(TEXTURE, UV);
	COLOR.rgb *= dim;
}
