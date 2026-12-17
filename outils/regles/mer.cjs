'use strict';
// Références de la mer : navires, vents dominants, courants, vitesse des flottes,
// prévision de l'amirauté, vivres et eau au large, tempêtes, convois, course et blocus.
// Voir docs/regles/mer.md.
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

// Tirage imposé : Math.random de l'ancien jeu rend la valeur donnée par le cas.
const T = {r: 0};
const M = Object.create(Math);
M.random = () => T.r;
const ev = monde({MONDE: true, Math: M, S: {day: 0, fleets: [], armies: []}, T,
  onCoast: () => T.cote, log: () => {}, ME: () => 'fra'}, [
  ligne('008b', 'const LAEA='), ligne('008b', '{const r=Math.PI/180;LAEA.sp0'),
  ligne('008b', 'function laeaF(lon,lat)', 3), ligne('008b', 'function laeaI(x,y)', 3),
  ligne('009', 'const prj='), ligne('009', 'const unprj='),
  ligne('016', 'const MONTHS='), ligne('016', 'const AN0='), ligne('016', 'function cal(d)'),
  ligne('019', 'const SHIP=MONDE?{', 8), ligne('019', 'const SHIP_K='), ligne('019', 'const BATCH='),
  ligne('019', 'const shipSum='), ligne('019', 'const shipsN='), ligne('019', 'const heavyN='), ligne('019', 'const fCap='),
  ligne('019', 'function fleetShips(ships)'), corps('019', 'function sink(f,frac,kinds){'),
  ligne('019', 'function fleetUpkeep(side)'),
  ligne('019b', 'const NAVH=', 2), ligne('019b', 'const NAV_TRN='), ligne('019b', 'const navMois='),
  corps('019b', 'function navVentGeo(lo,la,m){'), ligne('019b', 'const navOuragan='),
  corps('019b', 'const NAV_COUR=['), ligne('019b', 'const NAV_POL='), corps('019b', 'function navFacteur('),
  ligne('019b', 'function navRatio(f)'), ligne('019b', 'const navSaisonMul='),
  ligne('065', 'const LGX='),
  // Le vent et le courant au point exact (l'ancien jeu les lisait sur une grille de 96 km) :
  // même calcul que navWG, navCouche et navM, sans la grille.
  `function courant(x,y){let cx=0,cy=0;for(const C of NAV_COUR){const P=C.p.map(([a,b,f])=>{const [x,y]=prj(a,b);return [x,y,f]});
    for(let q=1;q<P.length;q++){const A=P[q-1],B=P[q],L=C.l,vx=B[0]-A[0],vy=B[1]-A[1],l2=vx*vx+vy*vy||1;let t=((x-A[0])*vx+(y-A[1])*vy)/l2;if(t<0||t>1)continue;
      const px=A[0]+vx*t,py=A[1]+vy*t,dd=Math.hypot(x-px,y-py);if(dd>L)continue;const f=(A[2]+(B[2]-A[2])*t)*(1-dd/L),l=Math.sqrt(l2);cx+=vx/l*f;cy+=vy/l*f}}
    return [cx,cy]}`,
  `function ventCarte(x,y,m){const [o,a]=unprj(x,y),e0=prj(o-.25,a),e1=prj(o+.25,a),n0=prj(o,a-.25),n1=prj(o,a+.25);
    let dx=e1[0]-e0[0],dy=e1[1]-e0[1],d=Math.hypot(dx,dy)||1;const ex=dx/d,ey=dy/d;dx=n1[0]-n0[0];dy=n1[1]-n0[1];d=Math.hypot(dx,dy)||1;const nx=dx/d,ny=dy/d;
    const [u,v,s,z]=navVentGeo(o,a,m);return [u*ex+v*nx,u*ey+v*ny,s,z,o,a]}`,
  `function navM(x,y,hx,hy,m){const [wx,wy,s,,o,a]=ventCarte(x,y,m),[cx,cy]=courant(x,y);let f=navFacteur(wx,wy,s,cx,cy,hx,hy);
    if(onCoast(x,y))f=1+(f-1)*.6;if(m<12&&navOuragan(o,a,m))f*=.8;if(m<12&&navTempete(o,a,m))f*=.9;return f}`,
  corps('152', 'function journalRoute(f,legs,depart){'),
]);
const SHIP = ev('SHIP'), NAVIRES = Object.keys(SHIP);
const flotte = (navires, plus = {}) => ({ships: ev(`fleetShips(${JSON.stringify(navires)})`), cargo: [], mode: 'large', ...plus});
const r6 = x => x;

