'use strict';
// Références des sièges et du contrôle des provinces. Voir docs/regles/sieges.md.
// 1. Sites secondaires et phases : le moteur V190-V220 (jeu/outils/controle190.cjs) tourne tel quel
//    dans un bac à sable, sur le vrai catalogue de 551 lieux.
// 2. Places (villes de campagne) : blocs 020, 043, 045, 050, 058, 075, 093 ; forts du génie : bloc 123.
const vm = require('node:vm');
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');
const {source} = require('../../jeu/outils/controle190.cjs');

// ---- 1. Le moteur des sites secondaires, avec son entourage simulé ----
const proj = monde({}, [ligne('008b', 'const LAEA='), ligne('008b', '{const r=Math.PI/180;LAEA.sp0'), corps('008b', 'function laeaF(lon,lat){')]);
let own = {}, guerres = new Set();
const S = {siege: {}, armies: [], gold: {}, day: 0};
const ctx = vm.createContext({Math, JSON, console, Object, Array, Number, Map, Set, isFinite,
  laeaF: (lon, lat) => proj(`laeaF(${lon},${lat})`), ownerN: id => own[id], NI: new Proxy({}, {get: (t, k) => k}), S,
  atWar: (a, b) => guerres.has([a, b].sort().join('/')), isMajor: () => true, sideName: s => s,
  ME: () => 'fra', armyFoodMax: () => 100, window: {}});
vm.runInContext(source(), ctx, {filename: 'controle190.cjs'});
const C = ctx.window.controle190, SITE = new Map(C.secondaires.map(n => [n.id, n]));

function remettre({chefs = 'fra', guerre = [], or = 100} = {}) {
  own = {};
  if (chefs !== 'fra') for (const [id] of Object.entries(ctx.window.controle190.etat().lieux)) if (!SITE.has(id)) own[id] = chefs;
  guerres = new Set(guerre.map(p => [...p].sort().join('/')));
  S.siege = {}; S.armies = []; S.gold = {fra: or, ang: or, esp: or}; S.day = 0;
  delete S.controle190;
}
const lieu = id => { C.etat(); return S.controle190.lieux[id]; };
const genre = n => n.chef ? 'chef' : n.fort ? 'fort' : n.pont ? 'pont' : 'autre';
const armee = (side, id, hommes, plus = {}) => {
  const n = SITE.get(id);
  S.armies.push({id: S.armies.length + 1, side, x: n.x, y: n.y, legs: [], units: [{t: 'piquiers', men: hommes}], ...plus});
};

// 1a. Poids, garnison et durée selon le genre, le niveau, la réserve et l'isolement.
const sites = [];
for (const [id, niveau, renfort, isole] of [['caen', 1, false, false], ['caen', 2, false, false], ['caen', 3, false, false],
  ['caen', 1, true, false], ['caen', 3, true, false], ['caen', 1, false, true], ['caen', 2, true, true],
  ['pontarche', 0, false, false], ['pontarche', 0, false, true], ['valognes', 0, false, false], ['barfleur', 0, false, true]]) {
  remettre({chefs: isole ? 'ang' : 'fra'});
  Object.assign(lieu(id), {niveau, renfort});
  const e = C.etat().lieux[id], n = SITE.get(id);
  sites.push({nom: `${id} (${genre(n)}${niveau ? ' niveau ' + niveau : ''}${renfort ? ', réserve' : ''}${isole ? ', isolé' : ''})`,
    entree: {genre: genre(n), niveau, reserve: renfort, isole: !e.relie},
    attendu: {poids: n.poids, garnison: e.garnison, duree: e.duree, cout: e.cout}});
}

