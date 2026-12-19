shader_type canvas_item;

// Figurines des régiments de l'atelier sur la carte (calques/40_armees.gd) : planche
// empilée (dessin en haut, masque en bas, Tenues.empilee) ; la couleur de la figurine
// (modulate) porte en rouge le rang de la tenue dans la palette (3 texels par tenue :
// veste, chausses, galon), en alpha le fondu du calque. Vert à 1 : figurine ordinaire,
// rendue telle quelle (toutes les figurines passent ici, pour garder leur ordre).
uniform sampler2D palette : filter_nearest;
uniform float tenues = 1.0;
varying vec4 teinte;

void vertex() {
	teinte = COLOR;
}

void fragment() {
	vec2 uv = UV;
	vec4 a = texture(TEXTURE, uv);
	if (teinte.g > 0.5) {
		COLOR = a * teinte;
	} else {
		vec3 m = texture(TEXTURE, uv + vec2(0.0, 0.5)).rgb;
		float ligne = (floor(teinte.r * 255.0 + 0.5) + 0.5) / tenues;
		vec3 veste = texture(palette, vec2(0.5 / 3.0, ligne)).rgb;
		vec3 bas = texture(palette, vec2(1.5 / 3.0, ligne)).rgb;
		vec3 galon = texture(palette, vec2(2.5 / 3.0, ligne)).rgb;
		COLOR = vec4(clamp(a.rgb + m.r * veste + m.g * bas + m.b * galon, 0.0, 1.0), a.a * teinte.a);
	}
}
