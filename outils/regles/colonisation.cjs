'use strict';
// Références de la colonisation : paliers et croissance des établissements, grenier et exode,
// gestes du village, forts du génie, conditions de fondation. Voir docs/regles/colonisation.md.
// Le modèle de zones de contrôle est nouveau (décision du 16 décembre) : il n'a pas de
// référence dans l'ancien jeu et se prouve par ses propres tests (jeu/tests/test_colonisation.gd).
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

// Entourage : un village isolé sur une carte simulée. E porte les réponses de la carte.
const E = {};
const ev = monde({
  MONDE: true, E, CO_BASE: {vil: 0},
  S: {day: 0, armies: [], gold: {fra: 0}, colo: {v: [], f: []}, fac: {nat: {}}},
  log: () => {}, ME: () => 'fra', isMajor: () => true, sidesList: () => [], isHuman: () => true,
  COLO_ON: () => true, coSync: () => {}, coState: () => E.S.colo, coPromote: r => { E.promue = r.n; },
  terrainAt: () => E.terrain, latOf: () => E.latitude, nearestWater: () => E.cote,
  seasonAt: () => (E.hiver ? 'Hiver' : 'Été'), season: () => 'Été',
  coAmer: () => !!E.nation, indLandAt: () => (E.nation ? 'nat' : null), indWarPw: () => (E.nation && E.nation.guerre ? 'fra' : null),
  indCeded: () => !!(E.nation && E.nation.cession), trHas: () => !!(E.nation && E.nation.commerce || E.traite),
  indPtrOf: () => [], indPress: () => (E.nation ? E.nation.pression : 0),
  ownerN: () => 'fra', vRuined: () => !!E.ruine, hostileSides: (a, b) => a !== b, ncArmy: a => !!a.nc,
  villagesIn: () => E.villages || [], sideName: s => s, visAt: () => 0, TGEN: 0, coIncDirty: true,
  genOf: () => (E.ing ? {tr: ['ing']} : null), hasTr: (g, t) => !!(g && g.tr && g.tr.includes(t)),
}, [
  ligne('016', 'const deN='), ligne('121', 'const CO_MIN='), ligne('121', 'const coKOf='),
  corps('121', 'function coRate(r){'), corps('121', 'function coGrowK(v){'), corps('121', 'function coGrowth(){'),
  ligne('012', 'const VK='),
  corps('123', 'const FK={'), ligne('123', 'const FK_ORD='), ligne('123', 'const coForts='), ligne('123', 'const coFortNear='),
  ligne('075', 'const matOf='), ligne('075', 'const genIng='), ligne('075', 'const genDays='),
  corps('123', 'function ftCost(a,k,up){'), corps('123', 'function ftDaily(){'),
  ligne('160', 'const ET_ABRI='), ligne('160', 'const ET_SOL='), ligne('160', 'const etList='),
  ligne('160', 'function etOwner(r)'), corps('160', 'function etNation(r){'), ligne('160', 'function etWar(r,o)'),
  ligne('160', 'function etFort(r,o)'), ligne('160', 'const etTraite='), corps('160', 'function etBudget(r){'),
  corps('160', 'function etRefuge(r,o){'), ligne('160', 'function etPlaces(u,o)'), ligne('160', 'const etMoisN='), ligne('160', 'const etDit='),
  corps('160', 'function etMonth(){'), ligne('160', 'const etMine='), ligne('160', 'const etReliefCost='),
  corps('160', 'function etRelief(r,side){'), corps('160', 'function etInvite(r,side){'), corps('160', 'function etPalissadeWhy(r,side){'),
  // Conditions de fondation (121), sans la règle des terres ni celle des 900 km : le modèle de zones les remplace.
  'function fondable(x,y){const MIN=CO_MIN,pres=E.pres;' +
    ligne('121', '  for(const n of N){if(n.col)continue;') + ligne('121', "  if(!landFast(x,y)||!isLand(x,y))return {ok:false,why:'sur l\\'eau'};", 3) +
    ligne('121', '  for(const v of villagesIn(x-MIN,y-MIN,x+MIN,y+MIN))') + 'return {ok:true}}',
]);
const S = ev('S');
E.S = S;
const coVilOf = r => ({t: 0, rec: r, k: r.k});
ev('coVilOf=' + coVilOf.toString());
const terrains = ['plaine', 'foret', 'montagne', 'desert', 'marais', 'collines'];

