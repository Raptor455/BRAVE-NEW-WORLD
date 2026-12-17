'use strict';
// Références du ravitaillement : vivres portés, consommation, usure en marche,
// dépôts et villages. Voir docs/regles/ravitaillement.md.
const {ligne, corps, monde, publier, regle, JOUR_DE} = require('./ancien.cjs');

const E = {village: null, rel: 'hostile'};
const ev = monde({
  MONDE: true, E, S: {day: 0, armies: [], gens: [], vil: {}, gold: {fra: 100}, fac: {esp: {}}},
  FAC: {fra: {}, esp: {}}, VIL: {}, N: [],
  latOf: (x, y) => y,
  nearestVillage: () => E.village, vRel: () => E.rel,
  ownerN: () => 'esp', ME: () => 'esp', log: () => {},
}, [
  ligne('016', 'const MONTHS='), ligne('016', 'const AN0='), ligne('016', 'function cal(d)'), ligne('016', 'const season='),
  corps('002', 'const UT={'), corps('002', 'const ROAD={'),
  // Effectifs réels : ×4 (bloc 075), puis l'échelle historique de 1607 (bloc 168).
  ligne('075', 'const MEN_K='), ligne('075', 'function menScale()'), 'menScale()',
  ligne('168', 'const EFF_1607='), ligne('168', 'function effScale()'), 'effScale()',
  ligne('012', 'const VK='), ligne('012', 'const FOOD_DAYS='),
  ligne('012', 'const vSt='), ligne('012', 'function vMut(v)'), ligne('012', 'const vRuined='),
  corps('012', 'function villagesDaily(){'),
  ligne('012', 'const armyFoodMax='), ligne('012', 'function aFood(a)'), ligne('012', 'const foodDays='),
  ligne('012', 'function vTake(v,a,amt)'), ligne('012', 'function vBuy(v,a)'),
  corps('012', 'function armyFoodDaily(a,home,sup){'),
  // Usure quotidienne : la boucle par régiment de daily (bloc 020), telle quelle.
  'function usureJour(a,home,sup,fed,onCol,se,terr){' +
    ligne('020', '    for(const u of a.units){const max=UT[u.t].men;', 4) + '}',
  ligne('031', 'const hasTr='),
  corps('033', 'function lossMul(a,g){'),
  ligne('032', 'const CONV_KMD='), ligne('032', 'const depCap='), ligne('032', 'const depProd='),
  // Rations de campagne du gouvernement de 1607 (bloc 173).
  ligne('014', 'const SEAS_INV='), ligne('014', 'const seasonAt='),
  ligne('173', '  const valides='), ligne('173', '  function hiver(a,d)'), ligne('173', '  function dehors(a)'),
  corps('173', '  function service(f,x,d){'), corps('173', '  function consommation(a,x,d){'),
]);
const S = ev('S');
const armee = (n, plus = {}) => ({id: 1, side: 'fra', x: 0, y: 45, legs: [], units: Array.from({length: n}, () => ({t: 'piquiers', men: 1200})), ...plus});

// ---- 1. Vivres portés ----
const portes = [];
for (const [regiments, bagages, vivres] of [[1, false, null], [2, false, null], [2, true, null], [10, true, null], [40, true, null],
  [10, true, 349], [10, true, 9.9], [10, false, 0], [0, true, null], [3, false, 61]]) {
  E.a = armee(regiments, {bag: bagages, food: vivres == null ? undefined : vivres});
  portes.push({nom: `${regiments} régiments${bagages ? ', bagages' : ''}${vivres == null ? '' : ', ' + vivres + ' rations'}`,
    entree: {regiments, bagages, vivres},
    attendu: {capacite: ev('armyFoodMax(E.a)'), jours_de_vivres: ev('foodDays(E.a)')}});
}