// ---- 0. Types de navires (bloc 019, carte du monde) ----
const types = [{nom: 'les cinq types', entree: {}, attendu: SHIP}];

// ---- 1. Vent dominant : direction (u vers l'est, v vers le nord), force, zone ----
const vents = [];
for (const [lon, lat] of [[-30, 48], [-30, 20], [-30, 5], [-30, 0], [-30, -10], [-30, -30], [-30, -45], [-60, 33], [-70, 64], [-75, 66],
  [-12, 38], [-15, 30], [3, 55], [-4.5, 45.5], [-78, 14], [-40, 30.5], [-36, -9], [-67, -56.5]])
  for (const mois of [0, 3, 6, 9, 12]) {
    const [u, v, force, zone] = ev(`navVentGeo(${lon},${lat},${mois})`);
    vents.push({nom: `${lon}, ${lat}, mois ${mois}`, entree: {lon, lat, mois}, attendu: {u, v, force, zone}});
  }

// ---- 2. Allure d'un voilier carré selon le vent et le courant ----
const allures = [];
for (const [wx, wy, s, cx, cy, hx, hy] of [[1, 0, .8, 0, 0, 1, 0], [1, 0, .8, 0, 0, -1, 0], [1, 0, .8, 0, 0, 0, 1], [1, 0, .8, 0, 0, .7071, .7071],
  [1, 0, .8, 0, 0, -.7071, .7071], [1, 0, .3, 0, 0, 1, 0], [1, 0, .08, 0, 0, -1, 0], [0, 0, 0, 0, 0, 1, 0], [.6, .8, .95, .2, .1, .6, .8],
  [1, 0, .8, -.45, 0, 1, 0], [-.87, -.5, .8, 0, 0, -1, 0], [1, 0, .5, 0, 0, .3, -.954]]) {
  allures.push({nom: `vent ${wx},${wy} force ${s}, cap ${hx},${hy}${cx || cy ? ', courant' : ''}`,
    entree: {vent_x: wx, vent_y: wy, force: s, courant_x: cx, courant_y: cy, cap_x: hx, cap_y: hy},
    attendu: ev(`navFacteur(${wx},${wy},${s},${cx},${cy},${hx},${hy})`)});
}

// ---- 3. Mauvais temps saisonnier : ouragans des Caraïbes, tempêtes d'hiver de l'Atlantique nord ----
const zones = [];
for (const [lon, lat] of [[-75, 20], [-60, 15], [-50, 20], [-30, 50], [-5, 48], [-1, 48], [-70, 45], [-30, 38]])
  for (const mois of [0, 1, 2, 7, 8, 9, 10, 11])
    zones.push({nom: `${lon}, ${lat}, mois ${mois}`, entree: {lon, lat, mois},
      attendu: {ouragan: ev(`navOuragan(${lon},${lat},${mois})`), tempete: ev(`navTempete(${lon},${lat},${mois})`)}});

// ---- 4. Courants (km de carte) ----
// Pas de point posé exactement sur un sommet de courant : t = 0 ou 1 s'y joue au dernier bit.
const pts = [[-80, 27], [-79.6, 28.7], [-69, 38.6], [-48, 42.5], [-16, 50], [-13.6, 31], [-41, 14.2], [-54, 52], [-21, -3.8], [-40, -20], [-30, 40], [5, 45]];
const courants = pts.map(([lon, lat]) => {
  const [x, y] = ev(`prj(${lon},${lat})`), [cx, cy] = ev(`courant(${x},${y})`);
  return {nom: `${lon}, ${lat}`, entree: {x, y}, attendu: {x: cx, y: cy}};
});

