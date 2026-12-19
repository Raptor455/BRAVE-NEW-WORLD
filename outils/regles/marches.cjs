'use strict';
// Références des marchés de 1607 (mode pays) : grains, bois et draps, échanges entre
// villes, trois édits, priorité royale et ateliers. Bloc 169 (marches22), exécuté tel quel
// sur de petits mondes. Voir docs/regles/marches.md.
const {ligne, monde, publier, regle, copie} = require('./ancien.cjs');

const N = [], NI = {}, EDGES = [];
const E = {bat: {}, guerre: [], allies: [], or: {}, traites: {}};
const S = {day: 0, gold: E.or, cours23: {traites: E.traites}};
const marches = ligne('169', 'const marches22=(()=>{', 372)
  .replace('return {actif,', 'return {profil,fabrication,preparer,reseau,actif,');
const ev = monde({
  S, N, NI, EDGES, E, MONDE: true, MONTHS: ['mars'],
  bnwOn: () => true, sidesList: () => ['fra', 'esp', 'hol'], comAmer: () => false,
  ownerN: i => N[i].o, comNode: id => (NI[id] == null ? null : N[NI[id]]),
  bl: (id, k) => (E.bat[id] && E.bat[id][k]) || 0,
  edgeClosed: e => !!e.ferme,
  atWar: (a, b) => E.guerre.some(([x, y]) => (x === a && y === b) || (x === b && y === a)),
  relOf: (a, b) => (E.allies.some(([x, y]) => (x === a && y === b) || (x === b && y === a)) ? 'allie' : 'paix'),
  // Traités de la cour (bloc 171) : clé « a|b » triée, livraisons de lots et accord commercial.
  cours23: {ferme: () => false, traite: (a, b, d) => {
    const t = E.traites[a < b ? a + '|' + b : b + '|' + a];
    return t && d <= t.fin ? t : null;
  }},
  log: () => {}, ME: () => 'fra',
  // Accroches que le bloc enveloppe à la fin ; sans effet ici.
  townIncome: () => 0, ordParts: () => [], income: () => ({inc: 0, up: 0}),
}, [
  ligne('016', 'const AN0='), ligne('016', 'function cal(d)'), ligne('016', 'const relKey='),
  ligne('009', 'function hash(x,y)'), ligne('009', 'function vnoise(x,y)', 2),
  marches,
]);
const M = ev('marches22');

// ---- Un petit monde ----
// lieux : {id, o (maître), o0 (puissance d'origine, défaut = o), taille, port, terr, lon, lat, x, y}
function poser(w) {
  N.length = 0; EDGES.length = 0;
  for (const k in NI) delete NI[k];
  w.lieux.forEach((l, i) => {
    NI[l.id] = i;
    N.push({i, id: l.id, n: l.id, o: l.o, o0: l.o0 || l.o, size: l.taille, port: !!l.port, terr: l.terr || 'plaine',
      lon: l.lon, lat: l.lat, x: l.x, y: l.y});
  });
  for (const [a, b, km, type, ferme] of w.liaisons || []) EDGES.push({a: NI[a], b: NI[b], km, type: type || 'route', ferme: !!ferme});
  E.bat = w.batiments || {}; E.guerre = w.guerres || []; E.allies = w.allies || [];
  for (const k in E.traites) delete E.traites[k];
  Object.assign(E.traites, w.traites || {});
  S.siege = {}; for (const id of w.sieges || []) S.siege[id] = 1;
  S.block = {}; for (const [id, side] of w.blocus || []) S.block[id] = {side};
  for (const k of ['fra', 'esp', 'hol']) E.or[k] = 500;
}
const lieu = (id, o, taille, lon, lat, plus = {}) => ({id, o, taille, lon, lat, x: lon * 75, y: -lat * 111, ...plus});

// ---- 1. Besoins, profil et stock d'ouverture d'une ville ----
const villes = [];
const LIEUX = [
  lieu('paris', 'fra', 3, 2.35, 48.86), lieu('chartres', 'fra', 1, 1.49, 48.45),
  lieu('marseille', 'fra', 2, 5.37, 43.3, {port: true}), lieu('grenoble', 'fra', 1, 5.72, 45.19, {terr: 'montagne'}),
  lieu('amsterdam', 'hol', 2, 4.9, 52.37, {port: true}), lieu('stockholm', 'sue', 2, 18.07, 59.33, {port: true, terr: 'foret'}),
  lieu('seville', 'esp', 3, -5.98, 37.39), lieu('lille', 'esp', 2, 3.06, 50.63, {o0: 'esp'}),
  lieu('hameau', 'dan', 0, 10, 56, {terr: 'foret'}), lieu('londres', 'ang', 3, -0.12, 51.5, {port: true}),
  lieu('lisbonne', 'por', 3, -9.14, 38.72, {port: true}),
];
poser({lieux: LIEUX});
for (const n of N) villes.push({nom: n.id, entree: {taille: n.size, port: n.port, terrain: n.terr, lat: n.lat, origine: n.o0, id: n.id},
  attendu: {besoin: M.foyer(n), profil: M.profil(n), ouverture: M.ouverture(n)}});

