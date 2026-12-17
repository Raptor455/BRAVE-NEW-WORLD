'use strict';
// Références des lignes d'approvisionnement : ligne d'une armée vers une ville amie,
// apport d'une ligne ouverte, convois de chariots, réseau des relais et lieux isolés.
// Voir docs/regles/lignes.md.
const fs = require('node:fs'), path = require('node:path'), vm = require('node:vm');
const {ligne, corps, monde, publier, regle, JOUR_DE} = require('./ancien.cjs');

const RACINE = path.resolve(__dirname, '../..');
const E = {};

// ---------------------------------------------------------------------------
// 1. Ligne de ravitaillement d'une armée (bloc 032 lineOf, bloc 017 dijkstra)
// ---------------------------------------------------------------------------
// Petit réseau inventé, aux distances toutes différentes pour qu'aucune égalité
// ne décide d'un chemin. Les coûts en jours sont donnés par une vitesse fixe par type.
const VITESSE = {route: 23, piste: 20, chemin: 16};
const LIEUX = [
  ['amiens', 0, 0], ['corbie', 14, 3], ['albert', 27, 9], ['bapaume', 43, 14], ['arras', 52, 30],
  ['peronne', 37, -6], ['ham', 55, -16], ['saintquentin', 74, -12], ['cambrai', 76, 12], ['doullens', 7, 27],
  ['abbeville', -38, 20], ['montdidier', 3, -33], ['paris', -5, -118], ['lens', 63, 46], ['douai', 81, 38],
];
const TRONCONS = [
  ['amiens', 'corbie', 15.2, 'route'], ['corbie', 'albert', 14.1, 'route'], ['albert', 'bapaume', 17.3, 'piste'],
  ['bapaume', 'arras', 18.9, 'route'], ['corbie', 'peronne', 25.6, 'piste'], ['peronne', 'ham', 21.3, 'chemin'],
  ['ham', 'saintquentin', 19.7, 'piste'], ['bapaume', 'cambrai', 34.4, 'route'], ['saintquentin', 'cambrai', 26.1, 'route'],
  ['amiens', 'doullens', 30.2, 'route'], ['doullens', 'arras', 46.8, 'piste'], ['amiens', 'abbeville', 44.9, 'route'],
  ['amiens', 'montdidier', 35.6, 'piste'], ['montdidier', 'paris', 150.3, 'route'], ['arras', 'lens', 18.4, 'route'],
  ['lens', 'douai', 20.6, 'route'], ['douai', 'cambrai', 27.9, 'route'], ['peronne', 'bapaume', 22.7, 'chemin'],
];
const IDX = Object.fromEntries(LIEUX.map(([id], i) => [id, i]));
const N = LIEUX.map(([id, x, y], i) => ({i, id, x, y, n: id}));
const EDGES = TRONCONS.map(([a, b, km, type]) => ({a: IDX[a], b: IDX[b], km, type, tf: 1}));
const ADJ = N.map(n => EDGES.map((e, k) => [e, k]).filter(([e]) => e.a === n.i || e.b === n.i).map(([, k]) => k));
const evLigne = monde({
  E, N, EDGES, ADJ, S: {armies: [], siege: {}},
  edgeClosed: () => false, legSpeed: (a, type, tf) => VITESSE[type] * tf, SEA_KMD: 55,
  ownerAt: () => E.terre, seaSupplied: () => E.mer, startsOf: () => E.departs,
  hostile: (o, a) => o.side !== a.side, cityHostile: i => E.hostiles.includes(N[i].id),
  ownerN: i => E.proprietaires[N[i].id] || 'esp',
}, [
  ligne('032', 'const CONV_KMD='), corps('017', 'function dijkstra(a,starts){'), corps('032', 'function lineOf(a){'),
]);
const cout = t => t[2] / VITESSE[t[3]];
const lignes_ = [];
function l(nom, e) {
  const entree = {position: [40, 12], departs: [['bapaume', 0.12]], amies: ['amiens', 'paris', 'abbeville'],
    colonies: [], hostiles: [], assiegees: [], ennemis: [], chez_soi: false, par_mer: false, ...e};
  Object.assign(E, {terre: entree.chez_soi ? 'fra' : 'esp', mer: entree.par_mer,
    departs: entree.departs.map(([id, j]) => [IDX[id], j]), hostiles: entree.hostiles,
    proprietaires: Object.fromEntries(entree.amies.map(id => [id, 'fra']))});
  for (const n of N) n.col = entree.colonies.includes(n.id);
  const S = evLigne('S');
  S.siege = Object.fromEntries(entree.assiegees.map(id => [id, {side: 'esp'}]));
  S.armies = entree.ennemis.map(([x, y]) => ({x, y, side: 'esp'}));
  const r = evLigne(`lineOf({side:'fra',x:${entree.position[0]},y:${entree.position[1]}})`);
  const attendu = {etat: {home: 'chez_soi', sea: 'par_mer', line: 'ouverte', cut: 'coupee'}[r.k]};
  if (r.k === 'line') Object.assign(attendu, {depuis: N[r.from].id, km: r.km, chemin: r.path.map(i => N[i].id)});
  lignes_.push({nom, entree, attendu});
}
l('ligne ouverte vers la ville amie la plus proche en jours', {});
l('chez soi : pas de ligne à chercher', {chez_soi: true});
l('ravitaillée par mer', {par_mer: true});
l('ville hostile sur le plus court chemin : coupée, pas de détour', {hostiles: ['corbie']});
l('toutes les routes passent par des villes hostiles', {hostiles: ['corbie', 'montdidier', 'doullens', 'peronne']});
l('ennemi à moins de 8 km d’une étape', {ennemis: [[20, 6]]});
l('ennemi à 8,5 km : la ligne tient', {ennemis: [[14, 11.5]]});
l('ennemi au départ de l’armée', {ennemis: [[45, 15]]});
l('ville amie assiégée : écartée', {assiegees: ['amiens']});
l('colonie : jamais source de ligne', {colonies: ['amiens'], amies: ['amiens', 'abbeville']});
l('seule amie au-delà de 260 km de route', {amies: ['paris'], position: [70, 40], departs: [['douai', 0.4]]});
l('seule amie trop loin à vol d’oiseau', {amies: ['paris'], position: [80, 150], departs: [['montdidier', 0.2]]});
l('seule amie à 186 km de route', {amies: ['paris'], position: [3, -20], departs: [['amiens', 0.3]]});
l('ville amie juste à côté', {amies: ['arras'], departs: [['bapaume', 0.3]]});
l('armée sur un tronçon, deux départs', {departs: [['albert', 0.4], ['bapaume', 0.5]], position: [36, 12]});
l('l’armée est dans une ville amie qui n’est pas chez elle', {amies: ['bapaume', 'amiens'], departs: [['bapaume', 0]]});
l('plus de six villes amies, la septième n’est pas regardée',
  {amies: ['corbie', 'albert', 'peronne', 'arras', 'cambrai', 'doullens', 'amiens'], hostiles: ['bapaume'],
    departs: [['lens', 0]], position: [63, 46],
    ennemis: [[14, 3], [27, 9], [37, -6], [52, 30], [76, 12], [7, 27]]});