// ---- 5. Multiplicateur de vitesse au point (vent, courant, côte, mauvais temps) ----
const mult = [];
for (const [lon, lat] of [[-30, 48], [-40, 20], [-75, 20], [-80, 27], [-10, 47], [-60, 40]])
  for (const [hx, hy] of [[1, 0], [-1, 0], [0, -1], [.6, .8]])
    for (const [mois, cote] of [[0, false], [8, false], [4, true]]) {
      const [x, y] = ev(`prj(${lon},${lat})`); T.cote = cote;
      mult.push({nom: `${lon}, ${lat}, cap ${hx},${hy}, mois ${mois}${cote ? ', côte' : ''}`,
        entree: {x, y, cap_x: hx, cap_y: hy, mois, cote}, attendu: ev(`navM(${x},${y},${hx},${hy},${mois})`)});
    }

// ---- 6. Allure de la flotte : navire le plus lent, saison ----
const ratios = [{}, {flute: 4}, {sloop: 3}, {fregate: 2, sloop: 5}, {vaisseau: 2, fregate: 4}, {galion: 6, flute: 10}, {vaisseau: 1, sloop: 1, flute: 1}]
  .map(n => ({nom: Object.keys(n).join(', ') || 'aucun navire', entree: {navires: n}, attendu: ev(`navRatio(${JSON.stringify(flotte(n))})`)}));
const saisons = [0, 29, 30, 89, 90, 180, 269, 270, 330, 359.5].map(jour => ({nom: `jour ${jour}`, entree: {jour},
  attendu: {mois: ev(`navMois(${jour})`), multiplicateur: ev(`navSaisonMul(${jour})`)}}));

// ---- 7. Prévision de l'amirauté (bloc 152) sur un tracé donné ----
const routes = [];
const P = (lon, lat) => ev(`prj(${lon},${lat})`);
for (const [nom, trace] of [['Brest → Antilles', [[-4.5, 48.4], [-15, 40], [-25, 25], [-45, 18], [-61, 15]]],
  ['Antilles → Brest', [[-61, 15], [-75, 25], [-70, 37], [-45, 44], [-20, 47], [-4.5, 48.4]]],
  ['Honfleur → Québec', [[0.2, 49.5], [-10, 49], [-30, 48], [-50, 47], [-60, 48.5], [-71.2, 46.8]]],
  ['Cadix → Carthagène des Indes', [[-6.3, 36.5], [-15.5, 28.3], [-40, 16], [-63, 13], [-75.5, 10.4]]],
  ['La Rochelle → Bordeaux', [[-1.2, 46.15], [-1.6, 45.6], [-1.1, 45.0], [-0.6, 44.85]]]])
  for (const [navires, mode, cote, jour] of [[{flute: 6, fregate: 2}, 'large', false, 0], [{galion: 4}, 'large', false, 150],
    [{sloop: 3}, 'cote', true, 270], [{vaisseau: 2, flute: 6}, 'large', true, 200]]) {
    const pts = trace.map(([a, b]) => P(a, b)), f = flotte(navires, {mode, x: pts[0][0], y: pts[0][1]});
    T.cote = cote;
    const j = ev(`journalRoute(${JSON.stringify(f)},${JSON.stringify(pts.slice(1).map(([x, y]) => ({x, y})))},${jour})`);
    routes.push({nom: `${nom}, ${Object.keys(navires).join(' et ')}, ${mode}${cote ? ', côte' : ''}, jour ${jour}`,
      entree: {navires, mode, cote, depart: jour, points: pts}, attendu: j});
  }

// ---- 8. Capacité, entretien, embarquement ----
const capacites = [{flute: 1}, {flute: 7}, {galion: 3}, {galion: 5, flute: 2}, {vaisseau: 10}, {}]
  .map(n => ({nom: Object.keys(n).join(', ') || 'aucun', entree: {navires: n}, attendu: ev(`fCap(${JSON.stringify(flotte(n))})`)}));
const entretiens = [];
for (const [n, abri] of [[{vaisseau: 3, flute: 4}, false], [{vaisseau: 3, flute: 4}, true], [{galion: 7, sloop: 2, fregate: 1}, false]]) {
  ev(`S.fleets=[${JSON.stringify({...flotte(n), side: 'fra', inG: abri})}]`);
  entretiens.push({nom: `${Object.keys(n).join(', ')}${abri ? ', à l\'abri' : ''}`, entree: {navires: n, abri}, attendu: ev(`fleetUpkeep('fra')`)});
}
const LGX = ev('LGX');
const chaloupes = [1, 4, 12].map(regiments => ({nom: `${regiments} régiments`, entree: {regiments},
  attendu: {embarquement: LGX.emb + regiments * LGX.per, debarquement: LGX.deb + regiments * LGX.per}}));

