'use strict';
// Références des nations amérindiennes : guerriers, réputation commune, pression des
// colons, raids, épidémies, bonus de forêt, traite. Voir docs/regles/nations.md.
// Les tirages au hasard sont fournis par chaque cas (`tirages`, consommés dans l'ordre).
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

const E = {tirages: [], vus: 0, journal: [], appels: 0};
const tirer = () => { E.vus++; return E.tirages.length ? E.tirages.shift() : 0.5; };
const ev = monde({
  E, Math: Object.assign(Object.create(Math), {random: tirer}),
  S: {day: 0, ind: null, fac: {}, gold: {}, armies: []},
  FAC: {}, N: [],
  ME: () => 'fra', log: () => {}, sideName: p => p, dvC: t => t, dvLes: f => f, dvDes: f => f, indLe: p => p,
  indSeen: () => false, dvCard: () => {}, contact: () => false, trOf: () => [],
  trHas: (f, k) => E.traite && k === 'commerce', indFiche: f => E.fiches[f] || null,
  ownerN: i => ev('N')[i] && ev('N')[i].o, isMajor: p => p.length === 3 && !E.nations.includes(p),
  villagesIn: () => [], vMut: v => v, armyMen: a => a.men, territoryDirty: false,
  indIs: f => E.nations.includes(f), indList: () => E.nations, sidesList: () => ['fra', 'ang'],
  dvP: f => E.P[f] || {t: 'prudent', w: [], r: [], a: []},
  indPress: (f, p) => (E.pression[f + '|' + p] || 0),
  dvTowns: f => { E.appels++; return E.villages[f] || []; },
  terrainAt: () => E.terrain, indForestShare: ids => E.parts[ids[0]] || 0,
  odds: () => E.p,
}, [
  ligne('077', 'const dvClamp='),
  ligne('140', 'const indShare='), ligne('140', 'const indWarriors='),
  ligne('140', 'const indKey='), ligne('140', 'const indJour='), ligne('140', 'function indLog('),
  ligne('140', 'const indMonopole='), ligne('140', 'const indPtrOf='),
  corps('142', 'function indRepHit('), ligne('142', 'function indRepGain('), ligne('142', 'const indRepTxt='),
  ligne('141', 'const indWants='),
  ligne('143', 'const IND_BEL='), corps('143', 'function indRaid('), corps('143', 'function indRaidPower('),
  'function pression(L){' + corps('143', '  for(const f of L){const F=S.fac[f];for(const p of sidesList()){') + '}',
  ligne('144', 'const indN='), ligne('144', 'const indRound='), ligne('144', 'const IND_MAL='),
  corps('144', 'function indEpidemicsMonthly('),
  corps('145', '{const _od=odds;odds=function(b){'),
  ligne('131', 'function comBonus('), corps('141', "if(typeof comBonus==='function'){"),
]);
const S = ev('S');
function poser({nations = {}, P = {}, pression = {}, villages = {}, tirages = [], N = [], armees = [], or = {}, jour = 0} = {}) {
  E.nations = Object.keys(nations); E.P = P; E.pression = pression; E.villages = villages; E.fiches = {};
  const NN = ev('N'); NN.length = 0; NN.push(...N);
  E.tirages = [...tirages]; E.vus = 0; E.appels = 0; E.traite = false;
  const fiches = E.fiches;
  S.day = jour; S.gold = {...or}; S.armies = armees; S.fac = {};
  S.ind = {pop: {}, pop0: {}, rep: {}, war: [], ptr: [], mis: {}, epi: {}, ces: {}, mono: {}, al: {}, jr: [], uid: 1};
  for (const [f, n] of Object.entries(nations)) {
    fiches[f] = {pop: n.fiche_pop, guerriers: n.fiche_guerriers, t: n.caractere};
    S.ind.pop[f] = n.pop; S.ind.pop0[f] = n.pop0 || n.pop; S.fac[f] = {...(n.attitudes || {})};
    if (n.epi != null) S.ind.epi[f] = n.epi;
    if (n.mono) S.ind.mono[f] = n.mono;
    for (const k of n.traites_ia || []) S.ind.ptr.push({f, p: k.p, k: k.k});
  }
  NN.forEach((n, i) => { n.i = i; });
}
const round6 = v => Math.round(v * 1e6) / 1e6;

