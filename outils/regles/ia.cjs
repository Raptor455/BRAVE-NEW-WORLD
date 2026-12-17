'use strict';
// Références de l'IA : couronnes (bloc 161, objectifs, guerres limitées, paix)
// et missions des généraux (missions200.cjs, V200). Voir docs/regles/ia.md.
const fs = require('node:fs'), path = require('node:path'), {execFileSync} = require('node:child_process');
const {ligne, corps, monde, publier, regle, copie} = require('./ancien.cjs');

// Tirages fixes : les mondes de test sont tirés au sort, mais toujours les mêmes.
let graine = 1607;
function alea() {
  graine = (graine + 0x6D2B79F5) | 0;
  let t = Math.imul(graine ^ (graine >>> 15), 1 | graine);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const entier = (a, b) => a + Math.floor(alea() * (b - a + 1));
const parmi = L => L[Math.floor(alea() * L.length)];
const arrondi = x => Math.round(x * 10) / 10;

// ---- L'entourage : une « vue » du monde, la même que celle que reçoit Godot ----
// vue = {jour, difficulte, humains, puissances, villes:[{id,x,y,taille,maitre,port}],
//        capitales:{p:id}, relations:{'a|b':'guerre'|'allie'}, depuis:{'a|b':jours},
//        forces:{p:n}, armees:[{id,puissance,x,y,force,campagne,morte}], or:{p:n}, crises:{p:n}}
const W = {vue: null, tirages: [], decisions: [], journal: []};
const N = [], NI = {}, S = {};
const relKey = (a, b) => a < b ? a + '|' + b : b + '|' + a;
const relOf = (a, b) => W.vue.relations?.[relKey(a, b)] || 'paix';
const atWar = (a, b) => relOf(a, b) === 'guerre';
const hasard = Object.create(Math);
hasard.random = () => { if (!W.tirages.length) throw Error('Tirage manquant'); return W.tirages.shift(); };
const entourage = {
  Math: hasard, N, NI, S,
  isMajor: () => true, isHuman: s => W.vue.humains.includes(s), ME: () => W.vue.humains[0] || 'fra',
  sideName: s => s, log: t => W.journal.push(t), bnwOn: () => true,
  capOf: s => { const id = W.vue.capitales?.[s]; return id != null && NI[id] != null ? NI[id] : null; },
  strength: a => a.f, atWar, relOf,
  relSince: (a, b) => W.vue.depuis?.[relKey(a, b)] ?? 0,
  sidesList: () => W.vue.puissances, pwOthers: s => W.vue.puissances.filter(o => o !== s),
  pwForce: s => W.vue.forces[s] || 0,
  foesOf: s => W.vue.puissances.filter(o => o !== s && atWar(s, o)),
  aiSides: () => W.seul ? [W.seul] : W.vue.puissances.filter(s => !W.vue.humains.includes(s)),
  pwSet: (a, b, v) => W.decisions.push([a, b, v]),
  pwAccepts: () => false,
  cours23: {souvenir: () => {}, prudent: () => W.prudent, chance: () => W.chance},
};
function charger(vue) {
  W.vue = vue; W.journal = []; W.decisions = [];
  N.length = 0; for (const k in NI) delete NI[k];
  vue.villes.forEach((v, i) => { N.push({i, id: v.id, x: v.x, y: v.y, size: v.taille, port: !!v.port, anch: !!v.port}); NI[v.id] = i; });
  for (const k in S) delete S[k];
  Object.assign(S, {day: vue.jour, diff: vue.difficulte, own: {}, ia: {}, fleets: [], pwOff: [], gold: vue.or || {},
    marches22: {pays: Object.fromEntries(Object.entries(vue.crises || {}).map(([p, c]) => [p, {crises: c}]))},
    armies: (vue.armees || []).map(a => ({id: a.id, side: a.puissance, x: a.x, y: a.y, f: a.force,
      dead: !!a.morte, g: !a.campagne, units: [1]}))});
  for (const v of vue.villes) if (v.maitre) S.own[v.id] = v.maitre;
}
const R161 = [
  ligne('016', 'const ownerN='), ligne('016', 'const relKey='),
  corps('161', 'const IA_REV={'), ligne('161', 'const IA_DIF='), ligne('161', 'const IA_TREVE='),
  ligne('161', 'const iaOn='), ligne('161', 'function iaState(){'), ligne('161', 'const iaJour='),
  ligne('161', 'const iaAn='), ligne('161', 'const iaVilles='), ligne('161', 'const iaTient='),
  ligne('161', 'const iaNoms='), ligne('161', 'const iaCamp='),
  corps('161', 'function iaFrontiere('), ligne('161', 'function iaNb('), corps('161', 'function iaButs('),
  corps('161', 'function iaGuerre('), ligne('161', 'const iaRec='), corps('161', 'function iaSuivi('),
  corps('161', 'function iaForce('), corps('161', 'function iaPret('),
  ligne('161', 'const iaPaixPossible='), ligne('161', 'const iaDelai='),
];
const ev = monde(entourage, [...R161,
  corps('161', 'function iaObjectif('), corps('161', 'function iaTermes('), corps('161', 'function iaRevue('),
  corps('161', '{const _pa=pwAccepts;'),
]);
// La boucle mensuelle avec ses étapes coûteuses remplacées par les valeurs du cas.
const evMois = monde({...entourage,
  iaObjectif: s => W.vue.objectifs?.[s] || null, iaAcces: () => W.acces, iaPret: () => W.pret,
  iaChantier: () => {}, iaRevue: () => {}}, [...R161.filter(t => !t.startsWith('function iaPret(')), corps('161', 'function iaMois(){')]);

// Un monde au hasard : deux à quatre puissances, des villes de part et d'autre d'une frontière.
function mondeAuHasard(nbP = 2) {
  const P = ['esp', 'fra', 'hol', 'ang'].slice(0, nbP), villes = [], capitales = {};
  P.forEach((p, k) => {
    const n = entier(2, 9);
    for (let i = 0; i < n; i++) villes.push({id: p + i, x: arrondi(k * 400 + entier(-250, 250)),
      y: arrondi(entier(-300, 300)), taille: entier(0, 3), maitre: p, port: alea() < .4});
    capitales[p] = p + entier(0, n - 1);
  });
  return {jour: entier(0, 3000), difficulte: parmi(['facile', 'normal', 'difficile']), humains: [],
    puissances: P, villes, capitales, relations: {}, depuis: {}, forces: {}, armees: []};
}
const villesDe = (vue, p) => vue.villes.filter(v => v.maitre === p).map(v => v.id);

// ---- 1. Nombre de villes visées par une guerre ----
const nb = [];
for (const n of [1, 3, 5, 8, 12, 20, 40]) for (const h of [false, true]) for (const d of (h ? ['facile', 'normal', 'difficile', 'inconnue'] : ['normal'])) {
  const vue = {jour: 0, difficulte: d, humains: h ? ['o'] : [], puissances: ['s', 'o'], capitales: {},
    villes: Array.from({length: n}, (_, i) => ({id: 'o' + i, x: i, y: 0, taille: 1, maitre: 'o'}))};
  charger(vue);
  nb.push({nom: `${n} villes, ${h ? 'joueur en ' + d : 'ordinateur'}`, entree: {nb_villes: n, humain: h, difficulte: d}, attendu: ev("iaNb('s','o')")});
}

// ---- 2. Villes frontière (revendication de circonstance, buts par défaut) ----
const frontiere = [];
for (let c = 0; c < 30; c++) {
  const vue = mondeAuHasard(), k = entier(0, 4), km = parmi([200, 350, 600]);
  charger(vue);
  frontiere.push({nom: `monde ${c}, ${k} villes à ${km} km`, entree: {vue, s: 'esp', o: 'fra', k, km}, attendu: ev(`iaFrontiere('esp','fra',${k},${km})`)});
}

// ---- 3. Buts d'une guerre ----
const buts = [];
for (let c = 0; c < 30; c++) {
  const vue = mondeAuHasard(3), cible = parmi(['fra', 'hol']);
  if (alea() < .5) vue.humains = [cible];
  const vf = villesDe(vue, cible), forme = c % 4;
  const objectif = forme === 0 ? null : {f: forme === 3 ? 'hol' : cible,
    c: [...vf.slice(0, entier(1, 3)), ...(forme === 2 ? villesDe(vue, 'esp').slice(0, 1) : [])], d: 0, k: 'hist'};
  const max = parmi([null, 2, 9]);
  charger(vue); if (objectif) S.ia.obj = {esp: copie(objectif)};
  buts.push({nom: `monde ${c}, objectif ${forme}, max ${max}`, entree: {vue, s: 'esp', o: cible, objectif, max},
    attendu: ev(`iaButs('esp','${cible}',${max})`)});
}

// ---- 4. L'armée suffit-elle pour l'objectif ? ----
const pret = [];
for (let c = 0; c < 40; c++) {
  const vue = mondeAuHasard(), vf = villesDe(vue, 'fra');
  const objectif = {f: 'fra', c: vf.slice(0, entier(1, Math.min(3, vf.length))), d: 0, k: 'hist'};
  if (alea() < .15) vue.villes.find(v => v.id === objectif.c[0]).maitre = 'esp';
  for (let i = 0; i < entier(2, 7); i++) {
    const p = parmi(['esp', 'fra']), autour = parmi(objectif.c.concat(['loin']));
    const v = vue.villes.find(w => w.id === autour) || {x: p === 'esp' ? -900 : 2000, y: 0};
    vue.armees.push({id: 'a' + i, puissance: p, x: arrondi(v.x + entier(-8, 8)), y: arrondi(v.y + entier(-8, 8)),
      force: entier(5, 120), campagne: alea() < .75, morte: alea() < .08});
  }
  const acc = c % 8 === 0 ? null : {k: parmi(['terre', 'terre', 'mer', 'chantier']), armee: 'top'};
  // Une garnison sur la première cible, et une armée de tête autour du seuil de 1,25.
  const v0 = vue.villes.find(v => v.id === objectif.c[0]), garde = entier(10, 200);
  vue.armees.push({id: 'g0', puissance: 'fra', x: v0.x, y: v0.y, force: garde, campagne: alea() < .5, morte: false});
  vue.armees.push({id: 'top', puissance: 'esp', x: -100, y: 0, force: Math.round(garde * parmi([1, 1.2, 1.3, 1.6, 2.5, 4])), campagne: true, morte: false});
  charger(vue);
  const A = acc && {k: acc.k, a: S.armies.find(a => a.id === 'top')};
  ev('(o,a)=>{globalThis.__O=o;globalThis.__A=a}')(copie(objectif), A);
  pret.push({nom: `monde ${c}, accès ${acc ? acc.k : 'aucun'}`, entree: {vue, s: 'esp', objectif, acces: acc},
    attendu: ev("iaPret('esp',__O,__A)")});
}

// ---- 5. Revue mensuelle d'une guerre : paix, offre au joueur ou rien ----
const revue = [];
for (let c = 0; c < 60; c++) {
  const vue = mondeAuHasard(), va = villesDe(vue, 'esp'), vb = villesDe(vue, 'fra');
  const d0 = entier(0, 1500), jour = d0 + parmi([10, 59, 61, 200, 359, 361, 700, 721, 1000, 1801]);
  const g = {a: 'esp', b: 'fra', d0, ba: c % 7 === 0 ? [] : vb.slice(0, entier(1, 2)), bb: va.slice(0, 1), pr: {},
    dp: alea() < .3 ? null : entier(d0, jour), off: alea() < .2 ? jour + entier(-50, 50) : 0};
  for (const id of g.ba) if (alea() < .5) { vue.villes.find(v => v.id === id).maitre = 'esp'; g.pr[id] = 'fra'; }
  if (alea() < .25) { vue.villes.find(v => v.id === g.bb[0]).maitre = 'fra'; g.pr[g.bb[0]] = 'esp'; }
  vue.jour = jour;
  vue.relations = {'esp|fra': alea() < .9 ? 'guerre' : 'paix'};
  vue.humains = parmi([[], [], ['fra'], ['esp'], ['esp', 'fra']]);
  vue.or = {esp: entier(0, 60), fra: entier(0, 60)}; vue.crises = {esp: entier(0, 1), fra: entier(0, 1)};
  if (g.dp == null) delete g.dp;
  charger(vue); const W2 = copie(g); S.ia.g = {'esp|fra': W2};
  ev('iaRevue')(W2);
  const issue = !atWar('esp', 'fra') ? 'treve' : W.decisions.length ? 'paix' : S.pwOff.length ? 'offre' : '';
  revue.push({nom: `guerre ${c}`, entree: {vue, guerre: g}, attendu: {issue, off: W2.off}});
}

// ---- 6. Paix proposée par le joueur, acceptée par l'ordinateur ----
const accepte = [];
for (let c = 0; c < 30; c++) {
  const vue = mondeAuHasard(), vb = villesDe(vue, 'fra'), va = villesDe(vue, 'esp');
  const d0 = entier(0, 1000), jour = d0 + entier(0, 900);
  const g = {a: 'esp', b: 'fra', d0, ba: c % 6 === 0 ? [] : vb.slice(0, entier(1, 2)), bb: va.slice(0, 1), pr: {}, dp: entier(d0, jour), off: 0};
  for (const id of g.ba) if (alea() < .6) vue.villes.find(v => v.id === id).maitre = 'esp';
  if (alea() < .4) vue.villes.find(v => v.id === g.bb[0]).maitre = 'fra';
  vue.jour = jour; vue.relations = {'esp|fra': 'guerre'};
  const s = parmi(['esp', 'fra']);
  charger(vue); S.ia.g = {'esp|fra': copie(g)};
  accepte.push({nom: `paix ${c}, demandée à ${s}`, entree: {vue, guerre: g, s, de: s === 'esp' ? 'fra' : 'esp'},
    attendu: ev(`pwAccepts('${s}','${s === 'esp' ? 'fra' : 'esp'}','paix')`)});
}

// ---- 7. Objectif d'une puissance : garder, revendication historique, de circonstance ----
const objectif = [];
const L1607 = JSON.parse(fs.readFileSync(path.join(__dirname, '../../jeu/donnees/1607/lieux.json'), 'utf8'));
const vraies = L1607.lieux || L1607;
const historique = () => {
  const villes = [];
  const garder = new Set(['madrid', 'paris', 'amsterdam', 'copenhague', 'stockholm', ...JSON.stringify(ev('IA_REV')).match(/[a-z]+/g)]);
  for (const l of vraies) if (l.maitre && ['esp', 'fra', 'hol', 'dan', 'sue'].includes(l.maitre) && (l.taille >= 2 || garder.has(l.id)))
    villes.push({id: l.id, x: arrondi(l.lon * 70), y: arrondi(-l.lat * 111), taille: l.taille, maitre: l.maitre, port: !!l.port});
  return villes;
};
const VH = historique();
for (let c = 0; c < 40; c++) {
  const ps = ['esp', 'fra', 'hol', 'dan', 'sue'];
  const vue = {jour: parmi([0, 300, 720, 1100, 1450, 2900, 5100]) + entier(0, 40), difficulte: parmi(['facile', 'normal', 'difficile']),
    humains: alea() < .4 ? [parmi(ps)] : [], puissances: ps, villes: copie(VH), capitales: {esp: 'madrid', fra: 'paris', hol: 'amsterdam', dan: 'copenhague', sue: 'stockholm'},
    relations: {}, depuis: {}, treves: {}, forces: {}};
  for (const p of ps) vue.forces[p] = entier(500, 4000);
  for (let i = 0; i < ps.length; i++) for (let j = i + 1; j < ps.length; j++) {
    const k = relKey(ps[i], ps[j]), r = alea();
    if (r < .1) vue.relations[k] = 'allie'; else if (r < .2) vue.relations[k] = 'guerre';
    vue.depuis[k] = entier(0, 900); if (alea() < .15) vue.treves[k] = vue.jour + entier(-100, 600);
  }
  // Des villes déjà prises, pour vider certaines revendications.
  for (const id of ['anvers', 'ostende', 'kalmar', 'besancon', 'lille', 'christianopel']) if (alea() < .25) {
    const v = vue.villes.find(w => w.id === id); if (v) v.maitre = parmi(ps);
  }
  const s = parmi(['esp', 'fra', 'hol', 'dan', 'sue']);
  const actuel = c % 5 === 0 ? {f: 'fra', c: ['lille', 'calais'], d: vue.jour - entier(0, 2000), k: parmi(['hist', 'circ']), na: entier(0, 30)} : null;
  if (actuel && s === 'fra') actuel.f = 'esp', actuel.c = ['anvers'];
  const tirages = [alea(), alea(), alea()];
  if (c % 2 === 0) tirages[0] = alea() * .04;
  charger(vue); W.tirages = tirages.slice();
  S.ia.tr = copie(vue.treves); if (actuel) S.ia.obj = {[s]: copie(actuel)};
  const O = ev(`iaObjectif('${s}')`);
  objectif.push({nom: `cas ${c}, ${s} au jour ${vue.jour}`, entree: {vue, s, actuel, tirages}, attendu: O ? copie(O) : null});
}

// ---- 8. Déclaration de guerre du mois ----
const declarer = [];
for (let c = 0; c < 40; c++) {
  const ps = ['esp', 'fra', 'hol'];
  const vue = {jour: entier(300, 2000), difficulte: parmi(['facile', 'normal', 'difficile']), humains: alea() < .4 ? ['fra'] : [],
    puissances: ps, villes: [{id: 'v1', x: 0, y: 0, taille: 1, maitre: 'esp'}, {id: 'v2', x: 1, y: 0, taille: 1, maitre: 'fra'},
      {id: 'v3', x: 2, y: 0, taille: 1, maitre: 'hol'}], capitales: {}, relations: {}, depuis: {}, treves: {}};
  for (const k of ['esp|fra', 'esp|hol', 'fra|hol']) {
    if (alea() < .1) vue.relations[k] = parmi(['guerre', 'allie']);
    vue.depuis[k] = entier(340, 900); if (alea() < .1) vue.treves[k] = vue.jour + entier(-50, 300);
  }
  const O = {f: parmi(['fra', 'hol']), c: ['v2'], d: vue.jour - entier(40, 400), k: 'hist'};
  vue.objectifs = {esp: O};
  const acces = parmi([null, {k: 'terre'}, {k: 'mer'}, {k: 'chantier'}]), etat = {pret: alea() < .85, prudent: alea() < .1, chance: parmi([.1, .5, 1, 1])};
  const tirage = alea();
  charger(vue); W.acces = acces; W.pret = etat.pret; W.prudent = etat.prudent; W.chance = etat.chance; W.tirages = [tirage];
  // Toute guerre en cours a déjà ses buts : la première boucle de iaMois n'a rien à faire.
  S.ia = {obj: {}, tr: copie(vue.treves), j: [], g: Object.fromEntries(Object.keys(vue.relations)
    .filter(k => vue.relations[k] === 'guerre').map(k => [k, {a: k.slice(0, 3), b: k.slice(4), ba: [], bb: [], pr: {}, d0: 0}]))};
  // Seule l'Espagne décide ici.
  W.seul = 'esp'; evMois('iaMois()'); W.seul = null;
  const g = W.decisions.find(d => d[2] === 'guerre');
  declarer.push({nom: `mois ${c}`, entree: {vue, s: 'esp', objectif: O, acces, ...etat, tirage}, attendu: !!g});
}

// ---- 9. Prises suivies tous les cinq jours ----
const suivi = [];
for (let c = 0; c < 20; c++) {
  const vue = mondeAuHasard(3), ancien = {};
  for (const v of vue.villes) ancien[v.id] = v.maitre;
  const g = {a: 'esp', b: 'fra', d0: 0, ba: [], bb: [], pr: {}, dp: 0, off: 0};
  for (const v of vue.villes) if (alea() < .2) {
    const avant = ancien[v.id];
    v.maitre = parmi(vue.puissances.filter(p => p !== avant));
    if (alea() < .3) g.pr[v.id] = parmi([avant, v.maitre]);
  }
  vue.jour = entier(100, 3000);
  charger(vue);
  S.ia = {obj: {}, tr: {}, j: [], o: copie(ancien), g: {'esp|fra': copie(g)}};
  ev('iaSuivi()');
  suivi.push({nom: `relevé ${c}`, entree: {vue, ancien, guerres: {'esp|fra': g}}, attendu: {journal: S.ia.j, guerres: S.ia.g}});
}

// ---- 10. Missions des généraux (V200) : choix de la cible ----
// missions200.cjs est un adaptateur appelé à disparaître (fil BS) : on le lit
// dans l'arbre de travail, sinon dans le commit où il a été relevé.
const M200 = 'jeu/outils/missions200.cjs', RELEVE = '68d75df';
const racine = path.resolve(__dirname, '../..');
const texte = fs.existsSync(path.join(racine, M200)) ? fs.readFileSync(path.join(racine, M200), 'utf8')
  : execFileSync('git', ['show', `${RELEVE}:${M200}`], {cwd: racine, encoding: 'utf8'});
const LM = texte.split('\n');
function extrait(debut) {
  const i = LM.findIndex(l => l.trimStart().startsWith(debut));
  if (i < 0 || LM.findIndex((l, k) => k > i && l.trimStart().startsWith(debut)) >= 0) throw Error('Repère absent ou en double dans missions200.cjs : ' + debut);
  let ouvert = 0, vu = false;
  for (let k = i; k < i + 80; k++) {
    for (const ch of LM[k]) { if ('{(['.includes(ch)) { ouvert++; vu = true; } else if ('})]'.includes(ch)) ouvert--; }
    if (vu && ouvert === 0) return LM.slice(i, k + 1).join('\n');
  }
  throw Error('Accolades non refermées : ' + debut);
}
// La liste des lieux possibles dépend de la carte (secteur, province, Seine ou
// rayon de 90 km) : elle est donnée par le cas, comme dans Godot.
const POSSIBLES = /const possibles=ia\?[^;]*;/;
const candidatsTexte = extrait('function candidats(');
if (!POSSIBLES.test(candidatsTexte)) throw Error('Repère absent dans candidats : const possibles');
const lieuA = (x, y) => W.lieux.find(l => l.x === x && l.y === y) || {};
const evM = monde({
  W, ME: () => W.vue.humains[0] || 'fra', atWar,
  ownerAt: (x, y) => lieuA(x, y).souverain || null, isLand: (x, y) => lieuA(x, y).terre !== false,
  exKnown: (s, x, y) => lieuA(x, y).connu !== false,
  reservations: () => new Map(Object.entries(W.engages)),
  lieux: {get: id => W.lieux.find(l => l.id === id)},
  envoyer: (a, n) => W.routes[n.id] !== false, memeTrajet: () => false, stop: () => {},
}, [extrait('const distance='), extrait('const disponible='), extrait('const hommes='),
  candidatsTexte.replace(POSSIBLES, 'const possibles=W.lieux;'), extrait('function decider(')]);

const RAISONS = new Set();
const missions = [];
for (let c = 0; c < 60; c++) {
  const ia = c % 3 === 0, side = parmi(['fra', 'esp']), ennemi = side === 'fra' ? 'esp' : 'fra';
  const action = ia ? 'intervenir' : parmi(['defendre', 'reprendre', 'rouvrir', 'seine']);
  const vue = {jour: 0, humains: [ia ? ennemi : side], relations: {'esp|fra': alea() < .95 ? 'guerre' : 'paix'}};
  const armee = {id: 'a1', puissance: side, x: 0, y: 0, hommes: entier(200, 6000), disponible: alea() < .92};
  const lieux = [];
  for (let i = 0, n = entier(c % 10 ? 3 : 0, 9); i < n; i++) {
    const ami = alea() < .5;
    lieux.push({id: 'l' + i, x: entier(-60, 60) + i / 100 + (alea() < .1 ? 0.4 : 0), y: entier(-60, 60), fort: alea() < .35, pont: alea() < .3,
      origine: parmi([side, ennemi, '']), pays: ami ? side : ennemi, attaque: alea() < .3, occupe: alea() < .4,
      garnison: entier(0, 2000), priorite: alea() < .4 ? entier(1, 9) : 0, impact: alea() < .4 ? entier(0, 9) : 0,
      pression: entier(0, 5000), souverain: parmi([null, side, ennemi, 'hol']), terre: alea() < .95, connu: alea() < .95});
  }
  if (lieux.length && alea() < .3) Object.assign(lieux[0], {x: 0, y: 0});
  const engages = {}; for (const l of lieux) if (alea() < .2) engages[l.id] = entier(100, 3000);
  const routes = {}; for (const l of lieux) if (alea() < .15) routes[l.id] = false;
  const mission = {action, region: 'r', cible: lieux.length && alea() < .3 ? parmi(lieux).id : '', etat: '', raison: ''};
  Object.assign(W, {vue, lieux, engages, routes});
  const a = {id: 1, side, x: 0, y: 0, units: [{men: armee.hommes}], mut: !armee.disponible};
  const ctl = Object.fromEntries(lieux.map(l => [l.id, l]));
  const liste = evM('candidats')(a, copie(mission), ctl, ia).map(p => ({id: p.n.id, raison: p.raison, score: p.score, gain: p.gain}));
  const m = copie(mission); evM('decider')(a, m, ctl, ia);
  for (const p of liste) RAISONS.add(p.raison.replace(/\d+/, 'N'));
  missions.push({nom: `mission ${c} (${action}${ia ? ', IA' : ''})`, entree: {vue, armee, mission, lieux, engages, routes, ia},
    attendu: {candidats: liste, decision: {cible: m.cible, etat: m.etat, raison: m.raison}}});
}

publier('ia', {
  revendications: regle(['161-ia-puissances : IA_REV'], 'code', 'Revendications historiques de 1607 (jeu/donnees/1607/revendications.json).',
    [{nom: 'table', entree: {}, attendu: ev('IA_REV')}]),
  nb_villes_visees: regle(['161-ia-puissances : iaNb, IA_DIF'], 'code', 'Villes d’une puissance qu’une guerre peut viser.', nb),
  frontiere: regle(['161-ia-puissances : iaFrontiere'], 'code', 'Les k villes de o (hors capitale) les plus proches des terres de s, à moins de km.', frontiere),
  buts: regle(['161-ia-puissances : iaButs'], 'code', 'Buts de s dans une guerre contre o. max null = 9.', buts),
  pret: regle(['161-ia-puissances : iaPret, iaForce'], 'code', 'acces.armee désigne l’armée la plus forte de s ; campagne=false = garnison.', pret),
  revue_guerre: regle(['161-ia-puissances : iaRevue'], 'code', 'issue : treve (plus en guerre), paix (entre ordinateurs), offre (au joueur) ou rien.', revue),
  paix_acceptee: regle(['161-ia-puissances : enveloppe de pwAccepts'], 'code', 'Le refus des autres règles (bloc 021) est supposé : seule la règle du bloc 161 joue.', accepte),
  objectif: regle(['161-ia-puissances : iaObjectif'], 'code', 'tirages : Math.random dans l’ordre (0,04 de chance, puis le choix parmi les voisins).', objectif),
  declarer: regle(['161-ia-puissances : iaMois'], 'code', 'Une seule puissance de l’ordinateur (s) ; accès, prêt, prudence et chance donnés par le cas.', declarer),
  suivi: regle(['161-ia-puissances : iaSuivi'], 'code', 'ancien : maîtres au relevé précédent ; vue.villes : maîtres actuels.', suivi),
  missions: regle(['missions200.cjs (V200) : candidats, decider'], 'code', 'Les lieux possibles sont donnés ; envoyer() rend faux pour routes[id]=false (pas de chemin).', missions),
});

// La table des revendications, donnée lisible pour Godot (jeu/donnees/ia/).
{
  const fichier = path.join(racine, 'jeu/donnees/ia/revendications.json');
  const texte = JSON.stringify({version: 1, sources: ['src/campagne/161-ia-puissances.part : IA_REV'],
    note: 'Revendications historiques des puissances de l’ordinateur, dans l’ordre où elles sont essayées. ' +
      'f = puissance visée, c = villes (ids de lieux.json), an = année d’ouverture, n = nom affiché. ' +
      'Fabriqué par node outils/regles/ia.cjs : ne pas modifier à la main.',
    revendications: ev('IA_REV')}, null, 1) + '\n';
  if (process.argv.includes('--verifier')) {
    if (!fs.existsSync(fichier) || fs.readFileSync(fichier, 'utf8') !== texte) { console.error('revendications.json ne correspond plus.'); process.exitCode = 1; }
  } else { fs.mkdirSync(path.dirname(fichier), {recursive: true}); fs.writeFileSync(fichier, texte); }
}
