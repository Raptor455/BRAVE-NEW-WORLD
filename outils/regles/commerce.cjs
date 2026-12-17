'use strict';
// Références du commerce : aptitude et production des lieux d'Amérique, prix et
// ventes en Europe, marché, ateliers d'Europe, traite des comptoirs, convois
// (vitesse, arrivée, péage, tempête), flotte de l'argent. Voir docs/regles/commerce.md.
const {ligne, corps, monde, publier, regle, copie} = require('./ancien.cjs');

const E = {hasard: 0.5, clim: {kg: 14, bi: 5}, climats: {}, lat: 40, saison: 'Printemps', mois: 2, bon: 1, ateliers: 1};
const N = [], NI = {};
const ev = monde({
  MONDE: true, E, N, NI,
  Math: Object.assign(Object.create(Math), {random: () => (E.tirages && E.tirages.length ? E.tirages.shift() : E.hasard)}),
  S: {day: 0, gold: {}, fac: {}, block: {}, fleets: [], armies: [], nav: {bands: [], storms: []}},
  FAC: {fra: {n: 'France', a: true}, esp: {n: 'Espagne', a: true}, ang: {n: 'Angleterre', a: true}, hur: {n: 'Wendats', a: true}, mic: {n: "Mi'kmaq", a: true}},
  sidesList: () => ['fra', 'esp', 'ang'], ME: () => 'fra', aiSides: () => [], ownerN: i => N[i] && N[i].o,
  sideName: s => s, deN: s => 'de ' + s, log: () => {}, visAt: () => 0, hostileSides: () => false,
  prj: (lon, lat) => [lon * 100, lat * 100], latOf: () => E.lat, seasonAt: () => E.saison, season: () => E.saison,
  cal: () => ({mo: E.mois}), routePts: () => null, nearestWater: () => null, seaCell: () => -1,
  marches22: {ateliers: () => E.ateliers, debarquer: () => ''},
  comBonus: () => E.bon, coFortCtl: () => E.fort,
}, [
  corps('130', 'const MCH={'), ligne('130', 'const MCK='), ligne('130', 'const AMER_LON='), ligne('130', 'const comAmer='),
  ligne('130', 'const MCH_MINES=', 2), corps('130', 'function comClim(x,y){'), corps('130', 'function comApt(g,n,C){'),
  ligne('130', 'const COM_SZ='), ligne('130', 'const COM_MUL='),
  ligne('131', 'const COM_EURO='), ligne('131', 'const COM_SPD='), ligne('131', 'const COM_CPT=80,COM_R=320;'),
  corps('131', 'function comInit(){'), ligne('131', 'const comV='), ligne('131', 'const comSt='), ligne('131', 'const comAdd='),
  ligne('131', 'const comPow='), ligne('131', 'const comNatSet='), ligne('131', 'const comNatRel='),
  corps('131', 'function comPrice(g,q){'), corps('131', 'function comJ(t,mine){'), corps('131', 'function comCredit(side,g,v){'),
  corps('131', 'function comSell(side,g,q){'), ligne('131', 'const comVal='), ligne('131', 'const comNode='),
  corps('131', 'function comProd(n){'), ligne('131', 'const COM_PC='), ligne('131', 'const comProdC='),
  corps('131', 'function comNeighbours(n,side){'), corps('131', 'function comHome(side,from){'),
  corps('131', 'function comAnch(n){'), corps('131', 'function comPath(A,B,sea){'), corps('131', 'function comLen(P){'),
  corps('131', 'function comMk(side,k,A,B,cargo,o,trajet){'), corps('131', 'function comPos(c){'), corps('131', 'function comSpd(c){'),
  corps('131', 'function comTrade(){'), ligne('131', 'const comCargoTxt='), corps('131', 'function comArrive(c){'),
  ligne('131', 'const comDrop='), ligne('131', 'const comEsc='), ligne('131', 'const comWar='),
  corps('131', 'function comSea(c){'), corps('131', 'function comLand(c){'),
  ligne('131', 'const comFlotaP='), ligne('131', 'const FL_HAV='), ligne('131', 'const comFlotaSide='), corps('131', 'function comFlota(){'),
  // Lignes de comMonthly, isolées dans une fonction chacune.
  'function marcheMois(C){' + ligne('131', '  for(const g of MCK){C.G[g]=Math.round') + '}',
  'function ateliersMois(C,SL){' + ligne('131', '  for(const s of SL){const E=C.eu[s]=C.eu[s]||{manuf:0};') + '}',
  'function besoinMois(C,n,st){' + ligne('131', '    const need=Math.round(.3*(n.size+1)*10)/10;').replace(/\}$/, '') + '}',
]);
const S = ev('S');
const r1 = x => Math.round(x * 1e9) / 1e9; // seulement pour les entrées, jamais pour les résultats
const neuf = () => { S.com = null; S.day = 0; S.gold = {fra: 500, esp: 500, ang: 500}; S.fac = {}; S.block = {}; S.fleets = []; S.armies = [];
  S.nav = {bands: [], storms: []}; N.length = 0; for (const k in NI) delete NI[k]; E.fort = null; ev('COM_PC.clear(); comInit()'); return S.com; };