// ---- 2. Consommation d'un jour ----
const conso = [];
function c(nom, e) {
  const entree = {regiments: 10, bagages: true, vivres: 200, situation: 'hors de ses terres', route: null, village: null, ...e};
  S.vil = {}; S.day = 0;
  E.village = entree.village ? {id: 'v', k: entree.village.type, t: 0} : null;
  if (entree.village) { S.vil.v = {f: entree.village.vivres}; E.rel = entree.village.relation; }
  E.a = armee(entree.regiments, {bag: entree.bagages, food: entree.vivres,
    legs: entree.route ? [{type: entree.route}] : [], inG: entree.situation === 'garnison'});
  ev(`armyFoodDaily(E.a,${entree.situation === 'chez soi'},${entree.situation === 'ravitaillée par mer'})`);
  conso.push({nom, entree, attendu: {vivres: E.a.food, village: entree.village ? S.vil.v.f : null, affamee: !!E.a._starve}});
}
c('à l’arrêt hors de ses terres', {});
for (const route of ['via', 'route', 'piste', 'chemin', 'col', 'hors']) c(`en marche, ${route}`, {route});
c('chez soi', {situation: 'chez soi'});
c('chez soi, presque pleine', {situation: 'chez soi', vivres: 340});
c('en garnison', {situation: 'garnison', vivres: 20});
c('ravitaillée par mer', {situation: 'ravitaillée par mer'});
c('ravitaillée par mer, sans bagages, presque pleine', {situation: 'ravitaillée par mer', bagages: false, vivres: 195});
c('dernier jour de vivres', {vivres: 10});
c('plus assez de vivres', {vivres: 4});
c('déjà à zéro', {vivres: 0});
c('une compagnie seule', {regiments: 1, bagages: false, vivres: 20});
c('fourrage en passant, village ennemi', {village: {type: 'village', vivres: 48, relation: 'hostile'}});
c('fourrage en passant sur un chemin', {route: 'chemin', village: {type: 'bourg', vivres: 128, relation: 'hostile'}});
c('fourrage : le village n’a presque rien', {village: {type: 'ferme', vivres: 6, relation: 'neutre'}});
c('pas de fourrage dans ses propres villages', {village: {type: 'village', vivres: 48, relation: 'own'}});
c('pas de fourrage au-dessus de 70 % de vivres', {vivres: 300, village: {type: 'village', vivres: 48, relation: 'hostile'}});

// ---- 3. Ration selon la saison et le train (gouvernement de 1607) ----
const ration = [];
for (const marche of ['normal', 'rapide', 'reserve'])
  for (const [saison, latitude] of [['Été', 45], ['Hiver', 45], ['Hiver', -20], ['Été', -20]]) {
    E.a = armee(4, {y: latitude}); E.x = {marche, lois: [false]};
    ration.push({nom: `train ${marche}, ${saison.toLowerCase()} du calendrier à ${latitude}°`, entree: {train: marche, saison, latitude},
      attendu: ev(`consommation(E.a,E.x,${JOUR_DE[saison]})`)});
  }
const service = [];
for (const [dehors, auFroid, marche, loi] of [[0, 0, 'normal', false], [1, 0, 'normal', false], [5, 0, 'normal', false], [6, 0, 'normal', false],
  [12, 0, 'normal', false], [12, 12, 'normal', false], [12, 5, 'normal', false], [12, 12, 'rapide', false], [12, 0, 'reserve', false],
  [12, 12, 'reserve', false], [12, 12, 'reserve', true], [7, 0, 'normal', true], [40, 40, 'reserve', false]]) {
  // Au jour 270 (hiver du calendrier), les armées placées au sud sont en été.
  S.armies = [armee(auFroid, {at: null, y: 45}), armee(dehors - auFroid, {at: null, y: -20}), armee(9, {inG: true, at: 0})]
    .filter(a => a.units.length);
  E.x = {marche, lois: [loi]};
  service.push({nom: `${dehors} régiments dehors dont ${auFroid} en hiver, train ${marche}${loi ? ', loi d’intendance' : ''}`,
    entree: {regiments_dehors: dehors, dont_en_hiver: auFroid, train: marche, loi_d_intendance: loi},
    attendu: ev('service("fra",E.x,270)')});
}

