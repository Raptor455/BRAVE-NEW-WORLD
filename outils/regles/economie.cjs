'use strict';
// Références de l'économie simple : revenu des villes, impôt et ordre public,
// solde et entretien, clôture mensuelle. Voir docs/regles/economie.md.
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

const E = {hasard: 0.99, revoltes: []};
const N = [];
const ev = monde({
  MONDE: true, E, N, NI: {}, VIL: {}, FAC: {fra: {}, esp: {}},
  Math: Object.assign(Object.create(Math), {random: () => E.hasard}),
  S: {day: 0, armies: [], gens: [], fleets: [], vil: {}, gold: {fra: 100}, own: {}},
  desOf: () => null, bnwOn: () => true,
  ownerN: i => N[i] && N[i].o, ME: () => 'fra', foesOf: s => (s === 'fra' ? ['esp'] : ['fra']),
  aiSides: () => [], log: () => {}, revolt: n => E.revoltes.push(n.id),
}, [
  corps('002', 'const UT={'), ligne('002', 'const KSPEED='), ligne('002', 'const TRAIN='),
  // Effectifs réels : ×4 (bloc 075), puis l'échelle historique de 1607 (bloc 168).
  ligne('075', 'const MEN_K='), ligne('075', 'function menScale()'), 'menScale()',
  ligne('168', 'const EFF_1607='), ligne('168', 'function effScale()'), 'effScale()',
  ligne('003', 'const uCost='),
  'function revenuDeBase(n){' + ligne('011', '    n.inc=n.col?0:') + 'return n.inc}',
  ligne('012', 'const VK='), ligne('012', 'function ruinLoss(n)'),
  ligne('019', 'const SHIP=MONDE?{', 8),
  ligne('019', 'function fleetUpkeep(side)'), ligne('019', 'function townIncome(n)'),
  ligne('016', 'function income(side)'),
  ligne('031', 'const XP_STAR='), ligne('031', 'const stars='), ligne('031', 'const hasTr='), ligne('031', 'const genOf='),
  ligne('031', 'const genPay='), ligne('031', 'const armyUpkeep='),
  ligne('031', 'const _income=income;', 5),
  // Impôt, bâtiments et ordre public (bloc 057).
  ligne('057', 'const TAX='), ligne('057', 'const bl='), corps('057', 'function ecoInit(){'),
  corps('057', 'function ordParts(n){'), ligne('057', 'const ordTarget='), ligne('057', 'const ordMul='),
  ligne('057', 'const _townIncomeM=townIncome;'), corps('057', 'townIncome=function(n){let v=_townIncomeM'),
  corps('057', 'function ecoMonthly(){'),
  // Multiplicateur de revenu des puissances de 1607 (blocs 100 et 101).
  corps('100', 'const BNW_P={'), ligne('101', '{const _inc=income;'),
]);
const S = ev('S');
function poser(e) {
  N.length = 0;
  (e.villes || []).forEach((v, i) => {
    const n = {i, id: 'v' + i, n: 'Ville ' + i, x: i * 500, y: 0, size: v.taille, port: !!v.port, o: v.a || 'fra'};
    ev('E').n = n; ev('revenuDeBase(E.n)');
    N.push(n);
  });
  S.day = 0; S.gens = []; S.block = {}; S.raid = {}; S.vil = {}; S.bld = {}; S.ord = {}; S.bq = {}; S.conq = {}; S.eco0 = 1;
  S.tax = e.impot || 'norm'; S.gold = {fra: e.tresor == null ? 100 : e.tresor, esp: 100};
  (e.villes || []).forEach((v, i) => {
    const id = 'v' + i;
    if (v.bloquee) S.block[id] = {side: 'esp'};
    if (v.razziee) S.raid[id] = 1;
    if (v.batiments) S.bld[id] = {...v.batiments};
    if (v.ordre != null) S.ord[id] = v.ordre;
    if (v.conquise_depuis != null) S.conq[id] = -v.conquise_depuis;
  });
  S.armies = (e.armees || []).map((a, k) => {
    if (a.general != null) S.gens.push({id: k, side: a.a || 'fra', xp: [0, 3, 7, 12, 18, 25][a.general], tr: a.avide ? ['avide'] : []});
    return {id: k, side: a.a || 'fra', x: (a.pres_de || 0) * 500 + (a.km == null ? 0 : a.km), y: 0, legs: [], inG: !!a.garnison, g: !!a.garnison,
      gen: a.general != null ? k : null, units: a.unites.map(t => ({t, men: 1}))};
  });
  S.fleets = (e.flottes || []).map(f => ({side: f.a || 'fra', inG: !!f.au_port,
    ships: {vaisseau: 0, galion: 0, fregate: 0, sloop: 0, flute: 0, ...f.navires}}));
}