function lieu(o) { const n = {i: N.length, id: o.id || 'l' + N.length, n: o.n || 'Lieu ' + N.length, x: 0, y: 0, lon: -70, lat: 40, size: 1, port: false, o: 'fra', ...o};
  N.push(n); NI[n.id] = n.i; return n; }
const MCK = ['four', 'sucre', 'tabac', 'argent', 'morue', 'bois'];

// ---- 1. Aptitude d'un lieu à produire ----
const aptitude = [];
const KG = [1, 2, 3, 8, 11, 14, 15, 16, 17, 22, 26, 28, 29, 30];
for (const g of ['four', 'tabac', 'sucre']) for (const kg of KG) for (const lat of [15, 30, 38, 50]) {
  if (g !== 'tabac' && lat === 30 && kg > 3 && kg !== 14) continue;
  E.c = {kg, bi: 5}; E.n = {lat, port: false, x: 0, y: 0};
  aptitude.push({nom: `${g}, Köppen ${kg}, latitude ${lat}`, entree: {g, kg, bi: 5, lat, port: false}, attendu: ev('comApt(E.g=' + JSON.stringify(g) + ',E.n,E.c)')});
}
for (const [lat, port, kg] of [[50, true, 26], [42, true, 14], [41, true, 25], [39, true, 25], [38, true, 3], [37, true, 25], [50, false, 26]]) {
  E.c = {kg, bi: 5}; E.n = {lat, port, x: 0, y: 0};
  aptitude.push({nom: `morue, latitude ${lat}${port ? ', port' : ''}, Köppen ${kg}`, entree: {g: 'morue', kg, bi: 5, lat, port}, attendu: ev('comApt("morue",E.n,E.c)')});
}
for (let bi = 0; bi <= 15; bi++) {
  E.c = {kg: 14, bi}; E.n = {lat: 30, port: false, x: 0, y: 0};
  aptitude.push({nom: `bois, biome ${bi}`, entree: {g: 'bois', kg: 14, bi, lat: 30, port: false}, attendu: ev('comApt("bois",E.n,E.c)')});
}
for (const km of [0, 50, 159.9, 160, 300]) {
  const p = ev('prj(-65.75,-19.59)'); E.c = {kg: 14, bi: 5}; E.n = {lat: -19.59, port: false, x: p[0] + km, y: p[1]};
  aptitude.push({nom: `argent, à ${km} km d'une mine`, entree: {g: 'argent', kg: 14, bi: 5, lat: -19.59, port: false, km_mine: km}, attendu: ev('comApt("argent",E.n,E.c)')});
}

// ---- 2. Production mensuelle d'un lieu d'Amérique ----
const production = [];
ev('var comClim0=comClim; comClim=function(){return E.clim}');
for (const [taille, kg, bi, lat, port, km] of [[0, 26, 5, 47, true, 999], [1, 26, 5, 47, true, 999], [2, 26, 5, 47, true, 999], [3, 26, 5, 47, true, 999],
  [1, 14, 4, 37, false, 999], [2, 2, 1, 18, true, 999], [2, 2, 1, 25, true, 999], [1, 29, 6, 55, true, 999], [2, 14, 5, -19.59, false, 40],
  [3, 14, 5, -19.59, false, 0], [1, 8, 3, 30, false, 999], [0, 30, 15, 70, false, 999], [2, 11, 2, 33, true, 999]]) {
  neuf(); E.clim = {kg, bi}; const p = ev('prj(-65.75,-19.59)');
  const n = lieu({size: taille, lat, port, x: km < 999 ? p[0] + km : 0, y: km < 999 ? p[1] : 0});
  production.push({nom: `taille ${taille}, Köppen ${kg}, biome ${bi}, latitude ${lat}${port ? ', port' : ''}${km < 999 ? ', mine à ' + km + ' km' : ''}`,
    entree: {taille, kg, bi, lat, port, km_mine: km}, attendu: copie(ev('comProd(N[0])'))});
  void n;
}
ev('comClim=comClim0'); // remet la règle d'origine