// 1b. Améliorer, mettre ou retirer une réserve (ordres du joueur).
const travaux = [];
for (const [nom, prep, req] of [
  ['Niveau I vers II', l => {}, {action: 'ameliorer'}],
  ['Niveau II vers III', l => { l.niveau = 2; }, {action: 'ameliorer'}],
  ['Niveau III, rien à faire', l => { l.niveau = 3; }, {action: 'ameliorer'}],
  ['Pas assez d’or pour le niveau II', l => { S.gold.fra = 39; }, {action: 'ameliorer'}],
  ['Place assiégée', l => { l.attaque = 'ang'; }, {action: 'ameliorer'}],
  ['Place occupée', l => { l.pays = 'ang'; }, {action: 'renforcer'}],
  ['Réserve', l => {}, {action: 'renforcer'}],
  ['Réserve sans or', l => { S.gold.fra = 9; }, {action: 'renforcer'}],
  ['Réserve déjà là', l => { l.renfort = true; }, {action: 'renforcer'}],
  ['Quatrième réserve', l => { for (const k of ['cherbourg', 'saintlo', 'bayeux']) lieu(k).renfort = true; }, {action: 'renforcer'}],
  ['Retirer la réserve', l => { l.renfort = true; }, {action: 'retirer'}],
  ['Retirer sans réserve', l => {}, {action: 'retirer'}],
  ['Passage, pas une place', null, {action: 'renforcer', id: 'pontarche'}],
]) {
  remettre({guerre: [['ang', 'fra']]});
  const id = req.id || 'caen', l = lieu(id), n = SITE.get(id);
  if (prep) prep(l);
  const avant = {niveau: l.niveau, reserve: l.renfort, pays: l.pays, assiege: !!l.attaque, or: S.gold.fra,
    reserves: C.secondaires.filter(s => S.controle190.lieux[s.id].pays === 'fra' && S.controle190.lieux[s.id].renfort).length};
  const msg = C.action({id, action: req.action}), apres = lieu(id);
  travaux.push({nom, entree: {action: req.action, genre: genre(n), ...avant},
    attendu: {accepte: S.gold.fra !== avant.or || apres.niveau !== avant.niveau || apres.renfort !== avant.reserve,
      niveau: apres.niveau, reserve: apres.renfort, or: S.gold.fra, message: msg}});
}

