shader_type canvas_item;

// Figurine teinte à la tenue d'un régiment (atelier, outils/atelier/planches.cjs) :
// la planche porte le dessin avec les étoffes en noir, le masque la part de chaque
// étoffe dans chaque pixel (rouge : veste ou habit, vert : chausses, bleu : galon ou écharpe).
uniform sampler2D masque : filter_linear_mipmap;
uniform vec3 veste = vec3(0.19, 0.33, 0.51);
uniform vec3 bas = vec3(0.41, 0.27, 0.18);
uniform vec3 galon = vec3(0.93, 0.82, 0.54);
varying vec4 teinte;

void vertex() {
	teinte = COLOR;
}

void fragment() {
	vec4 a = texture(TEXTURE, UV);
	vec3 m = texture(masque, UV).rgb;
	COLOR = vec4(clamp(a.rgb + m.r * veste + m.g * bas + m.b * galon, 0.0, 1.0), a.a) * teinte;
}