// ---- 1. Guerriers d'une nation ----
const guerriers = [];
for (const [nom, fp, fg, pop] of [
  ['Wendats au départ', 25000, 4000, 25000], ['Wendats après une épidémie', 25000, 4000, 12000],
  ['Iroquois', 21000, 2500, 21000], ['part plafonnée à 30 %', 1000, 600, 1000],
  ['part plancher à 12 %', 10000, 500, 10000], ['fiche sans guerriers : 22 %', 5000, undefined, 5000],
  ['population basse', 3000, 600, 500]]) {
  poser({nations: {x: {fiche_pop: fp, fiche_guerriers: fg, pop}}});
  guerriers.push({nom, entree: {fiche_pop: fp, fiche_guerriers: fg == null ? 0 : fg, pop},
    attendu: {part: round6(ev("indShare('x')")), guerriers: ev("indWarriors('x')")}});
}

// ---- 2. Réputation commune : parole rompue et parole tenue ----
const rupture = [];
for (const [nom, rep, k] of [['traité rompu', 50, 6], ['traité dénoncé', 50, 3], ['parole trahie', 50, 5],
  ['réputation basse', 5, 6], ['réputation inconnue', null, 6], ['rupture par une IA', 80, 6]]) {
  poser({nations: {lese: {pop: 1}, ami: {pop: 1}, riv: {pop: 1}, autre: {pop: 1}},
    P: {ami: {t: 'prudent', w: [], r: [], a: ['lese']}, riv: {t: 'prudent', w: [], r: ['lese'], a: []}}});
  if (rep != null) S.ind.rep.fra = rep;
  ev(`indRepHit('fra',${k},'motif','lese')`);
  rupture.push({nom, entree: {rep, k}, attendu: {rep: S.ind.rep.fra,
    attitude: {lese: S.fac.lese.fra ?? 0, ami: S.fac.ami.fra, rival: S.fac.riv.fra, autre: S.fac.autre.fra}}});
}
const gain = [];
for (const [rep, k] of [[50, 3], [50, 2], [99, 3], [null, 3]]) {
  poser({nations: {}}); if (rep != null) S.ind.rep.fra = rep;
  ev(`indRepGain('fra',${k})`);
  gain.push({nom: `réputation ${rep} + ${k}`, entree: {rep, k}, attendu: S.ind.rep.fra});
}
const texte = [0, 14.9, 15, 29, 30, 44, 45, 54, 55, 69, 70, 100].map(r =>
  ({nom: `réputation ${r}`, entree: {rep: r}, attendu: ev(`indRepTxt(${r})`)}));

// ---- 3. Pression mensuelle des colons sur l'attitude ----
const pression = [];
for (const [nom, k, terres] of [['un établissement', 1, false], ['deux', 2, false], ['cinq, plafond', 5, false],
  ['un, nation qui veut ses terres', 1, true], ['quatre, nation qui veut ses terres', 4, true], ['aucun', 0, false]]) {
  poser({nations: {x: {pop: 1, attitudes: {fra: 10}}}, P: {x: {t: 'prudent', w: terres ? [['terres']] : [], r: [], a: []}},
    pression: {'x|fra': k}});
  ev("pression(['x'])");
  pression.push({nom, entree: {etablissements: k, veut_terres: terres}, attendu: round6(10 - S.fac.x.fra)});
}

// ---- 4. Raid entre deux nations en guerre ----
const raid = [];
function unRaid(nom, a, b, tirages, villages) {
  poser({nations: {a: {...a}, b: {...b}}, P: {a: {t: a.caractere, w: [], r: [], a: []}, b: {t: b.caractere, w: [], r: [], a: []}},
    tirages, villages: villages || {}});
  ev('E').w = {a: 'a', b: 'b', d0: 0, la: 0, lb: 0}; ev('indRaid(E.w)');
  const j = S.ind.jr[0], w = ev('E.w');
  raid.push({nom, entree: {a, b, tirages}, attendu: {
    lance: !!j, pop_a: S.ind.pop.a, pop_b: S.ind.pop.b, pertes_a: w.la, pertes_b: w.lb,
    prise_tentee: E.appels > 0, tirages_lus: E.vus}});
}
const wen = {fiche_pop: 25000, fiche_guerriers: 4000, pop: 25000, caractere: 'fidele'};
const iro = {fiche_pop: 21000, fiche_guerriers: 2500, pop: 21000, caractere: 'belliqueux'};
const petite = {fiche_pop: 2000, fiche_guerriers: 300, pop: 600, caractere: 'prudent'};
unRaid('Iroquois attaquent et gagnent', wen, iro, [0.7, 0.9, 0.2, 0.5, 0.4, 0.9]);
unRaid('Iroquois attaquent et perdent', wen, iro, [0.7, 0.0, 0.99, 0.5]);
unRaid('Wendats attaquent et gagnent', wen, iro, [0.2, 0.9, 0.1, 0.3, 0.6, 0.9]);
unRaid('Wendats attaquent et perdent', wen, iro, [0.2, 0.1, 0.9, 0.8]);
unRaid('victoire écrasante : village menacé', wen, iro, [0.6, 0.99, 0.0, 0.5, 0.5, 0.1, 0.0]);
unRaid('victoire écrasante, sans prise', wen, iro, [0.6, 0.99, 0.0, 0.5, 0.5, 0.6]);
unRaid('nation trop faible : pas de raid', wen, petite, [0.2]);
unRaid('petite nation razziée par une grande', {...petite, pop: 900, fiche_guerriers: 600}, {...wen, caractere: 'belliqueux'}, [0.7, 0.99, 0.0, 0.99, 0.9, 0.9]);