// 1c. Un jour de pression sur un site : investissement, progression, recul, prise.
const unJour = [];
const regarder = (id) => { const e = C.etat().lieux[id]; return {appui: e.appui, relie: e.relie}; };
for (const [nom, id, prep] of [
  ['Fort de Caen, 100 Anglais : trop peu', 'caen', () => armee('ang', 'caen', 100)],
  ['Fort de Caen, 300 Anglais : investi', 'caen', () => armee('ang', 'caen', 300)],
  ['Fort de Caen, 200 Anglais : appui du fort voisin', 'caen', () => armee('ang', 'caen', 200)],
  ['Fort de Caen au jour 7 : tombe', 'caen', () => { armee('ang', 'caen', 300); Object.assign(lieu('caen'), {attaque: 'ang', jours: 7, coupe: false}); }],
  ['Fort de Caen au jour 6 : tient encore', 'caen', () => { armee('ang', 'caen', 300); Object.assign(lieu('caen'), {attaque: 'ang', jours: 6, coupe: false}); }],
  ['Fort isolé au jour 5 : tombe', 'caen', () => { armee('ang', 'caen', 300); Object.assign(lieu('caen'), {attaque: 'ang', jours: 5, coupe: true}); }],
  ['Fort avec réserve, 400 Anglais', 'caen', () => { armee('ang', 'caen', 400); lieu('caen').renfort = true; }],
  ['Fort avec réserve, 401 Anglais', 'caen', () => { armee('ang', 'caen', 401); lieu('caen').renfort = true; }],
  ['Fort niveau III, 1 000 Anglais', 'caen', () => { armee('ang', 'caen', 1000); lieu('caen').niveau = 3; }],
  ['Défenseurs français sur place', 'caen', () => { armee('ang', 'caen', 1000); armee('fra', 'caen', 900); }],
  ['Défenseurs et appui d’une armée amie', 'caen', () => { armee('ang', 'caen', 1300); armee('fra', 'caen', 1100); }],
  ['Village appuyé par une armée amie voisine', 'valognes', () => { armee('ang', 'valognes', 45); armee('fra', 'brix', 3500, {legs: [{x: 0, y: 0}]}); }],
  ['Siège qui faiblit : −2 jours', 'caen', () => { armee('ang', 'caen', 100); Object.assign(lieu('caen'), {attaque: 'ang', jours: 5, coupe: false}); }],
  ['Siège qui faiblit : levé', 'caen', () => { armee('ang', 'caen', 100); Object.assign(lieu('caen'), {attaque: 'ang', jours: 2, coupe: false}); }],
  ['Armée en marche : ne compte pas', 'caen', () => armee('ang', 'caen', 3000, {legs: [{x: 0, y: 0}]})],
  ['Paix avec l’Angleterre : rien', 'caen', () => { armee('ang', 'caen', 3000); guerres.clear(); }],
  ['Passage, 60 Anglais', 'pontarche', () => armee('ang', 'pontarche', 60)],
  ['Passage au jour 1 : tombe', 'pontarche', () => { armee('ang', 'pontarche', 60); Object.assign(lieu('pontarche'), {attaque: 'ang', jours: 1}); }],
  ['Village, 21 Anglais', 'valognes', () => armee('ang', 'valognes', 21)],
  ['Village, 20 Anglais', 'valognes', () => armee('ang', 'valognes', 20)],
  ['Village tenu par l’Angleterre, 30 Français', 'valognes', () => { armee('fra', 'valognes', 30); lieu('valognes').pays = 'ang'; }],
  ['Village anglais libéré au jour 1', 'valognes', () => { armee('fra', 'valognes', 30); Object.assign(lieu('valognes'), {pays: 'ang', attaque: 'fra', jours: 1}); }],
  ['Espagnols contre un village anglais, l’Espagne en paix avec la France', 'valognes', () => { armee('esp', 'valognes', 500); lieu('valognes').pays = 'ang'; guerres.add('ang/esp'); }],
  ['Espagnols et Anglais ensemble contre la France', 'valognes', () => { armee('esp', 'valognes', 15); armee('ang', 'valognes', 10); guerres.add('esp/fra'); }],
  ['Deux ennemis, le plus fort l’emporte', 'valognes', () => { armee('esp', 'valognes', 30); armee('ang', 'valognes', 25); guerres.add('esp/fra'); }],
]) {
  remettre({guerre: [['ang', 'fra']]});
  prep();
  const l = lieu(id), n = SITE.get(id), vu = regarder(id);
  const forces = {};
  for (const a of S.armies) if (!a.legs.length) forces[a.side] = (forces[a.side] || 0) + a.units[0].men;
  const entree = {genre: genre(n), niveau: l.niveau, reserve: l.renfort, pays: l.pays, attaque: l.attaque, jours: l.jours,
    coupe: !!l.coupe, forces, guerres: [...guerres].map(g => g.split('/')), appui: vu.appui, relie: vu.relie};
  C.jour();
  const r = S.controle190.lieux[id];
  unJour.push({nom, entree, attendu: {pays: r.pays, attaque: r.attaque, jours: r.jours, niveau: r.niveau, reserve: r.renfort, coupe: !!r.coupe}});
}

// 1d. Durée complète d'une prise, jour après jour.
const prises = [];
for (const [nom, id, hommes, prep] of [['Fort niveau I', 'caen', 400], ['Fort niveau II', 'caen', 600, () => { lieu('caen').niveau = 2; }],
  ['Fort niveau III avec réserve', 'caen', 900, () => Object.assign(lieu('caen'), {niveau: 3, renfort: true})],
  ['Fort isolé', 'caen', 400, 'isole'], ['Passage', 'pontarche', 100], ['Village', 'valognes', 100]]) {
  remettre({guerre: [['ang', 'fra']], chefs: prep === 'isole' ? 'ang' : 'fra'});
  if (typeof prep === 'function') prep();
  armee('ang', id, hommes);
  const l0 = lieu(id), vu = regarder(id), entree = {genre: genre(SITE.get(id)), hommes, niveau: l0.niveau, reserve: l0.renfort, appui: vu.appui, relie: vu.relie};
  let jours = 0;
  while (lieu(id).pays === 'fra' && jours < 60) { C.jour(); jours++; }
  prises.push({nom, entree, attendu: {jours, pays: lieu(id).pays}});
}