// ---- 3. Climat sans données : d'après la latitude ----
const climat = [];
for (const lat of [0, 14.9, 15, 22.9, 23, 31.9, 37.9, 38, 44.9, 45, 54.9, 55, 61.9, 62, 75, -30]) {
  E.lat = lat; climat.push({nom: `latitude ${lat}`, entree: {lat}, attendu: copie(ev('comClim(0,0)'))});
}

// ---- 4. Prix en Europe ----
const prix = [];
for (const g of [...MCK, 'manuf']) for (const [inonde, humeur, q] of [[0, 1, 0], [140, 1, 0], [0, 1.2, 100], [300, 0.8, 50]]) {
  const C = neuf(); C.G[g] = inonde; C.dr[g] = humeur;
  prix.push({nom: `${g}, marché inondé ${inonde}, humeur ${humeur}, lot ${q}`, entree: {g, inonde, humeur, lot: q}, attendu: ev(`comPrice(${JSON.stringify(g)},${q})`)});
}

// ---- 5. Vente d'un lot en Europe ----
const vente = [];
for (const [g, q, inonde, humeur] of [['four', 40, 0, 1], ['four', 400, 100, 1.1], ['sucre', 0.33, 0, 1], ['argent', 260, 50, 0.9], ['bois', 12.5, 0, 1], ['tabac', 0, 0, 1], ['morue', 100, 320, 1.2]]) {
  const C = neuf(); C.G[g] = inonde; C.dr[g] = humeur; S.gold.fra = 10;
  const recu = ev(`comSell("fra",${JSON.stringify(g)},${q})`);
  vente.push({nom: `${q} ${g}, inondé ${inonde}, humeur ${humeur}`, entree: {g, q, inonde, humeur},
    attendu: {recu, inonde: C.G[g], tresor: S.gold.fra, recettes: C.rev.fra ? C.rev.fra[g] || 0 : 0}});
}

// ---- 6. Marché d'Europe, chaque mois ----
const marche = [];
for (const [inonde, humeur, tirages] of [[0, 1, [0.5]], [100, 1, [0]], [100, 1, [0.999]], [333, 1.19, [0.99]], [7, 0.81, [0.01]],
  [50, 1.1, [0.25]], [80, 1, [0, 0.2, 0.4, 0.6, 0.8, 0.999]]]) {
  const C = neuf(); const t = MCK.map((g, k) => tirages[k % tirages.length]); E.tirages = [...t];
  for (const g of MCK) { C.G[g] = inonde; C.dr[g] = humeur; }
  ev('marcheMois(S.com)'); E.tirages = null;
  marche.push({nom: `inondé ${inonde}, humeur ${humeur}, tirages ${tirages.join(' ')}`, entree: {inonde, humeur, tirages: t}, attendu: {inonde: copie(C.G), humeur: copie(C.dr)}});
}
E.hasard = 0.5;

// ---- 7. Ateliers d'Europe ----
const ateliers = [];
for (const [villes, ateliersK, stock] of [[[0, 1, 2, 3], 1, 0], [[3, 3, 2], 1.25, 10.5], [[2], 1, 599], [[], 1, 40], [[1, 1, 1], 0.8, 0.05]]) {
  const C = neuf(); villes.forEach(t => lieu({size: t, lon: 2, lat: 48})); lieu({size: 3, lon: -70, lat: 45}); lieu({size: 3, lon: 2, lat: 48, o: 'esp'});
  E.ateliers = ateliersK; C.eu.fra = {manuf: stock}; ev('ateliersMois(S.com,["fra"])');
  ateliers.push({nom: `villes ${villes.join(',') || 'aucune'}, ateliers ×${ateliersK}, stock ${stock}`, entree: {tailles: villes, ateliers: ateliersK, stock}, attendu: C.eu.fra.manuf});
}
E.ateliers = 1;