// ---- 1. Revenu de base d'une ville ----
const base = [];
for (const taille of [0, 1, 2, 3]) for (const port of [false, true]) {
  poser({villes: [{taille, port}]});
  base.push({nom: `taille ${taille}${port ? ', port' : ''}`, entree: {taille, port}, attendu: N[0].inc});
}
poser({villes: []}); ev('E').n = {col: true, size: 1};
base.push({nom: 'col de montagne', entree: {col: true}, attendu: ev('revenuDeBase(E.n)')});

// ---- 2. Revenu mensuel d'une ville ----
const ville = [];
function v(nom, e, plus = {}) {
  const entree = {taille: 2, port: false, ...e};
  poser({villes: [entree], ...plus});
  ville.push({nom, entree: {...entree, ...plus}, attendu: ev('townIncome(N[0])')});
}
for (const taille of [0, 1, 2, 3]) v(`taille ${taille}, ordre 50, impôt ordinaire`, {taille, ordre: 50});
v('port', {port: true, ordre: 50});
v('impôt allégé', {ordre: 50}, {impot: 'bas'});
v('impôt lourd', {ordre: 50}, {impot: 'haut'});
v('capitale, impôt lourd', {taille: 3, ordre: 50}, {impot: 'haut'});
for (const ordre of [0, 20, 60, 80, 100]) v(`capitale, ordre ${ordre}`, {taille: 3, ordre});
v('ordre inconnu : compté 60', {taille: 3});
v('marché de niveau 2', {taille: 3, ordre: 50, batiments: {mar: 2}});
v('port aménagé de niveau 2', {taille: 3, port: true, ordre: 50, batiments: {port: 2}});
v('port bloqué', {taille: 3, port: true, ordre: 50, bloquee: true});
v('port bloqué : son aménagement ne rapporte plus', {taille: 3, port: true, ordre: 50, bloquee: true, batiments: {port: 2}});
v('ville razziée', {taille: 3, ordre: 50, razziee: true});
v('ennemi à moins de 30 km', {taille: 3, ordre: 50}, {armees: [{a: 'esp', unites: ['piquiers'], km: 29}]});
v('ennemi à 31 km', {taille: 3, ordre: 50}, {armees: [{a: 'esp', unites: ['piquiers'], km: 31}]});
v('ville d’une autre puissance : ni impôt ni ordre', {taille: 3, a: 'esp', ordre: 20}, {impot: 'haut'});
v('tout ensemble', {taille: 3, port: true, ordre: 72, batiments: {mar: 1, port: 1}}, {impot: 'haut'});