// 1e. La paix rend les sites occupés et lève les investissements sans guerre.
const paix = [];
for (const [nom, prep, guerre, id = 'valognes'] of [
  ['Village anglais, paix signée', l => { l.pays = 'ang'; }, []],
  ['Village anglais, guerre en cours', l => { l.pays = 'ang'; }, [['ang', 'fra']]],
  ['Investissement espagnol sans guerre', l => Object.assign(l, {attaque: 'esp', jours: 3}), [['ang', 'fra']]],
  ['Fort anglais niveau II rendu', l => Object.assign(l, {pays: 'ang', niveau: 2}), [], 'caen'],
  ['Fort anglais assiégé par la France, paix signée', l => Object.assign(l, {pays: 'ang', attaque: 'fra', jours: 4}), [], 'caen'],
]) {
  remettre({guerre});
  const l = lieu(id);
  prep(l);
  const entree = {pays: l.pays, attaque: l.attaque, jours: l.jours, niveau: l.niveau, guerres: guerre};
  const r = lieu(id);
  paix.push({nom, entree, attendu: {pays: r.pays, attaque: r.attaque, jours: r.jours, niveau: r.niveau}});
}

// 1f. Phase d'une province : sûre, contestée, occupée, conquise.
const phases = [];
const PROV = n => C.secondaires.filter(s => s.province === n).map(s => s.id);
// Les deux forts et cinq villages : 13 points sur 17 (76 %).
const SAUF4 = () => [...PROV('Cotentin').filter(k => SITE.get(k).fort), ...PROV('Cotentin').filter(k => !SITE.get(k).fort).slice(0, 5)];
for (const [nom, province, prep] of [
  ['Cotentin français', 'Cotentin', () => {}],
  ['Cotentin, un village assiégé', 'Cotentin', () => { Object.assign(lieu('valognes'), {attaque: 'ang', jours: 1}); }],
  ['Cotentin, un village anglais', 'Cotentin', () => { lieu('valognes').pays = 'ang'; }],
  ['Cotentin, deux forts et un village anglais', 'Cotentin', () => { for (const k of ['cherbourg', 'saintlo', 'valognes']) lieu(k).pays = 'ang'; }],
  ['Cotentin, neuf villages anglais', 'Cotentin', () => { for (const k of PROV('Cotentin').filter(k => !SITE.get(k).fort)) lieu(k).pays = 'ang'; }],
  ['Cotentin anglais sauf quatre villages', 'Cotentin', () => { for (const k of SAUF4()) lieu(k).pays = 'ang'; }],
  ['Même chose avec un siège', 'Cotentin', () => { for (const k of SAUF4()) lieu(k).pays = 'ang'; Object.assign(lieu('granville'), {attaque: 'ang', jours: 1}); }],
  ['Même chose, mais Saint-Lô française', 'Cotentin', () => { for (const k of SAUF4()) lieu(k).pays = 'ang'; lieu('saintlo').pays = 'fra'; lieu('granville').pays = 'ang'; }],
  ['Cotentin partagé entre trois', 'Cotentin', () => { for (const k of ['cherbourg', 'valognes', 'barfleur']) lieu(k).pays = 'ang'; for (const k of ['saintlo', 'marigny', 'granville']) lieu(k).pays = 'esp'; }],
  ['Pays d’Auge, villages anglais, ville de campagne française', 'Pays d’Auge', () => { for (const k of PROV('Pays d’Auge')) lieu(k).pays = 'ang'; }],
  ['Pays d’Auge, tout anglais', 'Pays d’Auge', () => { for (const k of PROV('Pays d’Auge')) lieu(k).pays = 'ang'; own.honfleur = 'ang'; }],
  ['Pays d’Auge, ville de campagne assiégée', 'Pays d’Auge', () => { S.siege.honfleur = {side: 'ang', d: 2, need: 15}; }],
]) {
  remettre({guerre: [['ang', 'fra']]});
  prep();
  const e = C.etat(), p = e.provinces[province];
  const liste = Object.entries(e.lieux).filter(([id]) => (SITE.get(id) || {province: id === 'honfleur' ? 'Pays d’Auge' : ''}).province === province)
    .map(([id, l]) => ({id, poids: SITE.has(id) ? SITE.get(id).poids : 6, pays: l.pays, place: !SITE.has(id) || SITE.get(id).fort, siege: !!l.attaque}));
  phases.push({nom, entree: {souverain: 'fra', sites: liste}, attendu: {phase: p.phase, surcout: p.surcout, pays: p.pays, part: p.part, conteste: p.conteste}});
}