// ---- 1. Paliers ----
const paliers = [0, 50, 399, 400, 999, 1000, 1999, 2000, 6000].map(pop =>
  ({nom: `${pop} habitants`, entree: {pop}, attendu: ev(`coKOf(${pop})`)}));

// ---- 2. Taux annuel de croissance ----
const taux = [];
function t(nom, e) {
  const entree = {terrain: 'plaine', latitude: 40, site: false, cote: false, voisins: 0, famine: false, atelier: false, nation: null, ...e};
  Object.assign(E, entree);
  const r = {id: 'r', x: 0, y: 0, k: 'village', pop: 500, site: entree.site ? 's' : null, famine: entree.famine,
    atelier: entree.atelier ? {fin: 99, side: 'fra'} : undefined};
  S.colo.v = [r, ...Array.from({length: entree.voisins}, (_, k) => ({id: 'v' + k, x: 10 + k, y: 0, k: 'village'}))];
  S.colo.f = entree.nation && entree.nation.fort ? [{x: 0, y: 1, side: 'fra', g: 60, k: 'blockhaus'}] : [];
  S.ind = entree.nation ? {} : undefined;
  taux.push({nom, entree, attendu: ev('coRate')(r)});
}
for (const terrain of terrains) t(terrain, {terrain});
for (const latitude of [-60, -30, 10, 14.9, 15, 25, 48, 48.1, 52, 52.1, 60]) t(`latitude ${latitude}`, {latitude});
t('site favorable', {site: true}); t('sur la côte', {cote: true});
for (const voisins of [1, 3, 4, 6]) t(`${voisins} voisins`, {voisins});
t('famine', {famine: true, site: true}); t('atelier', {atelier: true}); t('famine et atelier', {famine: true, atelier: true});
t('forêt froide, côte, site', {terrain: 'foret', latitude: 55, cote: true, site: true});
const N0 = {guerre: false, fort: false, cession: false, commerce: false, pression: 0};
t('terres sans accord', {nation: {...N0, pression: 2}}); t('pression forte', {nation: {...N0, pression: 9}});
t('cession', {nation: {...N0, cession: true, pression: 3}}); t('commerce', {nation: {...N0, commerce: true, pression: 1}});
t('cession et commerce', {nation: {...N0, cession: true, commerce: true}});
t('guerre', {nation: {...N0, guerre: true}}); t('guerre, fort', {nation: {...N0, guerre: true, fort: true}});
t('guerre, fort, désert', {terrain: 'desert', latitude: 5, nation: {...N0, guerre: true, fort: true}});

// ---- 3. Croissance d'un jour ----
const jour = [];
function j(nom, e) {
  const entree = {pop: 300, palier: 'ferme', taux: 0.1, menace: false, ruine: false, ...e};
  E.ruine = entree.ruine; E.promue = null;
  const r = {id: 'r', x: 0, y: 0, k: entree.palier, pop: entree.pop, n: 'Essai'};
  S.colo.v = [r]; S.colo.f = []; S.day = 12;
  ev('VIL=[{t:0,rec:null,k:null}];VIL[0].rec=S.colo.v[0];VIL[0].k=S.colo.v[0].k');
  S.armies = entree.menace ? [{x: 5, y: 5, side: 'esp', units: [{men: 100}]}] : [];
  ev(`coRate=()=>${entree.taux}`); ev('coGrowth()');
  jour.push({nom, entree, attendu: {pop: r.pop, palier: r.k, menace: r.thr === 12, promotion: E.promue === 'Essai'}});
}
for (const tx of [0.1, 0.06, 0.01, 0, -0.03, -0.12]) j(`taux ${tx}`, {taux: tx});
j('passe village', {pop: 399.9, taux: 0.1}); j('passe bourg', {pop: 999.95, palier: 'village', taux: 0.08});
j('devient ville', {pop: 1999.9, palier: 'bourg', taux: 0.09}); j('recule en ferme', {pop: 400, palier: 'village', taux: -0.06});
j('plancher', {pop: 50, taux: -0.2}); j('menacé', {pop: 800, palier: 'village', menace: true});
j('pillé', {pop: 700, palier: 'village', ruine: true}); j('pillé au plancher', {pop: 50.02, ruine: true});
j('grande ville en bourg', {pop: 1500, palier: 'bourg', taux: 0.2});