l('aucune route vers une amie', {amies: ['paris'], departs: [], position: [40, 12]});
const graphe = {lieux: Object.fromEntries(LIEUX.map(([id, x, y]) => [id, [x, y]])),
  troncons: TRONCONS.map(t => [t[0], t[1], t[2], +cout(t).toFixed(12)])};

// ---------------------------------------------------------------------------
// 2. Apport d'une ligne ouverte (bloc 032, enveloppe de daily)
// ---------------------------------------------------------------------------
const apport = ligne('032', '    aFood(a);const dep=S.dep[N[a.line.from].id]', 3).replace(/\}$/, '');
const evApport = monde({E, N: [{id: 'amiens'}], S: {dep: {}}, aFood: a => a.food, armyFoodMax: a => a.max},
  [`function apport(a,snap){${apport}}`]);
const apports = [];
for (const [regiments, vivres, capacite, stock, pertes] of [[10, 100, 350, null, [0, 0]], [10, 100, 350, 200, [0, 0]],
  [10, 100, 350, 9, [0, 0]], [10, 100, 350, 10, [0, 0]], [10, 345, 350, 200, [0, 0]], [10, 350, 350, 200, [0, 0]],
  [4, 0, 80, null, [1200, 1180.5]], [4, 0, 80, 50, [1500, 1500]], [2, 30, 70, 2, [1200, 1100]], [1, 0, 35, 400, [240, 200]]]) {
  const S = evApport('S');
  S.dep = stock == null ? {} : {amiens: {f: stock}};
  const u = {men: pertes[1]};
  E.a = {food: vivres, max: capacite, line: {from: 0}, units: [u, ...Array.from({length: regiments - 1}, () => ({men: 1000}))]};
  E.snap = new Map([[E.a, new Map([[u, pertes[0]]])]]);
  evApport('apport(E.a,E.snap)');
  apports.push({nom: `${regiments} régiments, ${vivres}/${capacite} vivres, ${stock == null ? 'sans dépôt' : 'dépôt de ' + stock}`,
    entree: {regiments, vivres, capacite, stock, hommes_avant: pertes[0], hommes_apres: pertes[1]},
    attendu: {vivres: E.a.food, stock: stock == null ? null : S.dep.amiens.f, hommes: u.men}});
}

