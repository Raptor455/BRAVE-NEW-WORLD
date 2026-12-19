'use strict';
// Références du contrôle des provinces. Voir docs/regles/controle.md.
// Le moteur européen V240-V250 (jeu/outils/europe240.cjs) tourne tel quel dans un bac à
// sable, sur son vrai catalogue (jeu/atlas240.gd). Les règles d'un site seul et la phase
// d'une province sont déjà prouvées par sieges.json (moteur V190).
const vm = require('node:vm');
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');
const {source} = require('../../jeu/outils/europe240.cjs');

const proj = monde({}, [ligne('008b', 'const LAEA='), ligne('008b', '{const r=Math.PI/180;LAEA.sp0'), corps('008b', 'function laeaF(lon,lat){')]);
let guerres = new Set(), own = {};
const S = {siege: {}, armies: [], gold: {}, day: 0};
const ctx = vm.createContext({Math, JSON, console, Object, Array, Number, Map, Set, isFinite,
  laeaF: (lon, lat) => proj(`laeaF(${lon},${lat})`), ownerN: id => own[id], NI: new Proxy({}, {get: (t, k) => k}), S,
  atWar: (a, b) => guerres.has([a, b].sort().join('/')), isMajor: () => true, sideName: s => s,
  ME: () => 'ang', armyFoodMax: () => 100, pwSet: () => {}, window: {}});
vm.runInContext(source(), ctx, {filename: 'europe240.cjs'});
const E = ctx.window.europe240;

// Le catalogue complet (chefs compris) relu comme le fait le moteur.
const fs = require('node:fs'), path = require('node:path');
const texte = fs.readFileSync(path.join(__dirname, '../../jeu/atlas240.gd'), 'utf8');
const table = k => JSON.parse('[' + texte.split('const ' + k + ' := [')[1].split(/\r?\n\]/)[0].trim().replace(/,$/, '') + ']');
const LIEUX = table('LIEUX'), ROUTES = table('ROUTES');
const PAYS = new Map(LIEUX.map(l => [l[0], l[4]])), PROVINCE = new Map(LIEUX.map(l => [l[0], l[5]]));
const SITE = new Map(E.secondaires.map(n => [n.id, n]));

function remettre({guerre = [], or = 100} = {}) {
  guerres = new Set(guerre.map(p => [...p].sort().join('/')));
  own = {}; S.siege = {}; S.armies = []; S.gold = {ang: or, esp: or, fra: or, hol: or}; S.day = 0;
  delete S.europe240;
  E.etat();
}
const lieu = id => S.europe240.lieux[id];
const armee = (side, id, hommes) => {
  const n = SITE.get(id);
  S.armies.push({id: S.armies.length + 1, side, x: n.x, y: n.y, legs: [], units: [{t: 'piquiers', men: hommes}]});
};

// Groupe d'un pays au format de controle_regles.reseau.
function groupe(code) {
  const sites = LIEUX.filter(l => l[4] === code).map(([id, , , , , , genre, , niveau = 0]) =>
    ({id, chef: genre === 'chef', fort: genre !== 'chef' && niveau > 0}));
  const voisins = {};
  for (const s of sites) voisins[s.id] = [];
  for (const c of ROUTES) for (let i = 1; i < c.length; i++) {
    const [a, b] = [c[i - 1], c[i]];
    if (PAYS.get(a) !== code || PAYS.get(b) !== code) continue;
    if (!voisins[a].includes(b)) voisins[a].push(b);
    if (!voisins[b].includes(a)) voisins[b].push(a);
  }
  return {sites, voisins};
}