// ---- 2. Les places : quatre choix, travaux, sort de la ville ----
const ev = monde({S: {day: 0, siege: {}}, hasTr: (g, t) => g === t, genOf: a => a.trait, genIng: a => !!a.ing, N: [], MONDE: true}, [
  ligne('043', 'const WALLS='), ligne('050', 'const LOOT='), ligne('093', 'const BRECHE_J='), ligne('093', 'const SIEGE_CAN='), ligne('045', 'const CV_D='), ligne('045', 'const lineDays='),
  ligne('075', 'const genDays='), corps('058', 'const ENG={'), ligne('075', 'const ENG_M='),
  // l'échelle du bloc 075 et les libellés de 1607
  ligne('075', '{const K0='), ligne('075', '  ENG.lad='),
  corps('123', 'const FK={'), ligne('123', 'const FK_ORD='), corps('123', 'function ftCost(a,k,up){'),
]);
const BESOIN = [5, 15, 30, 60]; // bloc 020 : need=[5,15,30,60][taille]
const PERTES = [.05, .08, .12, .18]; // bloc 043 : assaut d'une place vide
const armeeDe = (regiments, plus = {}) => ({units: Array.from({length: regiments}, () => ({})), ...plus});

// 2a. Un jour d'attente devant une place (formule : couches 020, 043, 050, 058, dans l'ordre de l'ancien jeu).
function jourPlace(sg, {port = false, blocus = false, gel = false, contrevallation = false, batteries = false, garnison = 0, canons = 0}) {
  const r = {jours: sg.jours, tombe: false, garnison};
  if (!gel) {
    r.garnison *= .99; // 043 : les vivres s'épuisent
    const avant = r.jours;
    r.jours += port && !blocus ? .5 : 1; // 020 et 043
    if (r.jours >= sg.besoin) r.tombe = true;
    else if (contrevallation) { r.jours += (r.jours - avant) * .25; if (r.jours >= sg.besoin) r.tombe = true; } // 050
  }
  if (!r.tombe && batteries) { r.jours = Math.min(sg.besoin, r.jours + .15); r.garnison *= .995; } // 058
  // 093 : canons de siège (g = batteries pondérées), après les machines ; brèche au bout de BRECHE_J jours de feu
  r.bombardement = sg.bombardement || 0; r.breche = !!sg.breche;
  if (!r.tombe && canons >= .2) {
    r.jours = Math.min(sg.besoin, r.jours + Math.min(1, .2 * canons));
    r.garnison *= 1 - Math.min(.006, .0015 * canons);
    if (!r.breche) { r.bombardement += canons;
      if (r.bombardement >= ev('BRECHE_J')[sg.taille]) { r.breche = true; r.bombardement = 0; r.jours = Math.min(sg.besoin, r.jours + sg.besoin * .15); } }
  }
  return r;
}
const attente = [];
for (const [nom, sg, o] of [
  ['Bourgade, premier jour', {jours: 0, besoin: 5}, {}],
  ['Bourgade, dernier jour', {jours: 4, besoin: 5}, {}],
  ['Port ravitaillé par mer', {jours: 3, besoin: 15}, {port: true}],
  ['Port bloqué', {jours: 3, besoin: 15}, {port: true, blocus: true}],
  ['Garnison trop forte : gel', {jours: 3, besoin: 15}, {gel: true, garnison: 2000}],
  ['Garnison enfermée', {jours: 3, besoin: 15}, {garnison: 2000}],
  ['Contrevallation', {jours: 3, besoin: 30}, {contrevallation: true}],
  ['Contrevallation et port', {jours: 3, besoin: 30}, {contrevallation: true, port: true}],
  ['Contrevallation qui achève', {jours: 28.8, besoin: 30}, {contrevallation: true}],
  ['Batteries', {jours: 3, besoin: 30}, {batteries: true, garnison: 2000}],
  ['Batteries et gel', {jours: 3, besoin: 30}, {batteries: true, gel: true, garnison: 2000}],
  ['Tout ensemble', {jours: 10, besoin: 60}, {contrevallation: true, batteries: true, port: true, garnison: 4000}],
  ['Canons trop faibles', {jours: 3, besoin: 30, taille: 2}, {canons: .19, garnison: 2000}],
  ['Deux batteries lourdes', {jours: 3, besoin: 30, taille: 2, bombardement: 4}, {canons: 2, garnison: 2000}],
  ['Six batteries : brèche', {jours: 3, besoin: 30, taille: 2, bombardement: 5}, {canons: 6, garnison: 2000}],
  ['Canons, brèche déjà ouverte', {jours: 3, besoin: 30, taille: 2, bombardement: 0, breche: true}, {canons: 6, garnison: 2000}],
  ['Canons et gel', {jours: 3, besoin: 15, taille: 1, bombardement: 5.5}, {canons: 1, gel: true, garnison: 2000}],
  ['Canons au bout du siège', {jours: 14.9, besoin: 15, taille: 1}, {canons: 3, batteries: true, garnison: 900}],
]) attente.push({nom, entree: {...sg, ...o}, attendu: jourPlace(sg, o)});
const gel = [];
for (const [pg, pb] of [[100, 100], [120, 100], [121, 100], [0, 50], [500, 400]])
  gel.push({nom: `garnison ${pg}, assiégeants ${pb}`, entree: {garnison: pg, assiegeants: pb}, attendu: pg > 0 && pg > pb * 1.2}); // 043