// ---- 9. Pertes d'un coup de mer (sink) : tirage imposé ----
const pertes = [];
for (const [n, frac, r] of [[{flute: 10}, .25, .9], [{flute: 10}, .25, .1], [{vaisseau: 1}, .04, .03], [{vaisseau: 1}, .04, .5],
  [{galion: 7, sloop: 3}, .1, .2], [{galion: 7, sloop: 3}, .1, .8], [{fregate: 20}, .015, .2], [{flute: 4}, 1, .5]]) {
  T.r = r; const f = flotte(n), perdus = ev(`sink(${JSON.stringify(f)},${frac})`);
  const g = flotte(n); ev(`(function(){const f=${JSON.stringify(g)};sink(f,${frac});T.reste=f.ships})()`);
  const reste = {}; for (const k in ev('T.reste')) if (ev('T.reste')[k]) reste[k] = ev('T.reste')[k];
  pertes.push({nom: `${JSON.stringify(n)} × ${frac}, tirage ${r}`, entree: {navires: n, fraction: frac, tirage: r},
    attendu: {perdus, reste}});
}

// ---- 10. Une journée en mer : eau, réserve de traversée (cale), vivres (formule de 019, 019b, 066) ----
const MAXW = 8, SOUTE = ev('NAVH.soute'), FOOD = 20;
function journee(e) {
  let {eau, cale, vivres} = e, perte = 0;
  if (e.lieu === 'port ami') return {eau: MAXW, cale: SOUTE, vivres: FOOD, perte};
  // La cale baisse d'abord ; les vivres ne sont remis au plein que s'il en reste (019b, foodDaily).
  if (e.lieu === 'large' && cale > 0) { cale--; eau = MAXW; vivres = cale > 0 ? FOOD : Math.max(0, vivres - 1); }
  else if (e.lieu === 'large') { eau--; if (eau < 0) perte = .04; vivres = Math.max(0, vivres - 1); }
  else {
    eau = e.cote_hostile ? Math.max(0, eau - 1) : MAXW;
    vivres = e.cote_amie ? Math.min(FOOD, vivres + 2) : Math.max(0, vivres - 1);
  }
  if (vivres <= 0 && e.jour % 2 === 0) perte += .015;
  return {eau, cale, vivres, perte};
}
const journees = [
  ['au port', {lieu: 'port ami', eau: 2, cale: 10, vivres: 3, jour: 4}],
  ['au large, cale pleine', {lieu: 'large', eau: 8, cale: 100, vivres: 20, jour: 1}],
  ['au large, dernier jour de cale', {lieu: 'large', eau: 8, cale: 1, vivres: 20, jour: 1}],
  ['au large, cale vide', {lieu: 'large', eau: 8, cale: 0, vivres: 20, jour: 1}],
  ['au large, plus d\'eau', {lieu: 'large', eau: 0, cale: 0, vivres: 12, jour: 3}],
  ['au large, ni eau ni vivres, jour pair', {lieu: 'large', eau: 0, cale: 0, vivres: 1, jour: 6}],
  ['le long d\'une côte neutre', {lieu: 'côte', eau: 3, cale: 0, vivres: 10, jour: 1}],
  ['le long d\'une côte amie', {lieu: 'côte', cote_amie: true, eau: 3, cale: 0, vivres: 19, jour: 1}],
  ['côte tenue par l\'ennemi', {lieu: 'côte', cote_hostile: true, eau: 3, cale: 0, vivres: 5, jour: 1}],
  ['côte sans vivres, jour pair', {lieu: 'côte', eau: 8, cale: 0, vivres: 0, jour: 2}],
  ['côte sans vivres, jour impair', {lieu: 'côte', eau: 8, cale: 0, vivres: 0, jour: 3}],
].map(([nom, entree]) => ({nom, entree, attendu: journee(entree)}));