// ---------------------------------------------------------------------------
// 3. Convois de chariots : départ, envoi automatique, durée, livraison (bloc 032)
// ---------------------------------------------------------------------------
const evConvoi = monde({
  E, N: [{i: 0, id: 'amiens', n: 'Amiens', x: 0, y: 0, size: 2}], S: {dep: {}, conv: [], armies: [], siege: {}, uid: 1, day: 0},
  NI: {amiens: 0}, ownerN: () => 'fra', sidesList: () => ['fra', 'esp'], ME: () => 'fra', log: () => {},
  order: () => E.route, armyFoodMax: a => a.max, aFood: a => a.food,
  season: () => E.saison, TERR: {}, terrainAt: () => 'plaine', hostile: () => true,
  legSpeed: () => 0, // remplacé plus bas par celui du bloc 016
}, [
  ligne('002', 'const ROAD={', 8), ligne('002', 'const SEA_KMD='),
  ligne('032', 'const CONV_KMD='), ligne('032', 'const depCap='), ligne('032', 'const depProd='), ligne('032', 'const convsTo='),
  corps('032', 'function sendConvoy(i,a,amt){'), corps('032', 'function depotsDaily(){'), corps('032', 'function moveConvoys(dd){'),
  ligne('016', 'function armySpeed(a)'), corps('016', 'function legSpeed(a,type,tf,x,y){'),
  ligne('032', 'const _legSpeed2=legSpeed;'), ligne('032', 'legSpeed=function(a,type){', 3),
]);
const SC = evConvoi('S');
const departs = [];
for (const [stock, demande, route] of [[200, 120, true], [200, 400, true], [600, 400, true], [60, 120, true], [10, 50, true],
  [9.5, 50, true], [200, 120, false], [0, 0, true]]) {
  SC.dep = {amiens: {f: stock}}; SC.conv = []; E.route = route;
  const c = evConvoi(`sendConvoy(0,{id:7,x:30,y:0,legs:[],dead:false},${demande})`);
  departs.push({nom: `stock ${stock}, demande ${demande}${route ? '' : ', sans route'}`, entree: {stock, demande, route},
    attendu: {charge: c ? c.food : 0, stock: SC.dep.amiens.f}});
}
const auto = [];
for (const [stock, vivres, capacite, distance, enRoute, saison] of [[100, 100, 350, 30, false, 'Printemps'],
  [100, 320, 350, 30, false, 'Printemps'], [100, 311, 350, 30, false, 'Printemps'], [100, 309, 350, 30, false, 'Printemps'],
  [20, 50, 70, 30, false, 'Printemps'], [20, 45, 70, 30, false, 'Printemps'], [27, 0, 350, 30, false, 'Hiver'],
  [26, 0, 350, 30, false, 'Hiver'], [500, 0, 350, 3, false, 'Été'], [500, 0, 350, 30, true, 'Été'], [590, 0, 1400, 30, false, 'Été']]) {
  E.saison = saison; E.route = true;
  SC.dep = {amiens: {f: stock, auto: 7}}; SC.conv = enRoute ? [{to: 7, from: 0, food: 50}] : [];
  SC.armies = [{id: 7, x: distance, y: 0, food: vivres, max: capacite, legs: [], dead: false}];
  const avant = SC.conv.slice();
  evConvoi('depotsDaily()');
  const envoi = SC.conv.find(c => !avant.includes(c));
  auto.push({nom: `${vivres}/${capacite} vivres, stock ${stock} avant production, ${saison.toLowerCase()}, ${distance} km${enRoute ? ', convoi déjà en route' : ''}`,
    entree: {stock_apres_production: evConvoi(`Math.min(depCap(N[0]),${stock}+depProd(N[0]))`), vivres, capacite, distance, en_route: enRoute},
    attendu: {charge: envoi ? envoi.food : 0}});
}
const durees = [];
for (const [saison, legs] of [['Printemps', [['route', 40, 1]]], ['Hiver', [['route', 40, 1]]], ['Automne', [['piste', 30, 1], ['chemin', 12, 1]]],
  ['Été', [['col', 25, 1], ['piste', 10, 0.9]]], ['Hiver', [['chemin', 18, 1], ['via', 60, 1]]], ['Printemps', [['route', 18, 1.2]]]]) {
  E.saison = saison;
  const jours = legs.reduce((s, [type, km, tf]) => s + km / evConvoi(`legSpeed({conv:1,units:[]},'${type}',${tf},0,0)`), 0);
  durees.push({nom: `${saison.toLowerCase()} : ${legs.map(([t, km]) => km + ' km de ' + t).join(', ')}`,
    entree: {saison, troncons: legs.map(([type, km, tf]) => {
      E.saison = saison;
      return [type, km, tf, evConvoi(`legSpeed({conv:1,units:[]},'${type}',${tf},0,0)/CONV_KMD`)];
    })}, attendu: {jours}});
}
const livraisons = [];
for (const [charge, vivres, capacite, stock] of [[120, 100, 350, 50], [250, 200, 350, 50], [250, 200, 350, 795],
  [100, 345, 350, 30], [100, 350, 350, 30], [15, 0, 35, 0]]) {
  SC.dep = {amiens: {f: stock}}; SC.armies = [{id: 7, x: 30, y: 0, food: vivres, max: capacite, side: 'fra', ship: false, dead: false}];
  SC.conv = [{id: 1, side: 'fra', x: 30, y: 0, legs: [], food: charge, to: 7, from: 0}];
  evConvoi('moveConvoys(1)');
  livraisons.push({nom: `${charge} rations pour ${vivres}/${capacite}, dépôt à ${stock}`, entree: {charge, vivres, capacite, stock, capacite_depot: evConvoi('depCap(N[0])')},
    attendu: {vivres: SC.armies[0].food, stock: SC.dep.amiens.f, convoi_fini: SC.conv.length === 0}});
}
const constantes = [{nom: 'constantes du bloc 032', entree: {},
  attendu: evConvoi('({convoi_km_jour:CONV_KMD,convoi_charge:CONV_MAX,ligne_km:LINE_KM,capacite_depot_taille_2:depCap(N[0])})')}];