// 2b. L'assaut : les murs comptent au carré sur la chance de l'assaillant (formule : 043, 050, 058, 075, 093).
const borne = p => Math.min(.999, Math.max(.001, p));
function assaut(p, {taille, breche = false, echelles = false, gabions = false, approches = false, canons = 0, contreMur = false}) {
  p = borne(p); const W = ev('WALLS')[taille] * (breche ? .7 : 1); let r = p / (1 - p) / (W * W); p = r / (1 + r); // 043
  p = borne(p); r = Math.sqrt(p / (1 - p)); p = r * r / (r * r + 1); // 050
  let m = 1; if (gabions) m *= ev('ENG.rams.w'); if (approches && taille >= 1) m *= ev('ENG.tow.w'); if (echelles) m *= ev('ENG.lad.w');
  if (canons > 0) m *= Math.max(.7, 1 - .12 * canons); // 093
  if (m < 1) { const q = borne(p); r = q / (1 - q) / (m * m); p = r / (1 + r); } // 058
  if (contreMur) { const q = borne(p); r = q / (1 - q) / (1.2 * 1.2); p = r / (1 + r); } // 075
  return p;
}
const assauts = [];
for (const [nom, p, o] of [
  ['Bourgade, égalité', .5, {taille: 0}], ['Ville, égalité', .5, {taille: 1}], ['Grande ville, égalité', .5, {taille: 2}],
  ['Capitale, égalité', .5, {taille: 3}], ['Capitale, très supérieur', .95, {taille: 3}], ['Ville, brèche', .5, {taille: 1, breche: true}],
  ['Ville, échelles', .5, {taille: 1, echelles: true}], ['Ville, gabions et approches', .5, {taille: 1, gabions: true, approches: true}],
  ['Bourgade, approches sans effet', .5, {taille: 0, approches: true}], ['Grande ville, trois canons', .6, {taille: 2, canons: 3}],
  ['Grande ville, cinq canons (plancher)', .6, {taille: 2, canons: 5}], ['Ville, contre-mur', .5, {taille: 1, contreMur: true}],
  ['Tout, brèche et contre-mur', .7, {taille: 2, breche: true, echelles: true, gabions: true, approches: true, canons: 2, contreMur: true}],
  ['Chance nulle', 0, {taille: 1}], ['Chance certaine', 1, {taille: 0}],
]) assauts.push({nom, entree: {chance: p, ...o}, attendu: assaut(p, o)});
const assautsVides = [];
for (const t of [0, 1, 2, 3]) for (const tirage of [0, .5, .999])
  assautsVides.push({nom: `taille ${t}, tirage ${tirage}`, entree: {taille: t, tirage}, attendu: PERTES[t] * (.7 + tirage * .6)});

// 2c. Travaux : lignes, machines, mine (durées en jours).
const durees = [];
for (const [nom, k, regiments, plus] of [
  ['Contrevallation, grande armée', 'CV_D', 8, {}], ['Contrevallation, petite armée', 'CV_D', 4, {}],
  ['Circonvallation, général poliorcète', 'CC_D', 8, {trait: 'polio'}], ['Circonvallation, petite armée', 'CC_D', 5, {}]])
  durees.push({nom, entree: {travaux: k === 'CV_D' ? 'contrevallation' : 'circonvallation', regiments, poliorcete: !!plus.trait},
    attendu: ev(`lineDays(${JSON.stringify(armeeDe(regiments, plus))},${k})`)});