// ---- 11. Tempêtes visibles (bloc 064, qui éteint les tirages du bloc 019), zones d'ouragan (019b), convois ----
const tempetes = [];
for (const saison of ['Printemps', 'Été', 'Automne', 'Hiver']) for (const cote of [true, false]) for (const zone of ['', 'ouragan', 'tempête']) {
  const tirage = .5, z = zone === 'ouragan' ? {p: .035, min: .08, ampl: .2} : zone === 'tempête' ? {p: .02, min: .05, ampl: .12} : null;
  tempetes.push({nom: `${saison}${cote ? ', côte' : ', large'}${zone ? ', zone ' + zone : ''}`, entree: {saison, cote, zone, tirage},
    attendu: {naissance: {Hiver: .16, Automne: .08, Printemps: .04, 'Été': .015}[saison], frappe: cote ? .25 : .45,
      fraction: .06 + tirage * .16, zone_probabilite: z ? z.p : 0, zone_fraction: z ? z.min + tirage * z.ampl : 0}});
}
const naissances = [[0, 0, 0, 0, 0], [.5, .5, .5, .5, .5], [.99, .2, .7, .1, .9]].map(([a, b, c, d, e]) => ({
  nom: `tirages ${a}, ${b}, ${c}, ${d}, ${e}`, entree: {tirages: [a, b, c, d, e]},
  attendu: {rayon: 35 + a * 45, vx: 15 + b * 40, vy: (c - .5) * 30, jours: 3 + Math.floor(d * 5), angle: e * 6}}));
const convois = [];
for (const [guerre, charge, patrouille, tirage] of [[0, 6, true, .5], [1, 6, false, .5], [2, 6, true, .5], [0, 0, true, .5], [3, 10, false, 0]]) {
  const expose = charge > 0 && guerre * 4 < charge;
  convois.push({nom: `${guerre} de guerre, ${charge} de charge${patrouille ? ', patrouille ennemie' : ''}`,
    entree: {guerre, charge, patrouille, tirage},
    attendu: {expose, probabilite: expose ? (guerre ? .12 : .3) * (patrouille ? 1 : .6) : 0, fraction: .25 + tirage * .35}});
}

// ---- 12. Course et blocus (formule de 019 et 066) ----
const courses = [5, 9, 15, 25, 40].map(guerre => ({nom: `${guerre} navires de guerre`, entree: {guerre},
  attendu: {or_par_jour: 2 + Math.round(guerre / 10)}}));
const revenus = [];
for (const [revenu, blocus, course] of [[10, true, false], [3, true, false], [1, true, false], [10, false, true], [7, false, true], [10, false, false], [10, true, true], [17, true, true]]) {
  let v = revenu; if (blocus) v = Math.round((v - 2) * .5); if (course) v = Math.round(v * .6);
  revenus.push({nom: `revenu ${revenu}${blocus ? ', blocus' : ''}${course ? ', course' : ''}`, entree: {revenu, blocus, course}, attendu: Math.max(0, v)});
}
const forceurs = [];
for (const [bloqueurs, siege, tempete] of [[5, false, false], [12, false, false], [12, true, false], [30, false, true], [40, true, false]])
  forceurs.push({nom: `${bloqueurs} bloqueurs${siege ? ', siège' : ''}${tempete ? ', tempête' : ''}`, entree: {bloqueurs, siege, tempete},
    attendu: {tentative: siege ? .3 : .15, prise: Math.min(.92, (.35 + bloqueurs / 40) * (tempete ? .6 : 1))}});