// ---- 8. Besoin d'une colonie en produits d'Europe ----
const besoin = [];
for (const [taille, stock] of [[0, 0.3], [0, 0.29], [1, 1], [2, 0.5], [3, 5], [3, 1.2]]) {
  const C = neuf(); const n = lieu({size: taille}); const st = {manuf: stock}; S.day = 33.7;
  ev('besoinMois(S.com,N[0],E.st=' + JSON.stringify(st) + ')');
  besoin.push({nom: `taille ${taille}, stock ${stock}`, entree: {taille, stock}, attendu: {stock: ev('E.st').manuf, fournie: C.sup[n.id] != null}});
}

// ---- 9. Traite d'un comptoir ----
// Un comptoir français à l'origine ; des villages amérindiens le long de l'axe x (km).
// Pour chaque village : taille, km, nation, relation (S.fac), climat. Le comptoir a un stock
// de produits d'Europe et la France un trésor.
const traite = [];
function cTraite(nom, e) {
  const C = neuf(); S.gold.fra = e.tresor; E.bon = e.bon == null ? 1 : e.bon;
  ev('comClim=function(x,y){return E.climats[x]||{kg:26,bi:5}}');
  for (const k of e.comptoirs || [0]) { const [x, a] = Array.isArray(k) ? k : [k, 'fra'];
    const n = lieu({x, size: 1, lat: 46, o: a}); C.cpt[n.id] = {side: a, d: 0}; comSt(n.id).manuf = e.manuf; }
  for (const f of ['hur', 'mic']) S.fac[f] = {fra: 0, ang: 0};
  for (const v of e.villages) {
    lieu({x: v.km, size: v.taille, lat: v.lat || 46, o: v.f || 'hur'});
    E.climats[v.km] = {kg: v.kg || 26, bi: 5};
    S.fac[v.f || 'hur'].fra = v.relation; if (v.guerre) S.fac[v.f || 'hur'].st = 'guerre_fra';
  }
  ev('comTrade()');
  const stocks = Object.keys(C.cpt).map(id => C.st[id] || {});
  traite.push({nom, entree: e, attendu: {stocks: copie(stocks), tresor: r1(S.gold.fra), achats: C.dep.fra || 0, tresor_ang: r1(S.gold.ang),
    relations: {hur: S.fac.hur.fra, mic: S.fac.mic.fra}, relations_ang: {hur: S.fac.hur.ang, mic: S.fac.mic.ang}}});
  E.climats = {};
}
function comSt(id) { return ev(`comSt(${JSON.stringify(id)})`); }
cTraite('un village de taille 1 à 100 km, relation 0, payé en produits', {tresor: 500, manuf: 20, villages: [{taille: 1, km: 100, relation: 0}]});
cTraite('relation +50, village à 10 km', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 10, relation: 50}]});
cTraite('relation +80 : plafond 1,2', {tresor: 500, manuf: 20, villages: [{taille: 3, km: 0, relation: 80}]});
cTraite('relation -50 : aucune traite', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 50, relation: -50}]});
cTraite('nation en guerre', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 50, relation: 40, guerre: true}]});
cTraite('trop loin : 320 km', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 320, relation: 40}]});
cTraite('à 319 km', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 319, relation: 40}]});
cTraite('sans produits : payé en or', {tresor: 500, manuf: 0, villages: [{taille: 2, km: 50, relation: 20}]});
cTraite('sans produits ni or (réserve de 40)', {tresor: 41, manuf: 0, villages: [{taille: 2, km: 50, relation: 20}]});
cTraite('produits insuffisants, complément en or', {tresor: 300, manuf: 1, villages: [{taille: 3, km: 30, relation: 30}]});
cTraite('tabac au sud', {tresor: 500, manuf: 20, villages: [{taille: 2, km: 40, relation: 10, kg: 14, lat: 35}]});
cTraite('tabac et fourrures', {tresor: 500, manuf: 20, villages: [{taille: 1, km: 40, relation: 10, kg: 15, lat: 35}]});
cTraite('deux villages de deux nations', {tresor: 500, manuf: 3, villages: [{taille: 1, km: 60, relation: 10}, {taille: 2, km: 120, relation: -20, f: 'mic'}]});
cTraite('deux comptoirs se partagent un village', {tresor: 500, manuf: 10, comptoirs: [0, 200], villages: [{taille: 2, km: 100, relation: 0}]});
cTraite('un comptoir français et un anglais autour du même village', {tresor: 500, manuf: 2, comptoirs: [[0, 'fra'], [150, 'ang']], villages: [{taille: 2, km: 80, relation: 30}]});
cTraite('traité de commerce ×1,5', {tresor: 500, manuf: 20, bon: 1.5, villages: [{taille: 1, km: 100, relation: 0}]});
cTraite('monopole d\'une autre puissance (×0)', {tresor: 500, manuf: 20, bon: 0, villages: [{taille: 1, km: 100, relation: 0}]});
cTraite('relation au plafond 100', {tresor: 500, manuf: 20, villages: [{taille: 0, km: 100, relation: 99.9}]});
E.bon = 1;