// ---------------------------------------------------------------------------
// 4. Réseau des relais, lieux isolés, verrous (moteur V190 à V230, controle190.cjs)
// ---------------------------------------------------------------------------
const controle = fs.readFileSync(path.join(RACINE, 'jeu/outils/controle190.cjs'), 'utf8');
const de = controle.indexOf('  const forts=new Set('), a = controle.indexOf('  // La même grille sert aux vivres');
if (de < 0 || a < de) throw Error('Repères absents dans controle190.cjs');
const source = require(path.join(RACINE, 'jeu/outils/controle190.cjs')).source();
const [sitesBruts, , chaines] = JSON.parse('[' + source.slice(source.lastIndexOf(')(') + 2, -1) + ']');
const ctxReseau = vm.createContext({Math, JSON, Map, Set, Number, E, laeaF: () => [0, 0],
  ownerN: i => E.chefs[i] || 'fra', NI: new Proxy({}, {get: (_, id) => id}), S: E});
const reseau = vm.runInContext('(function(lignes,routes){' + controle.slice(de, a) +
  'return {reseau,sites,secondaires,chefs,fortsLocaux};})', ctxReseau)(sitesBruts, chaines);
const relais = [];
function r(nom, occupes, assiegees, chefsPris, sieges, temoins) {
  E.chefs = Object.fromEntries(chefsPris.map(id => [id, 'esp']));
  E.siege = Object.fromEntries(sieges.map(id => [id, {side: 'esp'}]));
  const d = {lieux: Object.fromEntries(reseau.secondaires.map(n => [n.id,
    {pays: occupes.includes(n.id) ? 'esp' : 'fra', attaque: assiegees.includes(n.id) ? 'esp' : ''}]))};
  const res = reseau.reseau(d), fermes = res.cle ? res.cle.split('/') : [];
  const nonVides = cle => Object.fromEntries([...res.infos].filter(([, i]) => i[cle] > 0 || i[cle].length > 0).map(([id, i]) => [id, i[cle]]));
  relais.push({nom, entree: {fermes, temoins}, attendu: {
    relies: [...res.infos.values()].filter(i => i.relie).length,
    isoles: [...res.infos].filter(([id, i]) => !i.relie && !fermes.includes(id)).map(([id]) => id),
    front: [...res.infos].filter(([, i]) => i.front).map(([id]) => id),
    impact: nonVides('impact'), priorite: nonVides('priorite'), rempart: nonVides('rempart'),
    lignes: Object.fromEntries(temoins.map(id => [id, res.infos.get(id).ligne]))}});
}
r('tout est calme', [], [], [], [], ['cherbourg', 'valognes', 'abbeville']);
r('Valognes occupée : Cherbourg isolée (exercice 220)', ['valognes'], [], [], [], ['cherbourg', 'barfleur']);
r('Bretteville occupée (exercice 190)', ['bretteville'], [], [], [], ['caen', 'bretteville']);
r('Caen assiégée, Bayeux occupée', ['bayeux'], ['caen'], [], [], ['saintlo', 'carentan']);
r('Rouen prise et Amiens assiégée', [], [], ['rouen'], ['amiens'], ['abbeville', 'dieppe']);
r('front de Picardie', ['peronne', 'ham', 'doullens'], ['saintquentin', 'corbie'], [], [], ['montdidier', 'abbeville']);
const reseauNormandie = {
  sites: reseau.sites.map(n => [n.id, n.chef ? 'chef' : reseau.fortsLocaux.has(n.id) ? 'fort' : 'lieu']),
  chaines,
};