// ---- 4. Grenier du mois ----
const grenier = [];
function g(nom, e) {
  const entree = {pop: 300, grain: null, terrain: 'plaine', hiver: false, traite: false, voisin: false, ...e};
  Object.assign(E, {terrain: entree.terrain, hiver: entree.hiver, traite: entree.traite, nation: entree.traite ? {} : null});
  S.ind = entree.traite ? {} : undefined;
  const r = {id: 'r', x: 0, y: 0, k: ev('coKOf')(entree.pop), pop: entree.pop, side: 'fra', grain: entree.grain ?? undefined};
  S.colo.v = [r, ...(entree.voisin ? [{id: 'u', x: 30, y: 0, k: 'village', pop: 150, side: 'fra'}] : [])]; S.colo.f = [];
  const b = ev('etBudget')(r); delete b.war;
  grenier.push({nom, entree, attendu: b});
}
for (const terrain of terrains) g(terrain, {terrain});
for (const pop of [50, 299, 300, 1200]) g(`${pop} habitants`, {pop});
g('hiver', {hiver: true}); g('hiver, réserve vide', {hiver: true, grain: 0}); g('hiver, désert, vide', {hiver: true, terrain: 'desert', grain: 0, pop: 900});
g('grenier plein', {grain: 60}); g('traité de commerce', {traite: true, grain: 5}); g('voisin', {voisin: true, grain: 0, terrain: 'desert'});
g('traité et voisin', {traite: true, voisin: true, hiver: true, grain: 1});

// ---- 5. Bilan du mois (grenier, disette, guerre et refuges) ----
const mois = [];
function m(nom, e) {
  const entree = {pop: 300, grain: null, famine: false, terrain: 'plaine', hiver: false, guerre: false, fort: false, refuge: null, ...e};
  Object.assign(E, {terrain: entree.terrain, hiver: entree.hiver, traite: false, nation: entree.guerre ? {guerre: true} : null});
  S.ind = entree.guerre ? {} : undefined; S.day = 60;
  const r = {id: 'r', x: 0, y: 0, k: ev('coKOf')(entree.pop), pop: entree.pop, side: 'fra', n: 'Essai', famine: entree.famine, grain: entree.grain ?? undefined};
  S.colo.v = [r]; S.colo.f = entree.fort ? [{x: 1, y: 0, side: 'fra', g: 60, k: 'blockhaus'}] : [];
  let u = null;
  if (entree.refuge) {
    // le village refuge est sur d'autres terres (nation: null), gardé par un fort, à la distance donnée
    u = {id: 'u', x: entree.refuge.km, y: 0, k: 'village', pop: 500, side: 'fra', n: 'Abri', nation: null,
      acc: entree.refuge.deja ? {m: 2, n: entree.refuge.deja} : undefined};
    S.colo.v.push(u); S.colo.f.push({x: entree.refuge.km, y: 1, side: 'fra', g: 10, k: entree.refuge.fort});
  }
  ev('etMonth()');
  mois.push({nom, entree, attendu: {pop: r.pop, grain: r.grain ?? null, famine: !!r.famine, exode: !!r.exode,
    refuge: u ? u.pop - 500 : null}});
}
m('paix, plaine'); m('paix, disette', {terrain: 'desert', hiver: true, grain: 0, pop: 900}); m('disette déjà notée', {terrain: 'desert', grain: 0, famine: true});
m('fin de disette', {famine: true, grain: 30}); m('petite ferme en disette', {pop: 60, grain: 0, hiver: true, terrain: 'marais'});
m('guerre sans fort ni refuge', {guerre: true}); m('guerre, fort', {guerre: true, fort: true}); m('guerre, petit village', {guerre: true, pop: 55});
m('guerre, grand village', {guerre: true, pop: 1600}); m('guerre, refuge proche', {guerre: true, pop: 1000, refuge: {km: 30, fort: 'blockhaus'}});
m('guerre, refuge trop loin', {guerre: true, refuge: {km: 46, fort: 'bastion'}});
m('guerre, refuge plein', {guerre: true, pop: 2000, refuge: {km: 20, fort: 'blockhaus', deja: 50}});
m('guerre, refuge déjà rempli', {guerre: true, refuge: {km: 20, fort: 'blockhaus', deja: 60}});