// ---- 10. Relation d'une nation pour la traite ----
const relation = [];
for (const [rel, guerre] of [[-60, false], [-50, false], [0, false], [25, false], [70, false], [90, false], [50, true], [null, false]]) {
  neuf(); S.fac.hur = rel == null ? {} : {fra: rel}; if (guerre) S.fac.hur.st = 'guerre_fra';
  relation.push({nom: `relation ${rel}${guerre ? ', en guerre' : ''}`, entree: {relation: rel == null ? 0 : rel, guerre}, attendu: ev('comNatRel("hur","fra")')});
}

// ---- 11. Vitesse d'un convoi (km par jour) ----
const vitesse = [];
for (const k of ['mer', 'flota', 'canot', 'caravane', 'autre']) for (const [saison, lat] of [['Printemps', 45], ['Hiver', 45], ['Hiver', 35]]) {
  E.saison = saison; E.lat = lat;
  vitesse.push({nom: `${k}, ${saison}, latitude ${lat}`, entree: {genre: k, saison, lat}, attendu: ev(`comSpd({k:${JSON.stringify(k)},x:0,y:0})`)});
}
E.saison = 'Printemps';

// ---- 12. Chance de prendre la flotte de l'argent ----
const prise = [];
for (const [w, esc] of [[12, 8], [8, 8], [6, 8], [4, 8], [3, 8], [2, 0], [9, 6], [1, 3]])
  prise.push({nom: `${w} vaisseaux contre ${esc} d'escorte`, entree: {vaisseaux: w, escorte: esc}, attendu: ev(`comFlotaP(${w},${esc})`)});

// ---- 13. Arrivée en Europe : vente, puis navire de retour vers la colonie ----
const arrivee = [];
for (const [cargo, taille, stockEu] of [[{four: 120, bois: 30}, 1, 50], [{sucre: 400}, 3, 10], [{argent: 50, tabac: 0.4}, 0, 0.5], [{morue: 80}, 2, 0]]) {
  const C = neuf(); const H = lieu({id: 'col', size: taille, port: true, anch: [0, 0]}); lieu({id: 'eur', lon: 2, lat: 48, size: 2, port: true, x: 5000, anch: [5000, 0]});
  C.eu.fra = {manuf: stockEu}; S.gold.fra = 0;
  ev(`comArrive(E.c={id:1,side:'fra',k:'mer',a:'col',b:'eur',an:'Col',bn:'Eur',cargo:${JSON.stringify(cargo)},home:'col',t:1,km:1,x:5000,y:0})`);
  const r = C.cv.find(c => c.ret);
  arrivee.push({nom: `${JSON.stringify(cargo)}, colonie de taille ${taille}, entrepôt ${stockEu}`, entree: {cargaison: cargo, taille, entrepot: stockEu},
    attendu: {tresor: r1(S.gold.fra), entrepot: C.eu.fra.manuf, retour: r ? r.cargo.manuf : 0, inonde: copie(C.G)}});
  void H;
}
const retour = [];
for (const q of [0, 1, 8, 24.5, 32]) {
  const C = neuf(); lieu({id: 'col', size: 1, port: true}); S.gold.fra = 0;
  ev(`comArrive({id:1,side:'fra',k:'mer',a:'eur',b:'col',an:'Eur',bn:'Col',cargo:{manuf:${q}},ret:1,t:1,km:1})`);
  retour.push({nom: `${q} balles livrées`, entree: {balles: q}, attendu: {tresor: r1(S.gold.fra), stock: (C.st.col || {}).manuf || 0}});
}