// ---- 4. Usure d'un jour, hors de ses terres ou au repos chez soi ----
const usure = [];
function u(nom, e) {
  const entree = {hommes: 1200, chez_soi: false, en_marche: true, garnison: false, par_mer: false, nourrie: true, col: false,
    saison: 'Printemps', terrain: 'plaine', ...e};
  E.a = {legs: entree.en_marche ? [{type: entree.col ? 'col' : 'piste'}] : [], inG: entree.garnison, units: [{t: 'piquiers', men: entree.hommes}]};
  ev(`usureJour(E.a,${entree.chez_soi},${entree.par_mer},${entree.nourrie},${entree.col},${JSON.stringify(entree.saison)},${JSON.stringify(entree.terrain)})`);
  usure.push({nom, entree, attendu: E.a.units[0].men});
}
u('printemps, nourrie', {});
u('hiver, nourrie', {saison: 'Hiver'});
u('printemps, affamée', {nourrie: false});
u('hiver, affamée', {saison: 'Hiver', nourrie: false});
u('ravitaillée par mer', {par_mer: true});
u('ravitaillée par mer en hiver', {par_mer: true, saison: 'Hiver'});
u('désert', {terrain: 'desert'});
u('désert, affamée', {terrain: 'desert', nourrie: false});
u('col en été', {col: true, saison: 'Été'});
u('col en hiver', {col: true, saison: 'Hiver'});
u('col en hiver, affamée', {col: true, saison: 'Hiver', nourrie: false});
u('à l’arrêt hors de ses terres', {en_marche: false});
u('en marche chez soi : ni perte ni renfort', {chez_soi: true});
u('au repos chez soi', {hommes: 800, chez_soi: true, en_marche: false});
u('en garnison chez soi', {hommes: 800, chez_soi: true, en_marche: false, garnison: true});
u('au repos chez soi, presque complet', {hommes: 1196, chez_soi: true, en_marche: false});
u('régiment réduit, hiver, affamé', {hommes: 300, saison: 'Hiver', nourrie: false});
u('été, nourrie', {saison: 'Été'});
u('automne, affamée', {saison: 'Automne', nourrie: false});
u('régiment complet déjà chez soi', {chez_soi: true, en_marche: false});

// ---- 5. Multiplicateur d'usure selon l'allure, le camp et la fatigue ----
const multiplicateur = [];
for (const [nom, a, traits] of [
  ['à l’arrêt, reposée', {}, []], ['en marche, reposée', {legs: [1]}, []], ['marche forcée', {legs: [1], pace: 'force'}, []],
  ['marche forcée à l’arrêt : sans effet', {pace: 'force'}, []], ['camp fortifié', {camp: {ok: true}}, []],
  ['camp en travaux', {camp: {ok: false}}, []], ['fatigue 50', {legs: [1], fat: 50}, []], ['fatigue 100', {legs: [1], fat: 100}, []],
  ['marche forcée, fatigue 80', {legs: [1], pace: 'force', fat: 80}, []], ['général endurci', {legs: [1]}, ['dur']],
  ['général endurci, camp, fatigue 40', {camp: {ok: true}, fat: 40}, ['dur']], ['allure prudente', {legs: [1], pace: 'prud'}, []]]) {
  E.a = {legs: [], ...a}; E.g = traits.length ? {tr: traits} : null;
  multiplicateur.push({nom, entree: {en_marche: !!(a.legs || []).length, allure: a.pace || 'norm',
    camp: a.camp ? (a.camp.ok ? 'pret' : 'travaux') : '', fatigue: a.fat || 0, traits}, attendu: ev('lossMul(E.a,E.g)')});
}