// ---- 2. Prix d'un lot ----
const prix = [];
for (const i of [0, 1, 2]) for (const [stock, besoin, defaut] of [[0, 20, 0], [10, 20, 0], [20, 20, 0], [40, 20, 0], [200, 20, 0], [0, 20, 20], [5, 0, 0], [0, 50, 30]])
  prix.push({nom: `bien ${i}, stock ${stock}, besoin ${besoin}, manque ${defaut}`, entree: {bien: i, stock, besoin, manque: defaut},
    attendu: M.prix(i, stock, besoin, defaut)});

// ---- 3. Production du mois ----
const production = [];
function f(nom, l, jour, w = {}) {
  poser({lieux: [l], ...w});
  const A = {chantiers: w.chantiers || {}};
  const r = M.fabrication(N[0], jour, A);
  production.push({nom, entree: {lieu: {taille: l.taille, port: !!l.port, terrain: l.terr || 'plaine', lat: l.lat, lon: l.lon, origine: l.o0 || l.o, id: l.id},
    jour, siege: !!(w.sieges || []).length, blocus: (w.blocus || []).some(([, side]) => side !== l.o), chantier: (w.chantiers || {})[l.id] || null,
    marche: ((w.batiments || {})[l.id] || {}).mar || 0}, attendu: r});
}
for (const jour of [30, 120, 210, 300]) f(`Paris, jour ${jour}`, LIEUX[0], jour);
f('Chartres, automne', LIEUX[1], 210);
f('Marseille, hiver', LIEUX[2], 300);
f('Grenoble assiégée', LIEUX[3], 120, {sieges: ['grenoble']});
f('Amsterdam bloquée par l’Espagne', LIEUX[4], 120, {blocus: [['amsterdam', 'esp']]});
f('Amsterdam « bloquée » par elle-même', LIEUX[4], 120, {blocus: [['amsterdam', 'hol']]});
f('Stockholm, hiver', LIEUX[5], 330);
f('Séville, marché de niveau 2', LIEUX[6], 60, {batiments: {seville: {mar: 2}}});
f('Paris, moulins achevés', LIEUX[0], 210, {chantiers: {paris: {g: 0, fin: 180}}});
f('Paris, tissages en chantier', LIEUX[0], 210, {chantiers: {paris: {g: 2, fin: 240}}});
for (const [lon, lat] of [[-3, 40], [12, 45], [20, 50], [-8, 53], [25, 60], [0, 0]])
  f(`rendement à ${lon}°, ${lat}°`, lieu('x', 'fra', 2, lon, lat), 400);

// ---- 4. Un mois de marché sur un petit monde ----
const mois = [];
const vueVille = v => ({sousSiege: v.sousSiege, blocus: v.blocus, rendement: v.rendement, depart: v.depart, prod: v.prod, besoin: v.besoin, stock: v.stock, cible: v.cible, capacite: v.capacite,
  recu: v.recu, vendu: v.vendu, perdu: v.perdu, manque: v.manque, prix: v.prix, ordre: v.ordre, perte: v.perte});
const vuePays = b => ({droits: b.droits, redevances: b.redevances, aide: b.aide, entretien: b.entretien, entree: b.entree, sortie: b.sortie,
  besoin: b.besoin, stock: b.stock, manque: b.manque, prod: b.prod, cours: b.cours, historique: b.historique, crises: b.crises});
function m(nom, w, jour = 30, avant = null, nomAvant = null) {
  poser(w);
  const A = avant || {v: 1, jour: -1, villes: {}, pays: {}, liens: [], choix: w.choix || {}, chantiers: w.chantiers || {}};
  const R = M.calcul(jour, A);
  const vv = {}, pp = {};
  for (const id in R.villes) vv[id] = vueVille(R.villes[id]);
  for (const s in R.pays) if (Object.values(R.villes).some(v => v.side === s)) pp[s] = vuePays(R.pays[s]);
  mois.push({nom, entree: {...w, jour, mois_precedent: nomAvant}, attendu: {villes: vv, pays: pp, liens: R.liens, choix: R.choix, contrats: R.contrats}});
  return R;
}
const FR = [lieu('paris', 'fra', 3, 2.35, 48.86), lieu('chartres', 'fra', 1, 1.49, 48.45), lieu('orleans', 'fra', 2, 1.9, 47.9),
  lieu('rouen', 'fra', 2, 1.1, 49.44, {port: true}), lieu('beauce', 'fra', 0, 1.6, 48.1)];