// ---- 6. Gestes sur un village ----
const gestes = [];
function geste(nom, e) {
  const entree = {geste: 'vivres', pop: 300, grain: null, famine: false, or: 500, guerre: false, fort_proche: false, ...e};
  Object.assign(E, {terrain: 'plaine', hiver: false, traite: false, nation: entree.guerre ? {guerre: true} : null});
  S.ind = entree.guerre ? {} : undefined; S.gold.fra = entree.or;
  const r = {id: 'r', x: 0, y: 0, k: ev('coKOf')(entree.pop), pop: entree.pop, side: 'fra', famine: entree.famine, grain: entree.grain ?? undefined};
  S.colo.v = [r]; S.colo.f = entree.fort_proche ? [{x: 5, y: 0, side: 'esp', g: 0, k: 'blockhaus'}] : [];
  const att = {cout: ev('etReliefCost')(r)};
  if (entree.geste === 'vivres') att.ok = ev('etRelief')(r, 'fra');
  else if (entree.geste === 'accueil') att.ok = ev('etInvite')(r, 'fra');
  else { att.raison = ev('etPalissadeWhy')(r, 'fra'); }
  Object.assign(att, {or: S.gold.fra, pop: r.pop, grain: r.grain ?? null, famine: !!r.famine});
  gestes.push({nom, entree, attendu: att});
}
geste('vivres'); geste('vivres, disette', {grain: 0, famine: true}); geste('vivres, grenier plein', {grain: 60});
geste('vivres, trésor vide', {or: 30}); geste('vivres, petit village', {pop: 40, grain: 1}); geste('vivres, guerre', {guerre: true});
geste('vivres, presque plein', {grain: 55, famine: true});
geste('accueil', {geste: 'accueil'}); geste('accueil, disette', {geste: 'accueil', famine: true});
geste('accueil, presque ville', {geste: 'accueil', pop: 1961}); geste('accueil, juste', {geste: 'accueil', pop: 1960, or: 80});
geste('accueil, guerre', {geste: 'accueil', guerre: true});
geste('palissade', {geste: 'palissade', or: 180}); geste('palissade, petit', {geste: 'palissade', pop: 99});
geste('palissade, pauvre', {geste: 'palissade', or: 179}); geste('palissade, fort voisin', {geste: 'palissade', fort_proche: true});
geste('palissade, guerre', {geste: 'palissade', guerre: true});

// ---- 7. Coût d'un chantier de fort ----
const chantier = [];
for (const [k, up] of [['blockhaus', null], ['palissade', null], ['bastion', null], ['palissade', 'blockhaus'], ['bastion', 'palissade']])
  for (const [unites, ingenieur] of [[2, false], [4, false], [6, true], [3, true]]) {
    E.ing = ingenieur;
    const a = {units: Array(unites).fill({}), mat: 0};
    chantier.push({nom: `${up ? up + ' → ' : ''}${k}, ${unites} unités${ingenieur ? ', ingénieur' : ''}`,
      entree: {niveau: k, depuis: up, unites, ingenieur}, attendu: ev('ftCost')(a, k, up ? {k: up} : null)});
  }

// ---- 8. Un jour de fort : vivres, garnison, siège ----
const fort = [];
function f(nom, e) {
  const entree = {niveau: 'palissade', garnison: 100, vivres: 50, villages: [], villes: [], assiegeants: 0, secours: false, ...e};
  E.villages = entree.villages.map(k => ({k, t: 0})); E.ruine = false;
  ev('N=[]'); for (const taille of entree.villes) ev(`N.push({i:N.length,x:10,y:0,size:${taille}})`);
  const ft = {id: 'f', k: entree.niveau, n: 'Fort', x: 0, y: 0, side: 'fra', g: entree.garnison, food: entree.vivres};
  S.colo.f = [ft]; S.colo.v = [];
  S.armies = [];
  if (entree.assiegeants) S.armies.push({x: 1, y: 0, side: 'esp', legs: [], units: [{men: entree.assiegeants}]});
  if (entree.secours) S.armies.push({x: 0, y: 2, side: 'fra', legs: [], units: [{men: 500}]});
  ev('ftDaily()');
  const reste = S.colo.f[0];
  fort.push({nom, entree, attendu: reste ? {sort: reste.side === 'fra' ? 'tient' : 'pris', garnison: reste.g, vivres: reste.food, niveau: reste.k}
    : {sort: 'brûlé', garnison: null, vivres: null, niveau: null}});
}
f('isolé'); f('plein', {garnison: 150, vivres: 150}); f('villages', {villages: ['ferme', 'village', 'bourg']});
f('villes', {villes: [1, 3], villages: ['bourg', 'bourg']}); f('blockhaus vide', {niveau: 'blockhaus', garnison: 0, vivres: 0});
f('assiégé', {assiegeants: 2000}); f('petit siège', {assiegeants: 100, niveau: 'bastion', garnison: 400, vivres: 400});
f('assiégé affamé', {assiegeants: 3000, vivres: 0}); f('secouru', {assiegeants: 3000, secours: true});
f('blockhaus brûlé', {niveau: 'blockhaus', garnison: 5, assiegeants: 1000}); f('bastion pris', {niveau: 'bastion', garnison: 3, assiegeants: 5000});