// ---- 5. Raid d'une nation sur un établissement d'une puissance en guerre ----
const raidP = [];
function unRaidP(nom, nation, lieu, garnison, or, tirages) {
  poser({nations: {x: nation}, P: {x: {t: nation.caractere, w: [], r: [], a: []}}, tirages, or: {fra: or},
    villages: {x: [{x: 0, y: 0}]}, N: [{x: 100, y: 0, o: 'fra', size: lieu.taille, n: 'Lieu'}],
    armees: garnison ? [{side: 'fra', x: 100, y: 0, men: garnison}] : []});
  ev("indRaidPower('x','fra')");
  const j = S.ind.jr[0];
  raidP.push({nom, entree: {nation, taille: lieu.taille, garnison, or, tirages}, attendu: {
    lance: !!j, reussi: !!j && j.t.startsWith('Raid'), or: S.gold.fra, pop: S.ind.pop.x, tirages_lus: E.vus}});
}
unRaidP('bourgade sans garnison pillée', iro, {taille: 0}, 0, 500, [0.5, 0.5, 0.5]);
unRaidP('pillage limité par le trésor', iro, {taille: 1}, 0, 30, [0.9, 0.9, 0.9]);
unRaidP('trésor vide', iro, {taille: 0}, 0, 0, [0.5, 0.5, 0.5]);
unRaidP('garnison qui repousse', iro, {taille: 1}, 1200, 500, [0.5, 0.5]);
unRaidP('ville qui repousse sans garnison', iro, {taille: 3}, 0, 500, [0.1, 0.1]);
unRaidP('petit parti contre petite garnison', wen, {taille: 0}, 200, 500, [0.0, 0.9, 0.2]);
unRaidP('trop peu de guerriers : pas de raid', {...petite, pop: 150}, {taille: 0}, 0, 500, [0.5]);

// ---- 6. Épidémies ----
const epi = [];
function uneEpi(nom, e) {
  const N = (e.etablissements || []).map(t => ({x: 100, y: 0, o: 'fra', size: t}));
  poser({nations: {x: {pop: e.pop, fiche_pop: e.pop, epi: e.derniere, traites_ia: Array.from({length: e.traites_commerce || 0}, () => ({p: 'ang', k: 'commerce'}))}},
    villages: {x: [{x: 0, y: 0}]}, N, tirages: e.tirages, jour: e.jour || 0});
  ev('indEpidemicsMonthly()');
  const j = S.ind.jr[0];
  epi.push({nom, entree: e, attendu: {survient: !!j, pop: S.ind.pop.x, derniere: S.ind.epi.x ?? null,
    maladie: j ? j.t.split(' ')[2] : '', tirages_lus: E.vus}});
}
uneEpi('aucun contact : rien', {pop: 20000, tirages: [0.0]});
uneEpi('un fort voisin, tirage chanceux', {pop: 20000, etablissements: [0], tirages: [0.001, 0.0, 0.0]});
uneEpi('un fort voisin, tirage manqué', {pop: 20000, etablissements: [0], tirages: [0.0025]});
uneEpi('variole forte', {pop: 25000, etablissements: [2, 1], traites_commerce: 1, tirages: [0.01, 0.1, 0.99]});
uneEpi('rougeole', {pop: 25000, etablissements: [3, 3, 3, 3, 3, 3], traites_commerce: 2, tirages: [0.034, 0.3, 0.5]});
uneEpi('grippe', {pop: 4000, etablissements: [1], tirages: [0.001, 0.6, 0.0]});
uneEpi('typhus sur petite nation', {pop: 900, etablissements: [1], tirages: [0.001, 0.9, 0.99]});
uneEpi('risque plafonné à 3,5 %', {pop: 20000, etablissements: [3, 3, 3, 3, 3, 3, 3, 3, 3, 3], traites_commerce: 3, tirages: [0.0351]});
uneEpi('cinq ans de répit', {pop: 20000, etablissements: [3], derniere: 100, jour: 1899, tirages: [0.0]});
uneEpi('répit écoulé', {pop: 20000, etablissements: [3], derniere: 100, jour: 1900, tirages: [0.0, 0.0, 0.0]});
uneEpi('seulement des traités de commerce', {pop: 20000, traites_commerce: 1, tirages: [0.004, 0.5, 0.5]});