// ---- 3. Cible de l'ordre public ----
const cible = [];
function o(nom, e, plus = {}) {
  const entree = {taille: 2, ...e};
  poser({villes: [entree], ...plus});
  cible.push({nom, entree: {...entree, ...plus}, attendu: ev('ordTarget(N[0])')});
}
o('ville ordinaire', {});
o('impôt allégé', {}, {impot: 'bas'});
o('impôt lourd', {}, {impot: 'haut'});
o('église de niveau 2 (bâtiment « tem »)', {batiments: {tem: 2}});
o('greniers', {batiments: {gre: 1}});
o('troupes en ville', {}, {armees: [{unites: ['piquiers'], km: 7}]});
o('troupes à 9 km : sans effet', {}, {armees: [{unites: ['piquiers'], km: 9}]});
o('conquise ce mois-ci', {conquise_depuis: 0});
o('conquise il y a 6 mois', {conquise_depuis: 180});
o('conquise il y a 13 mois : oubliée', {conquise_depuis: 390});
o('trésor vide', {}, {tresor: 0});
o('ennemis à moins de 40 km', {}, {armees: [{a: 'esp', unites: ['piquiers'], km: 39}]});
o('garnison ennemie à moins de 40 km : sans effet', {}, {armees: [{a: 'esp', unites: ['cgarn'], km: 39, garnison: true}]});
o('le pire', {conquise_depuis: 0}, {impot: 'haut', tresor: 0, armees: [{a: 'esp', unites: ['piquiers'], km: 20}]});
o('le mieux', {batiments: {tem: 2, gre: 1}}, {impot: 'bas', armees: [{unites: ['piquiers'], km: 1}]});

// ---- 4. Évolution mensuelle de l'ordre et révolte ----
const mois = [];
// crise = trésor vide et ville conquise ce mois-ci : la cible s'effondre.
for (const [ordre, impot, hasard, troupes, crise] of [[50, 'norm', 0.99], [50, 'haut', 0.99], [50, 'bas', 0.99], [40, 'haut', 0.99],
  [38, 'haut', 0.99], [37, 'norm', 0.99], [90, 'norm', 0.99], [49, 'norm', 0.99], [null, 'bas', 0.99],
  [20, 'haut', 0.99, false, true], [14, 'haut', 0.4, false, true], [14, 'haut', 0.6, false, true], [14, 'haut', 0.4, true, true],
  [15, 'haut', 0.4, false, true], [3, 'haut', 0.4, false, true], [9, 'norm', 0.4]]) {
  poser({villes: [{taille: 2, ordre, conquise_depuis: crise ? 0 : null}], impot, tresor: crise ? 0 : 100,
    armees: troupes ? [{unites: ['piquiers'], km: 1}] : []});
  if (ordre == null) delete S.ord.v0;
  E.hasard = hasard; E.revoltes = [];
  const viser = ev('ordTarget(N[0])');
  ev('ecoMonthly()');
  mois.push({nom: `ordre ${ordre}, cible ${viser}, tirage ${hasard}${troupes ? ', troupes en ville' : ''}`,
    entree: {ordre, cible: viser, tirage: hasard, troupes_en_ville: !!troupes},
    attendu: {ordre: S.ord.v0, revolte: E.revoltes.length > 0}});
}
E.hasard = 0.99;

// ---- 5. Unités de 1607 : prix, solde, levée ----
const T1607 = ['piquiers', 'mousquet', 'arquebuse', 'tercio', 'enfants', 'cuirass', 'reitres', 'chevleg', 'dragons', 'canleg', 'canlourd',
  'guerriers', 'tireurs', 'cgarn', 'cpresidio', 'milice', 'cfranche'];
const unites = T1607.map(t => ({nom: ev(`UT.${t}.n`), entree: {type: t},
  attendu: {prix: ev(`UT.${t}.cost`), solde_par_mois: ev(`uCost({t:'${t}'})/12`), hommes: ev(`UT.${t}.men`),
    jours_de_levee: ev(`TRAIN[UT.${t}.k]`), km_par_jour: ev(`KSPEED[UT.${t}.k]`), reste_dans_ses_murs: !!ev(`UT.${t}.gar`)}}));