const ROUTES = [['paris', 'chartres', 90], ['chartres', 'orleans', 75], ['paris', 'rouen', 135], ['chartres', 'beauce', 40], ['orleans', 'beauce', 45, 'piste'], ['rouen', 'orleans', 60, 'mer']];
const r1 = m('France, printemps, libre circulation', {lieux: FR, liaisons: ROUTES});
m('France, deux mois plus tard (stocks reportés)', {lieux: FR, liaisons: ROUTES}, 90, r1, 'France, printemps, libre circulation');
m('France, hiver', {lieux: FR, liaisons: ROUTES}, 300);
m('France, réserves royales', {lieux: FR, liaisons: ROUTES, choix: {fra: {edit: 'reserve', priorite: null}}}, 210);
m('France, foires franches', {lieux: FR, liaisons: ROUTES, choix: {fra: {edit: 'foire', priorite: null}}}, 210);
m('France, priorité à Rouen', {lieux: FR, liaisons: ROUTES, choix: {fra: {edit: 'libre', priorite: 'rouen'}}});
m('France, priorité sur une ville étrangère : effacée', {lieux: FR, liaisons: ROUTES, choix: {fra: {edit: 'libre', priorite: 'gand'}}});
m('France, Paris assiégée', {lieux: FR, liaisons: ROUTES, sieges: ['paris']}, 120);
m('France, route coupée par la neige', {lieux: FR, liaisons: [...ROUTES.slice(0, 2), ['paris', 'rouen', 135, 'route', true], ...ROUTES.slice(3)]}, 300);
m('France, moulins achevés à Chartres, greniers à Paris', {lieux: FR, liaisons: ROUTES, chantiers: {chartres: {g: 0, fin: 30}},
  batiments: {paris: {gre: 1, mar: 1}}}, 210);
const FL = [lieu('lille', 'esp', 2, 3.06, 50.63), lieu('anvers', 'esp', 3, 4.4, 51.22, {port: true}), lieu('bruxelles', 'esp', 2, 4.35, 50.85),
  lieu('amiens', 'fra', 2, 2.3, 49.9), lieu('paris', 'fra', 3, 2.35, 48.86), lieu('rouen', 'fra', 2, 1.1, 49.44, {port: true}),
  lieu('amsterdam', 'hol', 2, 4.9, 52.37, {port: true}), lieu('utrecht', 'hol', 1, 5.12, 52.09)];
const RF = [['lille', 'anvers', 120], ['anvers', 'bruxelles', 45], ['lille', 'bruxelles', 110], ['lille', 'amiens', 115],
  ['amiens', 'paris', 130], ['amiens', 'rouen', 120], ['amsterdam', 'utrecht', 40], ['utrecht', 'anvers', 150]];
m('Frontière en paix', {lieux: FL, liaisons: RF}, 210);
m('Frontière en paix, hiver', {lieux: FL, liaisons: RF}, 300);
m('France et Espagne en guerre', {lieux: FL, liaisons: RF, guerres: [['fra', 'esp']]}, 210);
m('France et Espagne alliées', {lieux: FL, liaisons: RF, allies: [['fra', 'esp']]}, 210);
m('Espagne en réserves royales, Provinces-Unies en foires', {lieux: FL, liaisons: RF,
  choix: {esp: {edit: 'reserve', priorite: null}, hol: {edit: 'foire', priorite: null}}}, 210);
