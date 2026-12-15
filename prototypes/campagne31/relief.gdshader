shader_type canvas_item;
render_mode unshaded;

// Vecteurs en km dans le repère nord du jeu, UV du relief dans la LAEA.
uniform vec2 centre;
uniform float zoom;
uniform vec2 coin;
uniform float finesse;
uniform float politique;
uniform bool courbes = false;
uniform sampler2D globale : filter_linear, repeat_disable;
uniform sampler2D altitude : filter_linear, repeat_disable;
uniform sampler2D masque : filter_linear, repeat_disable;
uniform sampler2D orient : filter_linear, repeat_disable;
uniform sampler2D provinces : filter_nearest, repeat_disable;
uniform sampler2D littoral : filter_linear, repeat_disable;
uniform sampler2D proprietaires : filter_nearest, repeat_disable;
uniform sampler2D exploration : filter_linear, repeat_disable;
uniform sampler2D arbres : filter_linear_mipmap, repeat_disable;
uniform sampler2D couvert : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec2 monde;
varying vec2 plan;
const vec2 taille = vec2(11400.,14700.);
void vertex() {
	plan = centre+VERTEX/zoom;
	float l = radians(42.35+plan.x/90.);
	float b = radians(48.86-plan.y/111.195);
	float sb=sin(b), cb=cos(b), cl=cos(l);
	float s=.342020143, c=.939692621;
	float k=6371.*sqrt(2./(1.+s*sb+c*cb*cl));
	monde=vec2(6700.,6600.)+k*vec2(cb*sin(l),s*cb*cl-c*sb);
}
float hauteur(vec3 couleur) {
	return dot(couleur.rg,vec2(65280.,255.))-11000.;
}
float h(vec2 p,float poids) {
	if (poids<.001) return hauteur(texture(globale,p/taille).rgb);
	// Les tuiles entièrement marines ne portent pas de relief fin. Conserver
	// leur bathymétrie de 6 km, sans inventer de marche de -11 000 m au bord.
	vec4 fin=texture(altitude,(p-coin)/1152.);
	if(fin.a>=.999 && poids>=.999) return hauteur(fin.rgb);
	float bas=hauteur(texture(globale,p/taille).rgb);
	if(fin.a<.999) return bas;
	return mix(bas,hauteur(fin.rgb),poids);
}
float bruit(vec2 p) {
	return texture(grain,p).r-.5;
}
vec3 mer(float prof,float lumiere,float ecume) {
	float plateforme=exp(-max(0.,prof)*.0017);
	vec3 onde=mix(vec3(.085,.224,.314),vec3(.246,.529,.544),plateforme);
	// Hachures de l'estampe. Les isobathes suivent le relief marin global,
	// sans accentuer les pentes où les traits seraient trop serrés.
	float niveau=log2(1.+max(0.,prof)*.017)*1.7;
	float pente=max(.004,fwidth(niveau));
	float ecart=abs(fract(niveau+.5)-.5);
	float trait=(1.-smoothstep(.3,1.2,ecart/pente))*(1.-smoothstep(.18,.46,pente));
	onde+=vec3(.156,.146,.102)*trait*smoothstep(1.,2.,zoom)*smoothstep(.1,.3,niveau);
	// Traits fins de l’estampe marine. Les ondulations sont arrimées au monde.
	float houle=plan.y+bruit(plan*.0024)*8.+bruit(plan*.012)*1.8;
	float stries=smoothstep(.83,.99,sin(houle*1.62+sin(plan.x*.55)*.5));
	float reflet=smoothstep(.05,.33,bruit(plan*vec2(.0018,.009))+.11);
	onde+=stries*reflet*.139*smoothstep(1.,2.6,zoom);
	return onde+vec3(.08,.124,.112)*ecume+lumiere*vec3(.36,.57,.56);
}
vec3 hasard(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yxz+33.33);
	return fract((v.xxy+v.yxx)*v.zyx);
}
// Microrelief du couvert. Deux strates d'arbres aux emplacements immuables,
// indépendantes de la fréquence de rafraîchissement et du zoom.
vec3 lisiere(vec3 sol,vec2 p,float foret,float sud,float id) {
	vec2 rep=p/(.263+id*.017)+id;
	rep+=vec2(bruit(p*.009+id),bruit(p*.0071+.242+id))*.73;
	// Les houppiers élargis débordent de la cellule dans les huit directions.
	vec2 ref=floor(rep)-1.;
	float densite=smoothstep(.085,.95,foret);
	for (int j=0; j<3; j++) {
		for (int i=0; i<3; i++) {
			vec2 cellule=ref+vec2(float(i),float(j));
			vec3 variete=hasard(cellule);
			float part=1.-smoothstep(densite*.73,densite*.73+.068,variete.z);
			vec2 loc=rep-cellule-.5+(variete.xy-.5)*.64;
			vec2 xy=loc*vec2(.60,.54)*(.79+.54*variete.z)+.5;
			if (part>.01 && min(xy.x,xy.y)>.015 && max(xy.x,xy.y)<.985) {
				vec2 choix=vec2(floor(variete.x*4.),step(.57,sud));
				vec4 feuille=textureLod(arbres,(choix+xy)/vec2(4.,2.),max(0.,log2(220./zoom)));
				sol=mix(sol,feuille.rgb*(.68+variete.y*.58)+vec3(.058,.062,.082),feuille.a*part*smoothstep(7.,20.,zoom));
			}
		}
	}
	return sol;
}
vec3 parcelles(vec3 sol, vec2 p, float foret) {
	vec2 lot=mat2(vec2(.894,.447),vec2(-.447,.894))*p;
	lot+=vec2(.17*bruit(p*.004),.28*bruit(p*.003));
	vec2 rang=lot*vec2(.425,1.32);
	vec3 rv=hasard(floor(rang));
	float champs=smoothstep(-.01,.36,bruit(lot*.0019)+.16*rv.z);
	champs*=(1.-smoothstep(.095,.50,foret))*smoothstep(4.,18.,zoom);
	vec2 coin_champ=abs(fract(rang)-.5);
	float bord=smoothstep(.413,.47,max(coin_champ.x,coin_champ.y));
	float raie=sin(91.*lot.y)*.034*smoothstep(22.,54.,zoom);
	vec3 foin=mix(vec3(.423,.552,.316),vec3(.79,.695,.382),rv.y);
	foin=mix(foin,vec3(.56,.389,.257),smoothstep(.76,.88,rv.x));
	foin=mix(foin+raie+bruit(p*.17)*.15,sol*.82,bord);
	return mix(sol,foin,champs*.50);
}
// Grandes pièces de cultures et petits bois gravés pour la carte régionale.
// Une maille représente un massif à cette échelle. À l'approche, il cède
// progressivement la place aux fermes et aux arbres du plan détaillé.
vec3 terroir(vec3 sol,vec2 p,float foret,float roche,float humidite) {
	vec2 base=p+vec2(bruit(p*.00073),bruit(p*.00136+.74))*9.;
	vec2 rep=mat2(vec2(.906,.423),vec2(-.423,.906))*base;
	vec2 v=rep*vec2(.143,.279);
	v.x+=floor(v.y)*.417+bruit(rep*.002)*.31;
	vec3 parcelle=hasard(floor(v));
	vec2 limite=abs(fract(v)-.5);
	float haie=smoothstep(.401,.5,max(limite.x,limite.y));
	float sillons=sin(rep.y*6.7)*.025*smoothstep(2.4,5.,zoom);
	vec3 champ=mix(vec3(.55,.663,.329),vec3(.88,.727,.394),parcelle.y);
	champ=mix(champ,vec3(.623,.424,.27),smoothstep(.76,.89,parcelle.z));
	champ+=sillons-haie*.11;
	float boisements=smoothstep(.33,.68,foret+.36*bruit(p*.0035));
	float cultive=smoothstep(-.15,.18,bruit(p*.001)+.19*parcelle.x);
	sol=mix(sol,champ,.45*cultive*(1.-boisements)*(1.-roche)*(1.-humidite));
	// Couronnes, éclaircie du côté du jour et ombre portée sur le sol.
	vec2 bois=mat2(vec2(.866,.5),vec2(-.5,.866))*p*vec2(.53,.49);
	bois+=vec2(bruit(p*.0023),bruit(p*.0027+.37))*.85;
	bois.x+=floor(bois.y)*.477;
	vec3 arbre=hasard(floor(bois));
	vec2 d=fract(bois)-.5+(arbre.xy-.5)*.29;
	float l=min(length(d*vec2(1.1,.91)),length(d+vec2(.19,.13)*sign(arbre.xy-.5))+.112);
	float intensite=smoothstep(.14,.58,foret+.21*bruit(p*.0065)+.32*(arbre.z-.4));
	float silhouette=1.-smoothstep(.28,.48,l);
	vec3 feuillage=mix(vec3(.155,.275,.184),vec3(.39,.514,.242),arbre.z);
	feuillage+=vec3(.15,.136,.075)*(1.-smoothstep(.05,.24,length(d+.12)));
	feuillage-=.215*(d.x+d.y)+.09*smoothstep(.22,.36,l);
	sol=mix(sol,sol*.66,(1.-smoothstep(.29,.56,length(d-.13)))*intensite*.89);
	sol=mix(sol,feuillage,.91*silhouette*intensite*(1.-roche));
	return sol;
}
void fragment() {
	vec2 uv=monde/taille;
	vec2 secteur=(monde-coin)/1152.;
	vec2 bord=min(secteur,1.-secteur);
	float detail=finesse*smoothstep(0.,.035,min(bord.x,bord.y));
	vec3 province=texture(provinces,uv).rgb;
	float id=round(province.r*255.)+round(province.g*255.)*256.;
	vec4 drapeau=texture(proprietaires,vec2((id+.5)/512.,.5));
	float terre=texture(littoral,uv).b;
	if(detail>.001) terre=mix(terre,texture(masque,secteur).r,detail);
	if(monde.x>=11300.) terre=texture(orient,vec2((monde.x-11300.)*.01,uv.y)).r;
	float relief=h(monde,detail);
	float pas=mix(4.5,1.35,detail);
	vec2 pente=vec2(h(monde-vec2(pas,0.),detail)-h(monde+vec2(pas,0.),detail),
		h(monde-vec2(0.,pas),detail)-h(monde+vec2(0.,pas),detail))/pas;
	float ombre=clamp(-dot(pente,vec2(.00088,.00122)),-.27,.26);
	float grain_fin=bruit(monde*.37);
	float grain_sol=bruit(monde*.035);
	float macro=bruit(monde*.0033);
	float large=bruit(monde*.0008);
	vec2 foret_uv=(monde-vec2(6600.,0.)+vec2(macro*4.8+grain_sol*1.55,bruit(monde*.004)*4.8+grain_sol*1.8))/vec2(4800.,5184.);
	vec3 terrain=texture(couvert,foret_uv).rgb;
	vec2 marge=vec2(.0012,.0011);
	terrain.r=terrain.r*.54+.115*(texture(couvert,foret_uv+marge).r+texture(couvert,foret_uv-marge).r+
		texture(couvert,foret_uv+vec2(marge.x,-marge.y)).r+texture(couvert,foret_uv+vec2(-marge.x,marge.y)).r);
	float bosquet=terrain.r*.84+.6*grain_sol+.97*macro+.38*large;
	float clairiere=smoothstep(.26,.79,large+macro+grain_sol*.54);
	bosquet*=1.-clairiere*.78;
	float patine=grain_fin*.131+grain_sol*.117+macro*.143+large*.143;
	patine+=bruit(monde*.00021)*.17;
	float sec=max(smoothstep(335.,1540.,plan.y+macro*480.),terrain.b);
	vec3 sol=mix(vec3(.799,.757,.476),vec3(.891,.731,.495),sec);
	sol=mix(sol,vec3(.259,.433,.269),smoothstep(.024,.92,bosquet));
	sol=mix(sol,vec3(.32,.526,.455),terrain.g*.68);
	sol=mix(sol,vec3(.392,.438,.295),smoothstep(320.,1050.,relief+macro*250.));
	sol=mix(sol,vec3(.578,.528,.441),smoothstep(880.,1850.,relief+grain_sol*330.));
	sol=mix(sol,vec3(.905,.889,.822),smoothstep(1690.,2790.,relief+macro*480.+grain_sol*340.));
	float roche=smoothstep(300.,1500.,relief);
	if(zoom>1.1 && zoom<20. && politique<.95 && terre>.01) {
		float influence=smoothstep(1.1,2.65,zoom)*(1.-smoothstep(8.,20.,zoom));
		sol=mix(sol,terroir(sol,plan,bosquet,roche,terrain.g),influence*(1.-politique));
	}
	sol=mix(sol,drapeau.rgb,.055*drapeau.a*clamp(3./zoom,0.,1.));
	vec3 teinte=mix(vec3(.775,.712,.558),drapeau.rgb,drapeau.a);
	sol=mix(sol,teinte*vec3(1.04,1.,.938)+.033,politique*.94);
	sol+=ombre*mix(1.20,.63,politique)+patine*(.78+.57*roche-.47*politique);
	sol+=.04*grain_fin;
	if (zoom>4. && terre>.1 && politique<.8) {
		sol=parcelles(sol,plan,bosquet+.6*roche);
	}
	if (zoom>7. && terre>.1 && politique<.8 && bosquet>.084) {
		sol=lisiere(sol,mat2(vec2(.818,.575),vec2(-.575,.818))*plan,bosquet,sec,4.5);
		sol=lisiere(sol,plan,bosquet,sec,0.);
	}
	// Tailles à l'encre sépia dans les pentes à l'ombre.
	float rayure=sin(dot(plan,vec2(1.83,1.35))+macro*3.);
	sol-=vec3(.122,.107,.091)*smoothstep(.35,.88,rayure)*smoothstep(.014,.19,-ombre)*smoothstep(1.4,2.6,zoom)*(1.-politique);
	// Feuille topographique, courbes de 100 m et maîtresses de 500 m.
	// Masquer les courbes devenues trop proches pour rester lisibles.
	if(courbes){
		float niveau=relief*.01;
		float epaisseur=max(.006,fwidth(niveau));
		float proche=abs(fract(niveau+.5)-.5);
		float maitresse=5.*abs(fract(niveau*.2+.5)-.5);
		float trace=(1.-smoothstep(.25,1.03,proche/epaisseur))*(1.-smoothstep(.16,.45,epaisseur));
		float forte=(1.-smoothstep(.55,1.32,maitresse/epaisseur))*(1.-smoothstep(.85,1.9,epaisseur));
		vec3 papier=mix(vec3(.72,.77,.57),vec3(.86,.75,.48),smoothstep(40.,730.,relief));
		papier=mix(papier,vec3(.65,.4,.26),smoothstep(730.,2100.,relief));
		papier=mix(papier,vec3(.96,.91,.78),smoothstep(2100.,2900.,relief));
		sol=mix(sol,papier+ombre*.85+patine*.35,.83);
		sol=mix(sol,vec3(.25,.16,.09),max(.38*trace,.64*forte)*smoothstep(.7,1.8,zoom)*smoothstep(8.,40.,relief));
	}
	// L'océan est un seul champ continu, y compris près des raccords.
	float fond_marin=hauteur(texture(globale,uv).rgb);
	vec3 ocean=mer(-fond_marin,patine*.65,terre*2.);
	float flou=clamp(1./(zoom*mix(3.,.5,detail)),.047,.47);
	// Deux filets côtiers, encre marine puis liseré de sable.
	float cote=smoothstep(.5-flou,.5+flou,terre);
	vec3 couleur=mix(ocean,sol,cote);
	couleur=mix(couleur,vec3(.092,.223,.23),.58*(1.-smoothstep(.02,.22,abs(terre-.38))));
	couleur=mix(couleur,vec3(.994,.895,.607),.65*(1.-smoothstep(.01,.23,abs(terre-.61))));
	couleur+=.042*bruit(plan*.122);
	float connu=texture(exploration,uv).a*step(0.,min(uv.x,uv.y))*step(max(uv.x,uv.y),1.);
	COLOR=vec4(mix(vec3(.123,.20,.235)+large*.036,couleur,connu),1.);
}