const navires = ['vaisseau', 'galion', 'fregate', 'sloop', 'flute'].map(t => ({nom: ev(`SHIP.${t}.one`), entree: {type: t},
  attendu: {prix: ev(`SHIP.${t}.cost`), entretien_par_mois: ev(`SHIP.${t}.up`), jours_de_chantier: ev(`SHIP.${t}.d`)}}));

// ---- 6. Solde d'une armée et gages du général ----
const solde = [];
for (const [nom, a] of [
  ['un régiment de piquiers', {unites: ['piquiers']}],
  ['armée type : 4 piquiers, 4 mousquetaires, 2 cuirassiers, 1 canon', {unites: ['piquiers', 'piquiers', 'piquiers', 'piquiers', 'mousquet', 'mousquet', 'mousquet', 'mousquet', 'cuirass', 'cuirass', 'canleg']}],
  ['la même en garnison', {unites: ['piquiers', 'piquiers', 'piquiers', 'piquiers', 'mousquet', 'mousquet', 'mousquet', 'mousquet', 'cuirass', 'cuirass', 'canleg'], garnison: true}],
  ['la même avec un général sans étoile', {unites: ['piquiers', 'piquiers', 'piquiers', 'piquiers', 'mousquet', 'mousquet', 'mousquet', 'mousquet', 'cuirass', 'cuirass', 'canleg'], general: 0}],
  ['général trois étoiles', {unites: ['tercio', 'tercio'], general: 3}],
  ['général cinq étoiles, avide', {unites: ['tercio', 'tercio'], general: 5, avide: true}],
  ['garnison de place : 2 compagnies', {unites: ['cgarn', 'cgarn'], garnison: true}],
  ['garnison avec général deux étoiles', {unites: ['cgarn', 'milice'], garnison: true, general: 2}],
  ['compagnie franche', {unites: ['cfranche']}],
  ['armée vide', {unites: []}]]) {
  poser({armees: [a]});
  solde.push({nom, entree: a, attendu: ev('armyUpkeep(S.armies[0])')});
}

// ---- 7. Budget mensuel d'une puissance ----
const budget = [];
const ROYAUME = [{taille: 3, ordre: 50}, {taille: 2, port: true, ordre: 50}, {taille: 2, ordre: 50}, {taille: 1, ordre: 50}, {taille: 1, port: true, ordre: 50}, {taille: 0, ordre: 50}];
const ARMEE = ['piquiers', 'piquiers', 'mousquet', 'mousquet', 'cuirass', 'canleg'];
function b(nom, e, puissance = 'fra') {
  poser(e);
  const r = ev(`income(${JSON.stringify(puissance)})`);
  budget.push({nom, entree: {puissance, ...e}, attendu: {recettes: r.inc, depenses: r.up, solde: r.inc - r.up}});
}
b('royaume de six villes, sans armée', {villes: ROYAUME});
b('une armée en campagne', {villes: ROYAUME, armees: [{unites: ARMEE}]});
b('une armée en campagne avec son général', {villes: ROYAUME, armees: [{unites: ARMEE, general: 2}]});
b('une armée et une garnison', {villes: ROYAUME, armees: [{unites: ARMEE, general: 2}, {unites: ['cgarn', 'cgarn', 'milice'], garnison: true}]});
b('impôt allégé', {villes: ROYAUME, impot: 'bas', armees: [{unites: ARMEE}]});
b('impôt lourd', {villes: ROYAUME, impot: 'haut', armees: [{unites: ARMEE}]});
b('une escadre en mer', {villes: ROYAUME, flottes: [{navires: {vaisseau: 6, fregate: 4, flute: 10}}]});
b('la même escadre au port', {villes: ROYAUME, flottes: [{navires: {vaisseau: 6, fregate: 4, flute: 10}, au_port: true}]});
b('deux armées, une escadre, impôt lourd', {villes: ROYAUME, impot: 'haut',
  armees: [{unites: ARMEE, general: 4}, {unites: ['tercio', 'tercio', 'reitres'], general: 1, avide: true}], flottes: [{navires: {galion: 8, sloop: 3}}]});