publier('lignes', {
  ligne_de_ravitaillement: regle(['032-logistique : lineOf', '017-itineraires : dijkstra'], 'code',
    'Ligne d’une armée vers une ville amie. Graphe dans « graphe » du premier cas : tronçons [a, b, km, coût en jours]. ' +
    'Départs : lieux où l’armée entre dans le réseau et jours pour y aller. Ennemis : positions [x, y] d’armées hostiles.',
    lignes_.map((c, i) => i ? c : {...c, graphe})),
  apport_de_la_ligne: regle(['032-logistique : enveloppe de daily'], 'code',
    'Un jour de ligne ouverte : rations prises au dépôt de la ville source (ou demi-ration sans dépôt), puis 40 % des pertes du jour rendues.', apports),
  depart_de_convoi: regle(['032-logistique : sendConvoy'], 'code', 'Charge d’un convoi selon le stock du dépôt et la demande.', departs),
  envoi_automatique: regle(['032-logistique : depotsDaily'], 'code',
    'Convoi parti d’office d’un dépôt vers son armée désignée, après la production du jour.', auto),
  duree_de_convoi: regle(['016-outils : legSpeed', '032-logistique : enveloppe de legSpeed'], 'code',
    'Jours de route d’un convoi : 18 km par jour, corrigés par la route et la boue de la saison.', durees),
  livraison: regle(['032-logistique : moveConvoys'], 'code',
    'Arrivée d’un convoi auprès de son armée : il livre ce qu’elle peut porter, le reste (10 rations et plus) revient au dépôt.', livraisons),
  constantes: regle(['032-logistique'], 'code', 'Constantes lues dans le code d’origine.', constantes),
  relais: regle(['jeu/outils/controle190.cjs : reseau, liaison (V190 à V230)'], 'code',
    'Réseau local de 551 lieux (Normandie, Picardie, Île-de-France) dans lignes-reseau.json. ' +
    'Fermés : lieux occupés, assiégés, chefs-lieux pris ou assiégés. Sources : chefs-lieux ouverts.', relais),
});

// Le réseau des relais est écrit à part, un lieu ou une chaîne par ligne.
const texte = '{\n "sites": [\n' + reseauNormandie.sites.map(s => '  ' + JSON.stringify(s)).join(',\n') +
  '\n ],\n "chaines": [\n' + reseauNormandie.chaines.map(c => '  ' + JSON.stringify(c)).join(',\n') + '\n ]\n}\n';
const fichier = path.join(RACINE, 'jeu/tests/references/lignes-reseau.json');
if (process.argv.includes('--verifier')) {
  if (!fs.existsSync(fichier) || fs.readFileSync(fichier, 'utf8') !== texte) {
    console.error('lignes-reseau : le réseau ne correspond plus à l’ancien jeu.');
    process.exitCode = 1;
  } else console.log('lignes-reseau : identique.');
} else {
  fs.writeFileSync(fichier, texte);
  console.log(`lignes-reseau : ${reseauNormandie.sites.length} lieux, ${reseauNormandie.chaines.length} chaînes.`);
}