publier('mer', {
  types: regle(['019-flottes : SHIP (carte du monde)'], 'code', 'cost en or par navire, d jours de chantier, up entretien par jour, sp ancienne vitesse, cap places, war navire de guerre, role.', types),
  vent: regle(['019b-navigation-hauturiere : navVentGeo'], 'code', 'lon, lat en degrés ; mois 0 = janvier … 11, 12 = moyenne de l\'année. u vers l\'est, v vers le nord, vecteur unitaire (0,0 dans les calmes), force 0 à 1.', vents),
  allure: regle(['019b-navigation-hauturiere : navFacteur, NAV_POL'], 'code', 'Vecteurs dans le repère de la carte (km). Facteur de vitesse, au moins 0,25.', allures),
  mauvais_temps: regle(['019b-navigation-hauturiere : navOuragan, navTempete'], 'code', 'Zones et mois des ouragans et des tempêtes d\'hiver.', zones),
  courant: regle(['019b-navigation-hauturiere : NAV_COUR, navWG'], 'formule', 'Courant au point exact, en km de carte (projection laeaF du bloc 008b). La boucle de navWG est recopiée sans la grille de 96 km.', courants),
  multiplicateur: regle(['019b-navigation-hauturiere : navM, navCouche, navWG'], 'formule', 'Vent et courant au point exact (pas de grille), amortis de 40 % sur la côte, × 0,8 en zone d\'ouragan, × 0,9 en zone de tempête d\'hiver.', mult),
  ratio: regle(['019b-navigation-hauturiere : navRatio'], 'code', 'Le navire le plus lent fixe l\'allure : racine de sa vitesse sur la moyenne des cinq types, entre 0,85 et 1,15.', ratios),
  saison: regle(['019b-navigation-hauturiere : navMois, navSaisonMul'], 'code', 'Jour 0 = 1er mars 1607, mois de 30 jours. Hiver × 0,85, automne × 0,93.', saisons),
  traversee: regle(['152-amiraute : journalRoute'], 'code', 'Code d\'origine, avec navM au point exact. Points en km de carte, le premier est le départ. cote : tout le tracé longe la côte ou non. Allure de base 135 km/j.', routes),
  capacite: regle(['019-flottes : fCap'], 'code', 'Places de la flotte. Un régiment d\'infanterie prend 1 place, de cavalerie 2, d\'artillerie 3 (PLACE, blocs 019 et 092).', capacites),
  entretien: regle(['019-flottes : fleetUpkeep'], 'code', 'Or par jour ; moitié prix à l\'abri du port.', entretiens),
  chaloupes: regle(['065-naval-logistique : LGX, board, unload'], 'code', 'Durées en jours ; la flotte et l\'armée ne bougent pas pendant ce temps.', chaloupes),
  pertes: regle(['019-flottes : sink'], 'code', 'Ancienne règle, tirage imposé. Elle arrondit puis ajoute un navire au tirage : biais d\'un demi-navire. Godot suit pertes_corrigees.', pertes),
  journee: regle(['019-flottes : fleetsDaily', '019b-navigation-hauturiere : fleetsDaily, foodDaily', '066-naval-flotte : foodDaily'], 'formule', 'Eau 8 jours, cale 100 jours, vivres 20 jours. perte = fraction de navires perdus ce jour. Une seule règle pour l\'IA et le joueur.', journees),
  tempetes: regle(['064-naval-vivant : stormsDaily', '019b-navigation-hauturiere : fleetsDaily'], 'formule', 'Tempête visible : chance de naissance par jour, chance de frapper une flotte prise dedans (côte ou large), fraction perdue pour le tirage. La zone d\'ouragan ou de tempête d\'hiver ajoute un second tirage au large.', tempetes),
  naissance_tempete: regle(['064-naval-vivant : stormsDaily'], 'formule', 'Rayon (km), vitesse vers l\'est et le sud (km/j), durée (jours) d\'une tempête qui naît, pour cinq tirages.', naissances),
  convois: regle(['019-flottes : fleetsDaily'], 'formule', 'Règle éteinte dans l\'ancien jeu par le bloc 064 (pirates et escadres en chasse). Reprise en attendant la bataille navale : un convoi est exposé si guerre × 4 < charge ; probabilité par jour quand un chasseur ennemi (8 navires de guerre au moins) est dans la zone.', convois),
  course: regle(['019-flottes : fleetsDaily (raid)'], 'formule', 'Butin par jour d\'une escadre de 5 navires de guerre au moins à moins de 30 km d\'une ville ennemie.', courses),
  revenu_cotier: regle(['019-flottes : townIncome'], 'formule', 'Revenu d\'une ville sous blocus, ou dont les côtes sont pillées (45 jours) ; les deux se cumulent.', revenus),
  forceurs: regle(['066-naval-flotte : blockDaily'], 'formule', 'Probabilités par jour qu\'un navire tente de forcer le blocus, puis qu\'il soit pris (sans traits d\'amiraux).', forceurs),
});