b('une ville bloquée et une ville razziée', {villes: [{taille: 3, ordre: 50}, {taille: 2, port: true, ordre: 50, bloquee: true}, {taille: 2, ordre: 50, razziee: true}]});
b('ordre public bas partout', {villes: ROYAUME.map(x => ({...x, ordre: 20}))});
b('une seule bourgade', {villes: [{taille: 1, ordre: 50}], armees: [{unites: ['cfranche']}]});
b('les villes des autres ne comptent pas', {villes: [...ROYAUME, {taille: 3, a: 'esp'}], armees: [{unites: ARMEE}, {a: 'esp', unites: ['tercio'], km: 400}]});
for (const p of ['esp', 'ang', 'hol', 'por', 'sue', 'dan'])
  b(`mêmes villes tenues par ${p} (multiplicateur de 1607)`, {villes: ROYAUME.map(x => ({taille: x.taille, port: x.port, a: p})),
    armees: [{a: p, unites: ARMEE}]}, p);
b('aucune ville', {villes: [], armees: [{unites: ARMEE}]});

// ---- 8. Clôture mensuelle du trésor (formule de daily, bloc 020) ----
const cloture = [[100, 50, 30], [100, 30, 50], [10, 30, 50], [0, 30, 50], [0, 50, 30], [700, 122, 96], [5, 20, 25], [20, 0, 20]]
  .map(([tresor, recettes, depenses]) => {
    const apres = Math.max(0, tresor + recettes - depenses);
    return {nom: `trésor ${tresor}, recettes ${recettes}, dépenses ${depenses}`, entree: {tresor, recettes, depenses},
      attendu: {tresor: apres, solde_impayee: apres === 0 && depenses > recettes}};
  });

publier('economie', {
  revenu_de_base: regle(['011-geographie : n.inc'], 'code', 'Or par mois selon la taille (0 village, 1 bourg, 2 ville, 3 capitale) et le port.', base),
  revenu_de_ville: regle(['019-flottes : townIncome', '057-mecaniques : TAX, ordMul, townIncome'], 'code',
    'Or par mois d’une ville du joueur. Par défaut : taille 2, sans port, impôt ordinaire. km = distance de l’armée à la ville.', ville),
  ordre_cible: regle(['057-mecaniques : ordParts, ordTarget'], 'code',
    'Valeur vers laquelle tend l’ordre public (0 à 100). conquise_depuis en jours.', cible),
  ordre_mensuel: regle(['057-mecaniques : ecoMonthly'], 'code',
    'Ordre après la clôture du mois. La révolte se joue sous 12, sans troupes à 8 km, si le tirage est inférieur à 0,5.', mois),
  unites: regle(['002-regiments : UT, TRAIN, KSPEED', '003-atelier : uCost'], 'code',
    'Prix payé une fois à la levée, solde mensuelle = prix / 12.', unites),
  navires: regle(['019-flottes : SHIP'], 'code', 'Prix et entretien mensuel par navire.', navires),
  solde_d_une_armee: regle(['031-armees : armyUpkeep, genPay, stars'], 'code',
    'Or par mois, arrondi. general = nombre d’étoiles (0 à 5).', solde),
  budget_mensuel: regle(['016-outils : income', '019-flottes : fleetUpkeep', '031-armees : income', '101-scenario-1607 : income, BNW_P.eco'], 'code',
    'Recettes et dépenses du mois. Seules les couches de base, de garnison, de général et du multiplicateur de 1607 sont jouées.', budget),
  cloture_du_tresor: regle(['020-simulation : daily', '031-armees : daily'], 'formule',
    'Le trésor ne descend pas sous zéro ; la solde est impayée si le trésor tombe à zéro avec des dépenses supérieures aux recettes.', cloture),
});
