// Encre de l'Atlas (écran ecrans/atlas.gd), reprise de l'ancien atlas.gdshader.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D globale : filter_linear, repeat_disable;
uniform sampler2D provinces : filter_nearest, repeat_disable;
uniform sampler2D proprietaires : filter_nearest, repeat_disable;
uniform sampler2D exploration : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec2 debut;
uniform vec2 etendue;
uniform float unite;
const vec2 monde=vec2(11400.,14700.);
float h(vec2 uv){
	return dot(texture(globale,uv).rg,vec2(65280.,255.))-11000.;
}
vec4 teinte(vec2 code){
	float i=round(255.*code.r)+256.*round(255.*code.g);
	return texture(proprietaires,vec2((i+.5)/512.,.5));
}
void fragment(){
	vec2 pos=debut+UV*etendue;
	vec2 uv=pos/monde;
	vec2 d=vec2(unite)/monde;
	float alt=h(uv);
	float patine=.082*(texture(grain,pos/1340.).r-.5)+.08*(texture(grain,pos/220.).r-.5);
	float pente=clamp((h(uv-d)-h(uv+d))/(unite*480.),-.17,.19);
	vec3 data=texture(provinces,uv).rgb;
	vec4 pays=teinte(data.rg);
	vec3 terre=mix(vec3(.77,.68,.49),pays.rgb,pays.a*.84);
	terre=mix(terre,vec3(.91,.86,.70),.54*smoothstep(900.,3200.,alt));
	terre+=patine+pente;
	vec3 eau=mix(vec3(.075,.204,.254),vec3(.176,.388,.418),exp(min(alt,0.)*.00086))+patine*.76;
	float bord=abs(data.b-texture(provinces,uv+d).b);
	vec3 fond=mix(eau,terre,data.b);
	fond+=vec3(.28,.241,.154)*bord;
	vec2 crois=abs(fract(pos/1000.)-.5);
	vec2 grille=smoothstep(vec2(.5-unite*.99/1000.),vec2(.5),crois);
	fond+=max(grille.x,grille.y)*vec3(.083,.093,.069);
	float strie=sin((pos.x+pos.y)*.56/unite)*.009;
	vec3 inconnu=vec3(.058,.119,.149)+strie+patine*.35;
	COLOR=vec4(mix(inconnu,fond,texture(exploration,uv).a),1.);
}