// ---- 6. Dépôts ----
const depots = [];
for (const taille of [0, 1, 2, 3]) for (const saison of ['Printemps', 'Été', 'Automne', 'Hiver']) {
  S.day = JOUR_DE[saison];
  depots.push({nom: `ville de taille ${taille}, ${saison.toLowerCase()}`, entree: {taille, saison},
    attendu: {capacite: ev(`depCap({size:${taille}})`), production_par_jour: ev(`depProd({size:${taille}})`)}});
}
const constantes = [
  ['jours de vivres portés par régiment', 'FOOD_DAYS'], ['coefficient des bagages', 'BAG_K'],
  ['vitesse d’un convoi (km par jour)', 'CONV_KMD'], ['charge maximale d’un convoi (rations)', 'CONV_MAX'],
  ['portée d’une ligne de ravitaillement (km)', 'LINE_KM'],
].map(([nom, code]) => ({nom, entree: {}, attendu: ev(code)}));

// ---- 7. Villages : réserve, repousse, achat ----
const villages = [];
for (const type of ['ferme', 'village', 'bourg']) for (const saison of ['Printemps', 'Été', 'Automne', 'Hiver']) {
  S.day = JOUR_DE[saison]; S.vil = {v: {f: 10, q: 1e9}}; ev('VIL').v = {id: 'v', k: type, t: 0};
  ev('villagesDaily()');
  villages.push({nom: `${type}, ${saison.toLowerCase()}`, entree: {type, saison, vivres: 10},
    attendu: {capacite: ev(`VK.${type}.cap`), reserve_de_depart: ev(`VK.${type}.cap*.8`), vivres_le_lendemain: S.vil.v.f}});
}
const achats = [];
for (const [reserve, manque, tresor] of [[48, 200, 100], [128, 55, 100], [48, 0.5, 100], [128, 91, 9], [128, 91, 10], [20, 11, 2], [160, 350, 16]]) {
  S.day = 0; S.vil = {v: {f: reserve}}; S.gold.fra = tresor;
  E.a = armee(10, {bag: true, food: 350 - manque}); E.v = {id: 'v', k: 'bourg', t: 0};
  const cout = ev('vBuy(E.v,E.a)');
  achats.push({nom: `réserve ${reserve}, manque ${manque}, trésor ${tresor}`, entree: {reserve_du_village: reserve, manque, tresor},
    attendu: {cout, vivres_recus: E.a.food - (350 - manque), tresor: S.gold.fra}});
}

publier('ravitaillement', {
  vivres_portes: regle(['012-villages : FOOD_DAYS, armyFoodMax, foodDays'], 'code',
    'Rations = jours-régiment. vivres null = armée pleine.', portes),
  consommation_quotidienne: regle(['012-villages : armyFoodDaily, vTake', '002-regiments : ROAD.food'], 'code',
    'Vivres après un jour. Par défaut : 10 régiments avec bagages, 200 rations, à l’arrêt hors de ses terres, pas de village à 5 km.', conso),
  ration_de_campagne: regle(['173-gouvernement-1607 : consommation, hiver'], 'code',
    'Multiplicateur de la consommation hors de ses terres selon le train choisi et la saison locale.', ration),
  frais_de_train: regle(['173-gouvernement-1607 : service'], 'code',
    'Or par mois pour le train des armées hors de leurs murs.', service),
  usure_quotidienne: regle(['020-simulation : daily'], 'code',
    'Hommes d’un régiment de piquiers (1 200 hommes à effectif plein) après un jour. Par défaut : 1 200 hommes, en marche hors de ses terres, nourri, printemps, plaine.', usure),
  multiplicateur_d_usure: regle(['033-fatigue-allure-et-camps : lossMul', '031-armees : daily'], 'code',
    'Les pertes du jour sont multipliées par ce coefficient (pertes finales = pertes × coefficient).', multiplicateur),
  depots: regle(['032-logistique : depCap, depProd'], 'code', 'Capacité et production quotidienne d’un dépôt, en rations.', depots),
  constantes: regle(['012-villages', '032-logistique'], 'code', 'Constantes lues dans le code d’origine.', constantes),
  villages: regle(['012-villages : VK, vSt, villagesDaily'], 'code',
    'Réserve d’un village et repousse en un jour à partir de 10 rations.', villages),
  achat_au_village: regle(['012-villages : vBuy'], 'code',
    'Achat pour une armée de 10 régiments avec bagages (capacité 350) : 1 or les 10 rations, arrondi au-dessus.', achats),
});