// ---- 7. Guerriers en forêt et dans les marais ----
const foret = [];
for (const [nom, p, terrain, pa, pd] of [['forêt, attaquant amérindien', 0.5, 'foret', 1, 0], ['forêt, défenseur amérindien', 0.5, 'foret', 0, 1],
  ['marais, moitié des hommes', 0.4, 'marais', 0.5, 0], ['plaine : rien', 0.5, 'plaine', 1, 0],
  ['forêt, deux camps amérindiens', 0.3, 'foret', 1, 1], ['forêt, chances déjà fortes', 0.9, 'foret', 1, 0.2],
  ['assaut : rien', 0.5, 'foret', 1, 0]]) {
  E.terrain = terrain; E.p = p; E.parts = {A: pa, D: pd};
  const b = nom.startsWith('assaut') ? '{att:["A"],def:["D"],assault:1}' : '{att:["A"],def:["D"]}';
  foret.push({nom, entree: {chances: p, terrain, part_attaquant: pa, part_defenseur: pd, assaut: nom.startsWith('assaut')},
    attendu: round6(ev(`odds(${b})`))});
}

// ---- 8. Traite : achats d'une nation à une puissance ----
const traite = [];
for (const [nom, e] of [['sans traité', {}], ['traité de commerce', {traite: true}], ['monopole à soi', {monopole: 'fra'}],
  ['monopole d’un autre : rien', {monopole: 'ang'}], ['population à moitié', {pop: 10000}], ['population ruinée : plancher 20 %', {pop: 1000}],
  ['traité, population aux trois quarts', {traite: true, pop: 15000}]]) {
  poser({nations: {x: {pop: e.pop || 20000, pop0: 20000, mono: e.monopole ? {p: e.monopole, until: 999} : null}}});
  const T = !!e.traite; E.traite = T;
  traite.push({nom, entree: {traite: T, monopole: e.monopole || '', pop: e.pop || 20000, pop0: 20000},
    attendu: round6(ev("comBonus('x','fra')"))});
}

publier('nations', {
  guerriers: regle(['140-nations-amerindiennes-fiches : indShare, indWarriors'], 'code',
    'part = guerriers/population de la fiche entre 0,12 et 0,30 (0,22 sans guerriers) ; guerriers = round(population actuelle × part)', guerriers),
  reputation_rupture: regle(['142-nations-amerindiennes-reputation : indRepHit'], 'code',
    'rep : réputation commune 0-100 (null = 50). attitude : baisse de l’attitude de chaque autre nation envers la puissance (lésée : inchangée ; amie de la lésée ×1,5 ; rivale ×0,5)', rupture),
  reputation_gain: regle(['142-nations-amerindiennes-reputation : indRepGain'], 'code', 'traité mené à son terme (+3 joueur, +2 IA)', gain),
  reputation_texte: regle(['142-nations-amerindiennes-reputation : indRepTxt'], 'code', 'mot affiché pour la réputation', texte),
  pression_colons: regle(['143-nations-amerindiennes-ia : indMonthly, étape 1'], 'code',
    'baisse mensuelle de l’attitude : min(5 ; 1,2 × établissements sans cession) × 1,4 si la nation veut garder ses terres', pression),
  raid_entre_nations: regle(['143-nations-amerindiennes-ia : indRaid'], 'code',
    'tirages : attaquant (< 0,5 = a), force a, force b, taille du parti, [pertes en cas de victoire], [prise], [choix du village]. Plancher de population 500. La prise du village (choix du lieu) est au temps 2', raid),
  raid_sur_puissance: regle(['143-nations-amerindiennes-ia : indRaidPower'], 'code',
    'établissement le plus proche à 100 km ; tirages : taille du parti, succès, butin. Fermes brûlées : temps 2 (colonisation)', raidP),
  epidemie: regle(['144-nations-amerindiennes-missions-epidemies : indEpidemicsMonthly'], 'code',
    'contacts = Σ(1 + taille/2) des établissements à moins de 300 km + 2 par traité de commerce ; risque = min(3,5 % ; 0,25 % × contacts) ; tirages : survenue, maladie, mortalité. Sans mission (pas avant la v1)', epi),
  bonus_foret: regle(['145-nations-amerindiennes-batailles : odds'], 'code',
    'chances de l’attaquant après le bonus des guerriers : +35 % en forêt, +15 % en marais, au prorata des hommes', foret),
  traite: regle(['131-commerce-moteur : comBonus', '141-nations-amerindiennes-clauses : enveloppe de comBonus'], 'code',
    'multiplicateur des achats de la nation à la puissance fra', traite),
});