// 1. Réseau d'un pays : lieux reliés, priorité de réouverture, impact d'une fermeture, appui des forts.
const reseau = [];
for (const [nom, code, prep] of [
  ['Angleterre en paix', 'ang', () => {}],
  ['Kingston occupé par la France', 'ang', () => { lieu('kingston240').pays = 'fra'; }],
  ['Kingston assiégé', 'ang', () => Object.assign(lieu('kingston240'), {attaque: 'fra', jours: 1})],
  ['Kingston et Romford occupés', 'ang', () => { lieu('kingston240').pays = 'fra'; lieu('romford240').pays = 'fra'; }],
  ['Londres assiégée', 'ang', () => { S.siege.londres = {side: 'fra', d: 2, need: 30}; }],
  ['Londres prise', 'ang', () => { own.londres = 'fra'; }],
  ['Provinces-Unies, deux places occupées', 'hol', () => { for (const s of E.secondaires.filter(s => s.origine === 'hol' && s.fort).slice(0, 2)) lieu(s.id).pays = 'esp'; }],
  ['Espagne en paix', 'esp', () => {}],
]) {
  remettre({guerre: [['ang', 'fra'], ['esp', 'hol']]});
  prep();
  const e = E.etat(), g = groupe(code), fermes = {};
  for (const s of g.sites) if (e.lieux[s.id].occupe || e.lieux[s.id].attaque) fermes[s.id] = true;
  const attendu = {};
  for (const s of g.sites) {
    const l = e.lieux[s.id];
    attendu[s.id] = {relie: l.relie, priorite: l.priorite, impact: l.impact, front: l.front, appui: !!l.appui};
  }
  reseau.push({nom, entree: {...g, fermes}, attendu});
}

// 2. Présence des armées : garnison effective d'un site tenu (appui des forts + présence amie).
const presence = [];
for (const [nom, id, prep] of [
  ['Village anglais sans armée', 'hampton240', () => {}],
  ['Passage anglais, 150 Anglais près', 'kingston240', () => armee('ang', 'kingston240', 150)],
  ['Passage anglais, 1 500 Anglais près', 'kingston240', () => armee('ang', 'kingston240', 1500)],
  ['Passage anglais, 5 000 Anglais près', 'kingston240', () => armee('ang', 'kingston240', 5000)],
  ['Passage anglais, 5 000 Anglais et 1 200 Français', 'kingston240', () => { armee('ang', 'kingston240', 5000); armee('fra', 'kingston240', 1200); }],
  ['Passage anglais, 99 Anglais', 'kingston240', () => armee('ang', 'kingston240', 99)],
  ['Passage occupé par la France, 1 500 Anglais près', 'kingston240', () => { lieu('kingston240').pays = 'fra'; armee('ang', 'kingston240', 1500); }],
]) {
  remettre({guerre: [['ang', 'fra']]});
  prep();
  const l = E.etat().lieux[id], n = SITE.get(id);
  // Points de présence comptés comme le moteur : chaque armée de 100 hommes et plus à 16 km.
  let points = 0;
  for (const a of S.armies) {
    const men = a.units[0].men;
    if (men < 100 || (a.x - n.x) ** 2 + (a.y - n.y) ** 2 > 256) continue;
    if (a.side !== n.origine && !guerres.has([a.side, n.origine].sort().join('/'))) continue;
    points += (a.side === n.origine ? 1 : -1) * (men >= 3000 ? 3 : men >= 1000 ? 2 : 1);
  }
  presence.push({nom, entree: {genre: n.fort ? 'fort' : n.pont ? 'pont' : 'autre', fort_relie: !!l.appui && !l.attaque,
    points, tenu: l.pays === n.origine, niveau: l.niveau}, attendu: {garnison: l.garnison}});
}