// ---- 14. Fort ennemi sur une piste : péage du quart, une fois ----
const peage = [];
for (const cargo of [{four: 40}, {four: 10.3, tabac: 3.3}, {four: 0.2}]) {
  neuf(); E.hasard = 0.4; S.gold.esp = 0; E.fort = {id: 'f1', side: 'esp', n: 'le fort'};
  const c = {id: 1, side: 'fra', k: 'canot', cargo: {...cargo}, x: 0, y: 0};
  ev('comLand(E.c=' + JSON.stringify(c) + ')'); const apres = copie(ev('E.c.cargo'));
  ev('comLand(E.c)'); const deux = copie(ev('E.c.cargo'));
  peage.push({nom: JSON.stringify(cargo), entree: {cargaison: cargo}, attendu: {cargaison: apres, deuxieme_passage: deux, prises: r1(S.gold.esp)}});
}
E.hasard = 0.5;

// ---- 15. Tempête : une part de la cargaison à la mer, une fois ----
const tempete = [];
for (const [k, cargo] of [['mer', {four: 100, bois: 33.3}], ['flota', {argent: 265, sucre: 12}], ['mer', {morue: 0.5}]]) {
  neuf(); S.nav.storms = [{x: 0, y: 0, r: 40}];
  ev(`comSea(E.c={id:1,side:'fra',k:${JSON.stringify(k)},cargo:${JSON.stringify(cargo)},x:0,y:0,esc:${k === 'flota' ? 8 : 0}})`);
  const apres = copie(ev('E.c.cargo')); ev('comSea(E.c)');
  tempete.push({nom: `${k} ${JSON.stringify(cargo)}`, entree: {genre: k, cargaison: cargo}, attendu: {cargaison: apres, deuxieme_tempete: copie(ev('E.c.cargo'))}});
}

// ---- 16. Flotte de l'argent : départ et cargaison ----
const flotte = [];
function cFlotte(nom, e) {
  const C = neuf(); S.day = e.jour; E.mois = e.mois; E.hasard = e.tirage;
  const hv = ev('prj(FL_HAV[0],FL_HAV[1])');
  for (const c of e.colonies || []) { const n = lieu({id: c.id, o: 'esp', port: true, lon: -82, lat: c.lat, x: hv[0] + (c.km || 0), y: hv[1], size: 2});
    comSt(n.id); Object.assign(C.st[n.id], c.stock); }
  if (e.mine) { const p = ev('prj(-65.75,-19.59)'); lieu({id: 'mine', o: 'esp', lon: -65, lat: -19.59, x: p[0], y: p[1], size: 1}); E.clim = {kg: 14, bi: 5}; }
  lieu({id: 'sev', o: 'esp', port: true, lon: -6, lat: 37.4, x: -598, y: 3739, size: 3});
  if (e.passee) C.fl.n = 1;
  if (e.retenue) C.fl.ret = e.retenue;
  if (e.blocus) S.block.sev = {side: 'fra'};
  ev('comFlota()');
  const f = C.cv.find(c => c.k === 'flota');
  flotte.push({nom, entree: e, attendu: {part: !!f, cargaison: f ? copie(f.cargo) : null, retenue: C.fl.ret ? copie(C.fl.ret) : null, avance: f ? r1(f.t / f.km) : 0,
    stocks: copie(Object.fromEntries((e.colonies || []).map(c => [c.id, C.st[c.id]])))}});
}
cFlotte('mars, sans mine sur la carte', {jour: 400, mois: 2, tirage: 0.5, passee: true});
cFlotte('août, tirage bas', {jour: 520, mois: 7, tirage: 0, passee: true});
cFlotte('mai : pas de départ', {jour: 430, mois: 4, tirage: 0.5, passee: true});
cFlotte('première flotte de 1607, déjà en mer', {jour: 3, mois: 0, tirage: 0.999});
cFlotte('colonies du sud et du nord', {jour: 400, mois: 2, tirage: 0.5, passee: true,
  colonies: [{id: 'hav', lat: 23, stock: {argent: 12, sucre: 30, tabac: 4.5, bois: 9}}, {id: 'flo', lat: 31, km: 300, stock: {argent: 3, tabac: 8}}]});