for (const t of [0, 1, 2, 3]) for (const [regiments, plus] of [[8, {}], [3, {trait: 'polio'}]])
  durees.push({nom: `mine, taille ${t}, ${regiments} régiments`, entree: {travaux: 'mine', taille: t, regiments, poliorcete: !!plus.trait},
    attendu: ev(`lineDays(${JSON.stringify(armeeDe(regiments, plus))},MINE_D[${t}])`)});
for (const k of ['lad', 'rams', 'tow', 'cat']) for (const [regiments, plus] of [[8, {}], [3, {}], [8, {ing: true, trait: 'polio'}]])
  durees.push({nom: `machine ${k}, ${regiments} régiments${plus.ing ? ', ingénieur poliorcète' : ''}`,
    entree: {travaux: k, regiments, poliorcete: !!plus.trait, ingenieur: !!plus.ing},
    attendu: {jours: ev(`(a=>genDays(a,lineDays(a,ENG.${k}.d)))(${JSON.stringify(armeeDe(regiments, plus))})`), materiel: ev(`ENG_M.${k}`)}});

// Mine (formule, bloc 050 et contre-mine du bloc 075) : tirage de la contre-mine prête, puis tirage des assiégés.
function mine(sg, {contreMine = false, garnison = false, tirage1 = 1, tirage2 = 1}) {
  if (contreMine && tirage1 < .75) return {issue: 'effondree', jours: sg.jours, breche: false};
  if (garnison && tirage2 < .3) return {issue: 'contre_minee', jours: sg.jours, breche: false};
  return {issue: 'breche', jours: sg.jours + sg.besoin * .25, breche: true};
}
const mines = [];
for (const [nom, o] of [['Mine sans garnison', {}], ['Mine, garnison qui contre-mine', {garnison: true, tirage2: .2}],
  ['Mine, garnison qui ne trouve rien', {garnison: true, tirage2: .3}], ['Contre-mine prête qui trouve la galerie', {contreMine: true, garnison: true, tirage1: .5}],
  ['Contre-mine prête qui ne trouve rien', {contreMine: true, garnison: true, tirage1: .8, tirage2: .9}]])
  mines.push({nom, entree: {jours: 6, besoin: 30, ...o}, attendu: mine({jours: 6, besoin: 30}, o)});

// 2d. Sort de la ville : reddition négociée (formule du bloc 050), butin du pillage.
function negociation({dedans = false, jours, besoin, ecrasant = false, port = false, blocus = false, breche = false, contrevallation = false}) {
  const f = jours / besoin;
  const p = dedans ? .45 + .45 * f : .12 + .6 * f + (ecrasant ? .15 : 0) - (port && !blocus ? .2 : 0) + (breche ? .15 : 0) + (contrevallation ? .08 : 0);
  return Math.max(.05, Math.min(.95, p));
}
const negociations = [];
for (const [nom, o] of [['Au premier jour', {jours: 0, besoin: 15}], ['À mi-siège', {jours: 7.5, besoin: 15}],
  ['À mi-siège, assiégeants trois fois plus forts', {jours: 7.5, besoin: 15, ecrasant: true}], ['Port ravitaillé', {jours: 1, besoin: 30, port: true}],
  ['Port bloqué, brèche et lignes', {jours: 20, besoin: 30, port: true, blocus: true, breche: true, contrevallation: true}],
  ['Presque au bout, tout', {jours: 29, besoin: 30, ecrasant: true, breche: true, contrevallation: true}],
  ['La garnison demande à partir, premier jour', {dedans: true, jours: 0, besoin: 30}], ['La garnison demande à partir, au bout', {dedans: true, jours: 30, besoin: 30}]])
  negociations.push({nom, entree: o, attendu: negociation(o)});
const butins = [0, 1, 2, 3].map(t => ({nom: `taille ${t}`, entree: {taille: t}, attendu: {or: ev('LOOT')[t], moral: 8}}));
const besoins = [];
for (const t of [0, 1, 2, 3]) for (const rat of [false, true])
  besoins.push({nom: `taille ${t}${rat ? ', vivres rationnés' : ''}`, entree: {taille: t, rationne: rat},
    attendu: rat ? Math.round(BESOIN[t] * 1.3) : BESOIN[t]}); // 058 : rationGar