// 3. Une province au front, jour après jour : stabilité, population, accalmie, secours.
const fronts = [];
for (const [nom, province, prep, q0, jour = 1] of [
  ['Tamise sûre et intacte', 'Tamise', () => {}, {}],
  ['Tamise sûre, stabilité 80', 'Tamise', () => {}, {stabilite: 80, population: 95}, 3],
  ['Tamise sûre, accalmie au 7e jour', 'Tamise', () => {}, {joursFront: 12, accalmie: 6}],
  ['Tamise sûre avec secours', 'Tamise', () => {}, {stabilite: 60, population: 70, secours: 5}, 4],
  ['Tamise contestée, un village occupé', 'Tamise', () => { lieu('hampton240').pays = 'fra'; }, {}],
  ['Tamise contestée, 5e jour de front', 'Tamise', () => { lieu('hampton240').pays = 'fra'; }, {joursFront: 4, stabilite: 90}],
  ['Tamise contestée, secours', 'Tamise', () => { lieu('hampton240').pays = 'fra'; }, {joursFront: 9, stabilite: 70, secours: 3}],
  ['Tamise contestée, armée anglaise', 'Tamise', () => { lieu('hampton240').pays = 'fra'; armee('ang', 'windsor240', 2000); }, {}],
  ['Tamise contestée, armée française', 'Tamise', () => { lieu('hampton240').pays = 'fra'; armee('fra', 'hampton240', 2000); }, {joursFront: 4}],
  ['Tamise occupée', 'Tamise', () => { for (const id of ['kingston240', 'hampton240', 'windsor240', 'greenwich240', 'romford240', 'hertford250', 'walthamabbey250', 'chelmsford250']) lieu(id).pays = 'fra'; }, {joursFront: 9, stabilite: 3}],
]) {
  remettre({guerre: [['ang', 'fra']]});
  prep();
  const q = Object.assign(S.europe240.provinces[province], q0);
  const avant = {...q};
  S.day = jour;
  const p = E.etat().provinces[province];
  let points = 0;
  for (const s of E.secondaires.filter(s => s.province === province)) for (const a of S.armies) {
    const men = a.units[0].men;
    if ((a.x - s.x) ** 2 + (a.y - s.y) ** 2 > 256) continue;
    points += (a.side === s.origine ? 1 : -1) * (men >= 3000 ? 3 : men >= 1000 ? 2 : 1);
  }
  E.jour();
  const r = S.europe240.provinces[province];
  fronts.push({nom, entree: {front: {stabilite: avant.stabilite, population: avant.population, jours_front: avant.joursFront,
    accalmie: avant.accalmie, secours: avant.secours}, conteste: p.conteste, surcout: p.surcout, points, jour},
    attendu: {stabilite: r.stabilite, population: r.population, jours_front: r.joursFront, accalmie: r.accalmie, secours: r.secours}});
}

// 4. Pertes fiscales du jour et prélèvement par pièces entières.
const pertes = [];
for (const [nom, prep, dette, or] of [
  ['Angleterre en paix', () => {}, 0, 100],
  ['Un village occupé', () => { lieu('hampton240').pays = 'fra'; }, 29, 100],
  ['Un passage et un village occupés', () => { lieu('hampton240').pays = 'fra'; lieu('kingston240').pays = 'fra'; }, 28, 100],
  ['Tamise occupée, trésor vide', () => { for (const id of ['kingston240', 'hampton240', 'windsor240', 'greenwich240', 'romford240', 'hertford250', 'walthamabbey250', 'chelmsford250']) lieu(id).pays = 'fra'; }, 25, 0],
  ['Tamise occupée, stabilité basse', () => { for (const id of ['kingston240', 'hampton240', 'windsor240', 'greenwich240', 'romford240', 'hertford250', 'walthamabbey250', 'chelmsford250']) lieu(id).pays = 'fra'; Object.assign(S.europe240.provinces.Tamise, {stabilite: 50, population: 80}); }, 0, 3],
]) {
  remettre({guerre: [['ang', 'fra']]});
  prep();
  S.europe240.dettes.ang = dette;
  S.gold.ang = or;
  // Perte du jour : relevée avant la journée, comme le moteur (sans armée, rien ne bouge).
  const perte = E.etat().pays.ang.perte;
  E.jour();
  pertes.push({nom, entree: {dette, perte, tresor: or}, attendu: {paye: or - S.gold.ang, dette: S.europe240.dettes.ang}});
}

publier('controle', {
  reseau: regle('europe240.cjs reseau()', 'code', 'Réseau d’un pays, villes de campagne comme sources ; appui = fort voisin relié (vrai ou faux).', reseau),
  presence: regle('europe240.cjs etat()', 'code', 'Garnison d’un site tenu : base, appui du fort, 10 par point de présence amie.', presence),
  fronts: regle('europe240.cjs jour()', 'code', 'Usure d’une province contestée, accalmie, secours.', fronts),
  pertes: regle('europe240.cjs jour()', 'code', 'Dette fiscale cumulée, prélevée par trentièmes dans la limite du trésor.', pertes),
});