cFlotte('une mine sur la carte : pas d\'argent abstrait', {jour: 400, mois: 2, tirage: 0.5, passee: true, mine: true});
cFlotte('cargaison retenue par un blocus, qui part', {jour: 400, mois: 2, tirage: 0.5, passee: true, retenue: {argent: 70}});
cFlotte('Séville sous blocus : la flotte attend', {jour: 400, mois: 2, tirage: 0.5, passee: true, blocus: true});

publier('commerce', {
  aptitude: regle(['130-commerce-marchandises : comApt'], 'code',
    'g marchandise ; kg classe de Köppen-Geiger (1 à 30), bi biome (1 à 15), lat latitude en degrés, port, km_mine distance à la mine d\'argent la plus proche (sinon très loin)', aptitude),
  production: regle(['131-commerce-moteur : comProd', '130 : COM_SZ, COM_MUL'], 'code',
    'production mensuelle par marchandise d\'un lieu d\'Amérique (taille 0 village à 3 capitale), sans la traite ; aptitude < 0,05 : rien', production),
  climat_par_latitude: regle(['130-commerce-marchandises : comClim'], 'code', 'sans couche de climat : classe et biome tirés de la latitude', climat),
  prix: regle(['131-commerce-moteur : comPrice'], 'code', 'prix en or par unité ; inonde = volume déjà vendu (C.G), humeur = C.dr, lot = quantité vendue d\'un coup', prix),
  vente: regle(['131-commerce-moteur : comSell, comCredit'], 'code', 'trésor de départ 10 ; recu arrondi au dixième ; inonde après la vente', vente),
  marche_mensuel: regle(['131-commerce-moteur : comMonthly (marché)'], 'code', 'chaque mois : le marché se remet (×0,85) et l\'humeur dérive ; tirage = Math.random', marche),
  ateliers_d_europe: regle(['131-commerce-moteur : comMonthly (entrepôts)'], 'code',
    'stock de produits d\'Europe d\'une puissance après un mois ; tailles de ses villes d\'Europe ; ateliers = multiplicateur des marchés (bloc 169)', ateliers),
  besoin_des_colonies: regle(['131-commerce-moteur : comMonthly (consommation)'], 'code', 'une colonie consomme 0,3 × (taille + 1) balles si elle les a, et compte alors comme fournie (+20 % de revenu pendant 45 jours)', besoin),
  traite: regle(['131-commerce-moteur : comTrade, comNeighbours'], 'code',
    'comptoirs à x = 0 (et 200, ou [x, puissance]) km, relation des Anglais 0, villages sur l\'axe x ; climat Köppen 26 par défaut ; bon = multiplicateur des traités (comBonus) ; stocks = un par comptoir, dans l\'ordre ; tresor et achats après paiement en or', traite),
  relation_nation: regle(['131-commerce-moteur : comNatRel'], 'code', 'multiplicateur de traite selon la relation (-100 à 100) ; -1 en guerre', relation),
  vitesse_convoi: regle(['131-commerce-moteur : comSpd, COM_SPD'], 'code', 'km par jour ; saison et latitude du convoi', vitesse),
  prise_flotte_argent: regle(['131-commerce-moteur : comFlotaP'], 'code', 'chance par jour de croisement', prise),
  arrivee_europe: regle(['131-commerce-moteur : comArrive (vente, retour)'], 'code',
    'trésor de départ 0 ; marché neuf ; un navire de retour emporte min(entrepôt, arrondi(8 × (taille + 1))) balles si au moins 1', arrivee),
  arrivee_colonie: regle(['131-commerce-moteur : comArrive (retour)'], 'code', 'colonie de taille 1 ; la marge (35 % du prix des balles) va au trésor', retour),
  peage_fort: regle(['131-commerce-moteur : comLand (fort)'], 'code', 'fort espagnol sur la piste d\'un canot français ; un seul prélèvement par fort', peage),
  tempete: regle(['131-commerce-moteur : comSea (tempête)'], 'code', 'perte de 35 % (20 % pour la flotte), une seule fois par voyage', tempete),
  flotte_argent: regle(['131-commerce-moteur : comFlota'], 'code',
    'mois 0 = janvier (départs en mars = 2 et août = 7) ; colonies espagnoles près de La Havane ; argent abstrait 45 + arrondi(tirage × 30) sans mine ; +220 pour la flotte du printemps 1607, partie à 55 % du trajet', flotte),
});