// ---- 3. Forts du génie, rangés dans les trois niveaux de la V210 ----
const fortsGenie = [];
for (const k of ev('FK_ORD')) fortsGenie.push({nom: k, entree: {niveau: ev('FK_ORD').indexOf(k) + 1},
  attendu: {jours: ev(`FK.${k}.d`), materiel: ev(`FK.${k}.m`), or: ev(`FK.${k}.or`), defense: ev(`FK.${k}.def`)}});
for (const [k, up] of [['palissade', 'blockhaus'], ['bastion', 'palissade']]) for (const regiments of [8, 3])
  fortsGenie.push({nom: `${up} élevé en ${k}, ${regiments} régiments`, entree: {niveau: ev('FK_ORD').indexOf(k) + 1, depuis: ev('FK_ORD').indexOf(up) + 1, regiments},
    attendu: ev(`(c=>({jours:c.d,materiel:c.m,or:c.or}))(ftCost(${JSON.stringify(armeeDe(regiments))},${JSON.stringify(k)},{k:${JSON.stringify(up)}}))`)});

publier('sieges', {
  sites: regle(['controle190.cjs : garnison, duree, cout', 'royaume210 : niveaux I à III'], 'code',
    'genre : fort, pont ou autre ; niveau 0 à 3 ; reserve = 100 hommes ; isole = place du souverain sans ligne vers une ville de campagne', sites),
  travaux_de_place: regle(['controle190.cjs : action'], 'code', 'or du souverain avant l’ordre ; reserves = réserves déjà posées par ce pays', travaux),
  jour_de_site: regle(['controle190.cjs : jour, garnison, soutien'], 'code',
    'forces : hommes à l’arrêt à moins de 4 km, par pays ; appui = soutien du fort (50 si le fort voisin est relié, +10 par point d’influence amie) ; souverain fra', unJour),
  prise_de_site: regle(['controle190.cjs : jour'], 'code', 'nombre de jours de présence anglaise avant la prise, guerre déclarée', prises),
  paix: regle(['controle190.cjs : donnees'], 'code', 'un village (Valognes) ou un fort (Caen) de France', paix),
  phase_de_province: regle(['controle190.cjs : phases, etat'], 'code',
    'place = ville de campagne ou fort ; part en % arrondi du premier pays par poids, égalité départagée par ordre alphabétique', phases),
  besoin_de_place: regle(['020 : arrive', '058 : rationGar'], 'formule', 'jours de siège pour une place de taille 0 à 3', besoins),
  jour_de_place: regle(['020 : daily', '043 : daily', '050 : daily', '058 : batteries'], 'formule',
    'jours = avance du siège ; garnison = hommes enfermés ; gel = garnison plus forte que les assiégeants', attente),
  gel_de_place: regle(['043 : daily'], 'formule', 'puissances de combat de la garnison et des assiégeants', gel),
  assaut: regle(['043 : odds', '050 : odds', '058 : odds', '075 : contre-mur', '093 : canons'], 'formule',
    'chance = chance de l’assaillant en rase campagne ; rend la chance devant les murs', assauts),
  assaut_sans_garnison: regle(['043 : assault'], 'formule', 'part des hommes perdus ; tirage dans [0, 1[', assautsVides),
  duree_des_travaux: regle(['045 : lineDays', '050 : MINE_D', '058 : ENG', '075 : genDays, ENG_M, échelles'], 'code',
    'jours de chantier selon le nombre de régiments, un général poliorcète, un ingénieur', durees),
  mine: regle(['050 : daily', '075 : contre-mine'], 'formule', 'tirage1 : contre-mine prête ; tirage2 : garnison', mines),
  negociation: regle(['050 : negotiate'], 'formule', 'chance que la reddition soit acceptée', negociations),
  butin: regle(['050 : LOOT'], 'code', 'or pris au pillage et moral gagné par les armées voisines', butins),
  forts_du_genie: regle(['123 : FK, ftCost'], 'code', 'construction par une armée : jours, matériel, or, défense en bataille', fortsGenie),
});