// ---- 9. Fondation : distances et terrain ----
const fondation = [];
function fo(nom, e) {
  const entree = {lieu_km: 50, village_km: 50, pres: false, eau: false, terrain: 'plaine', altitude: 200, ...e};
  ev(`N=[{id:'lieu',n:'Lieu',x:${entree.lieu_km},y:0}]`); E.pres = entree.pres ? 'lieu' : null;
  E.terrain = entree.terrain; E.villages = [{x: 0, y: entree.village_km, n: 'Hameau'}];
  ev(`landFast=()=>${!entree.eau};isLand=()=>${!entree.eau};demH=()=>${entree.altitude};terrainAt=()=>E.terrain`);
  const r = ev('fondable')(0, 0);
  fondation.push({nom, entree, attendu: {ok: r.ok, raison: r.why || ''}});
}
fo('libre'); fo('lieu à 15 km', {lieu_km: 15}); fo('lieu à 14,9 km', {lieu_km: 14.9}); fo('dans le lieu', {lieu_km: 1.5});
fo('site sur un lieu existant à 6 km', {lieu_km: 6, pres: true}); fo('site sur un lieu existant à 4 km', {lieu_km: 4, pres: true});
fo('village à 10 km', {village_km: 10}); fo('village à 15 km', {village_km: 15}); fo('sur l\'eau', {eau: true});
fo('marais', {terrain: 'marais'}); fo('montagne à 1 500 m', {terrain: 'montagne', altitude: 1500}); fo('montagne à 1 501 m', {terrain: 'montagne', altitude: 1501});

const O = s => [`${s}`];
publier('colonisation', {
  palier: regle(O('121 : coKOf, CO_KPOP'), 'code', 'pop : habitants ; rend le palier (ferme, village, bourg). La ville (2 000) est une promotion à part.', paliers),
  taux_croissance: regle(['121 : coRate'], 'code', 'Taux annuel (0,06 = 6 %). latitude en degrés ; voisins = villages fondés à moins de 40 km ; nation = terres d\'une nation amérindienne (pression = colons sans accord, bloc 143).', taux),
  croissance_jour: regle(['121 : coGrowth, coGrowK'], 'code', 'Un jour : taux annuel donné ; menace = armée ennemie à moins de 15 km ; ruine = village pillé. promotion = le bourg atteint 2 000 habitants.', jour),
  grenier: regle(['160 : etBudget, ET_SOL, ET_MOIS'], 'code', 'Budget du mois en unités de vivres (une unité nourrit 25 habitants un mois). grain null = réserve inconnue (deux mois). voisin = village de 100 habitants et plus à moins de 90 km.', grenier),
  bilan_mois: regle(['160 : etMonth, etRefuge, etPlaces'], 'code', 'Clôture du mois d\'un village. guerre = guerre avec la nation dont il occupe les terres ; fort = fort ami à moins de 3 km ; refuge = village gardé (km, niveau du fort, réfugiés déjà accueillis ce mois). refuge rendu = habitants reçus.', mois),
  gestes: regle(['160 : etReliefCost, etRelief, etInvite, etPalissadeWhy, ET_ACCUEIL, ET_PALISSADE'], 'code', 'Gestes du maître du village. or = trésor après le geste. fort_proche = un fort (même étranger) à moins de 6 km.', gestes),
  chantier_fort: regle(['123 : FK, ftCost', '075 : genDays'], 'code', 'Coût d\'un chantier : m = matériel, or, d = jours. depuis = niveau déjà bâti sur place. Moins de 4 unités : ×1,5 jours ; ingénieur : ×0,7.', chantier),
  jour_fort: regle(['123 : ftDaily'], 'code', 'Un jour d\'un fort ami. villages = paliers des villages amis à moins de 40 km ; villes = tailles des villes amies à moins de 40 km ; assiegeants = hommes ennemis arrêtés à moins de 2 km ; secours = armée amie à moins de 3 km.', fort),
  fondation: regle(['121 : coCheck (distances, eau, marais, montagne)'], 'code', 'lieu_km = distance au lieu le plus proche ; pres = ce lieu est celui du site favorable (5 km suffisent) ; village_km = distance au village le plus proche. Les règles des terres et des 900 km sont remplacées par les zones.', fondation),
});