m('Anvers bloquée : plus de cabotage', {lieux: FL, liaisons: RF, blocus: [['anvers', 'hol']]}, 210);
// Traités (bloc 171) : t.b livre des lots à t.a ; accord commercial.
const LIVRER = {a: 'esp', b: 'fra', commerce: false, bien: 0, lots: 6, fin: 400};
m('Livraisons de grain de la France à l’Espagne', {lieux: FL, liaisons: RF, traites: {'esp|fra': LIVRER}}, 300);
m('Livraisons de grain de la France à l’Espagne, quota large', {lieux: FL, liaisons: RF, traites: {'esp|fra': {...LIVRER, lots: 20}}}, 210);
m('Livraisons de bois de l’Espagne aux Provinces-Unies', {lieux: FL, liaisons: RF, traites: {'esp|hol': {...LIVRER, a: 'hol', b: 'esp', bien: 1, lots: 3}}}, 210);
m('Accord commercial entre France et Espagne', {lieux: FL, liaisons: RF, traites: {'esp|fra': {...LIVRER, commerce: true, bien: -1, lots: 0}}}, 210);
m('Accord commercial entre France et Espagne, hiver', {lieux: FL, liaisons: RF, traites: {'esp|fra': {...LIVRER, commerce: true, bien: -1, lots: 0}}}, 300);
m('Traité échu : plus de livraisons', {lieux: FL, liaisons: RF, traites: {'esp|fra': {...LIVRER, fin: 200}}}, 300);
m('Ports aménagés', {lieux: FL, liaisons: RF, batiments: {anvers: {port: 2, mar: 1}, amsterdam: {port: 1}}}, 120);

// ---- 5. Décisions des marchés ----
const decisions = [];
function d(nom, side, c, w = {}) {
  poser({lieux: FR.concat([lieu('lille', 'esp', 2, 3.06, 50.63)]), liaisons: ROUTES});
  S.day = w.jour || 45; E.or.fra = w.or == null ? 500 : w.or;
  S.marches22 = {v: 1, jour: 30, villes: {}, pays: {}, liens: [], choix: copie(w.choix || {}), chantiers: copie(w.chantiers || {})};
  if (w.siege) S.siege[w.siege] = 1;
  const ok = M.decider(side, c);
  decisions.push({nom, entree: {puissance: side, ordre: c, jour: S.day, or: w.or == null ? 500 : w.or, choix: w.choix || {}, chantiers: w.chantiers || {}, siege: w.siege || null},
    attendu: {accepte: ok, choix: S.marches22.choix, chantiers: S.marches22.chantiers, or: E.or.fra}});
}
d('édit des réserves royales', 'fra', {action: 'edit', valeur: 'reserve'});
d('édit inconnu', 'fra', {action: 'edit', valeur: 'monopole'});
d('priorité à Chartres', 'fra', {action: 'priorite', id: 'chartres'});
d('retirer la priorité', 'fra', {action: 'priorite', id: 'chartres'}, {choix: {fra: {edit: 'foire', priorite: 'chartres'}}});
d('priorité sur une ville d’autrui', 'fra', {action: 'priorite', id: 'lille'});
d('bâtir des moulins', 'fra', {action: 'batir', id: 'orleans', g: 0});
d('bâtir des tissages, jour 60 pile', 'fra', {action: 'batir', id: 'orleans', g: 2}, {jour: 60});
d('bâtir sans l’or', 'fra', {action: 'batir', id: 'orleans', g: 1}, {or: 54});
d('un chantier déjà ouvert', 'fra', {action: 'batir', id: 'orleans', g: 1}, {chantiers: {orleans: {g: 0, fin: 60}}});
d('bâtir dans une ville assiégée', 'fra', {action: 'batir', id: 'orleans', g: 1}, {siege: 'orleans'});
d('bien inconnu', 'fra', {action: 'batir', id: 'orleans', g: 3});

publier('marches', {
  ville: regle(['169-marches-1607 : foyer, profil, ouverture'], 'code',
    'Besoin mensuel (grains, bois, draps, en lots), profil de production et stock d’ouverture d’une ville.', villes),
  prix: regle(['169-marches-1607 : base, prix'], 'code', 'Prix d’un lot en centièmes d’or selon le stock, le besoin et le manque.', prix),
  production: regle(['169-marches-1607 : fabrication', '009 : hash, vnoise', '016 : cal'], 'code',
    'Besoin et production du mois clos au jour donné, avec la saison, l’aléa du trimestre, le siège, le blocus, le marché et l’atelier.', production),
  mois_de_marche: regle(['169-marches-1607 : preparer, reseau, repartir, calcul'], 'code',
    'Règlement mensuel complet sur un petit monde. liaisons : [a, b, km, type, fermée]. Coordonnées x = lon × 75, y = −lat × 111 km. Sans contrats de commerce ni population civile.', mois),
  decisions: regle(['169-marches-1607 : decider, prixTravaux, moisSuivant'], 'code',
    'Édit (libre, reserve, foire), priorité royale (une ville, un second ordre la retire), atelier (g = 0 moulins, 1 scierie, 2 tissages).', decisions),
});
