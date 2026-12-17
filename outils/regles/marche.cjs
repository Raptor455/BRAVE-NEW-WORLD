'use strict';
// Références de la marche : vitesse d'un tronçon, fatigue, trajet complet, neige.
// Voir docs/regles/marche.md.
const {ligne, corps, monde, publier, regle, JOUR_DE} = require('./ancien.cjs');

// L'entourage simulé : ce que les règles lisent autour d'elles.
const E = {terrain: 'plaine', fort: false, solAmi: true, villeAmie: true, arrivees: []};
const ev = monde({
  MONDE: true, E, S: {day: 0, armies: [], gens: [], over: false, cur: null},
  EDGES: [], N: [], NAVQ: [],
  desOf: () => null,
  terrainAt: () => E.terrain,
  coFortCtl: () => E.fort,
  ownerAt: () => (E.solAmi ? 'fra' : 'esp'),
  ownerN: () => (E.villeAmie ? 'fra' : 'esp'),
  latOf: (x, y) => y,
  ME: () => 'fra', log: () => {}, bridgeName: () => '',
  brOnSeg: () => null, arrive: a => E.arrivees.push(a.id),
  tickFleets: () => {}, patrolsMove: () => {}, hostile: () => false,
}, [
  ligne('016', 'const MONTHS='), ligne('016', 'const AN0='), ligne('016', 'function cal(d)'), ligne('016', 'const season='),
  corps('002', 'const UT={'), ligne('002', 'const KSPEED='), corps('002', 'const ROAD={'), ligne('002', 'const SEA_KMD='),
  ligne('011', 'const TERR='),
  ligne('003', 'const uKm='),
  ligne('016', 'function armySpeed(a)'),
  corps('016', 'function legSpeed(a,type,tf,x,y){'),
  // Les couches, dans l'ordre où l'ancien jeu les empile.
  ligne('031', 'const hasTr='), ligne('031', 'const genOf='),
  ligne('031', 'const _legSpeed=legSpeed;', 3),
  ligne('032', 'const CONV_KMD='),
  ligne('032', 'const _legSpeed2=legSpeed;', 4),
  ligne('035', 'const RAID_KM='),
  ligne('035', 'const _legSpeed3=legSpeed;', 2),
  ligne('042', 'const _legSpeed4=legSpeed;', 2),
  ligne('046', 'const _legSpeed8=legSpeed;', 2),
  ligne('058', 'const _legSpeedG=legSpeed;'),
  ligne('123', '{const _ls=legSpeed;'),
  // Fatigue quotidienne : le cœur de la règle du bloc 033, tel quel.
  // L'allure prudente est retirée juste avant le calcul (début de la même boucle, bloc 033).
  "function fatigueJour(a,se){if(a.pace==='prud')a.pace=undefined;" + ligne('033', '    const f0=a.fat||0;let f=f0;', 4) + ';return a.fat}',
  // Neige et altitude.
  ligne('014', 'const SNOW='), ligne('014', 'const HLIM='), ligne('014', 'const SEAS_INV='), ligne('014', 'const seasonAt='),
  corps('014', 'function snowAt(x,y,se){'), ligne('014', 'const hlimAt='), ligne('014', 'const COL_ALT='),
  corps('014', 'function edgeSnow(e,se){'),
  // La boucle de marche d'origine, avec la fatigue pour seule règle quotidienne.
  corps('020', 'function tick(dd){'),
  'function daily(d){for(const a of S.armies)fatigueJour(a,season())}',
]);

const armee = (types, plus = {}) => ({id: 1, side: 'fra', x: 0, y: 0, legs: [], cool: 0,
  units: types.map(t => ({t, men: 1})), ...plus});
const REG = ['piquiers', 'mousquet'], CAV = ['cuirass'], ART = ['piquiers', 'canleg'];

// ---- 1. Vitesse d'un tronçon (km par jour) ----
const vitesse = [];
function v(nom, e) {
  const entree = {unites: REG, type: 'piste', tf: 1, saison: 'Printemps', terrain: 'plaine', ...e};
  ev('S').day = JOUR_DE[entree.saison];
  E.terrain = entree.terrain; E.fort = !!entree.zone_de_fort_ennemi;
  const a = armee(entree.unites, {bag: !!entree.bagages, pace: entree.allure, fat: entree.fatigue || 0,
    mo: entree.ordre, cool: entree.apres_bataille ? 3 : 0, gen: entree.traits ? 1 : null});
  ev('S').gens = entree.traits ? [{id: 1, tr: entree.traits}] : [];
  ev('E').a = a;
  vitesse.push({nom, entree, attendu: ev(`legSpeed(E.a,${JSON.stringify(entree.type)},${entree.tf},1,1)`)});
}
for (const type of ['via', 'route', 'piste', 'chemin', 'col', 'hors', 'detroit', 'mer']) v(`infanterie, ${type}, printemps`, {type});
for (const saison of ['Été', 'Automne', 'Hiver']) for (const type of ['route', 'piste', 'chemin', 'col'])
  v(`infanterie, ${type}, ${saison.toLowerCase()}`, {type, saison});
v('cavalerie seule, piste', {unites: CAV});
v('dragons seuls, piste', {unites: ['dragons']});
v('artillerie : le plus lent règle la colonne', {unites: ART});
v('route en terrain difficile (tf 0,75)', {type: 'route', tf: 0.75});
v('chemin : tf ignoré', {type: 'chemin', tf: 0.75});
v('col : tf ignoré', {type: 'col', tf: 0.55});
for (const terrain of ['foret', 'montagne', 'marais', 'desert']) v(`hors route, ${terrain}`, {type: 'hors', terrain});
v('hors route, forêt, hiver', {type: 'hors', terrain: 'foret', saison: 'Hiver'});
v('bagages', {bagages: true});
v('marche forcée', {allure: 'force'});
v('bagages et marche forcée', {bagages: true, allure: 'force'});
v('fatigue 70 : pas encore ralentie', {fatigue: 70});
v('fatigue 71 : ralentie', {fatigue: 71});
v('bagages, forcée, épuisée, route en hiver', {type: 'route', saison: 'Hiver', bagages: true, allure: 'force', fatigue: 90});
v('ordre avant-garde', {ordre: 'ag'});
v('ordre de nuit', {ordre: 'nuit'});
v('après une bataille', {apres_bataille: true});
v('général bon marcheur', {traits: ['march']});
v('général lent et âgé', {traits: ['lent', 'age']});
v('zone d’un fort ennemi', {zone_de_fort_ennemi: true});
v('mer : aucune couche', {type: 'mer', bagages: true, allure: 'force', fatigue: 90});

// ---- 2. Fatigue quotidienne ----
const fatigue = [];
function f(nom, e) {
  const entree = {fatigue: 0, en_marche: true, type: 'piste', allure: 'norm', saison: 'Printemps', sol_ami: true, ...e};
  E.solAmi = entree.sol_ami; E.villeAmie = entree.halte === 'ville amie';
  ev('E').a = armee(REG, {fat: entree.fatigue, pace: entree.allure === 'norm' ? undefined : entree.allure,
    legs: entree.en_marche ? [{type: entree.type}] : [], at: entree.halte === 'ville amie' ? 0 : null,
    inG: entree.halte === 'garnison',
    camp: entree.halte === 'camp' ? {ok: true} : entree.halte === 'camp en travaux' ? {ok: false} : null});
  fatigue.push({nom, entree, attendu: ev(`fatigueJour(E.a,${JSON.stringify(entree.saison)})`)});
}
for (const type of ['route', 'piste', 'chemin', 'hors', 'col']) f(`un jour de marche, ${type}`, {type});
f('marche forcée, piste', {allure: 'force'});
f('marche forcée, col', {allure: 'force', type: 'col'});
f('hiver chez soi', {saison: 'Hiver'});
f('hiver hors de ses terres', {saison: 'Hiver', sol_ami: false});
f('hiver hors de ses terres, forcée, hors route', {saison: 'Hiver', sol_ami: false, allure: 'force', type: 'hors'});
f('plafond à 100', {fatigue: 96, allure: 'force'});
for (const halte of ['rase campagne', 'camp en travaux', 'camp', 'ville amie', 'garnison'])
  f(`un jour de halte, ${halte}`, {fatigue: 60, en_marche: false, halte});
f('plancher à 0', {fatigue: 5, en_marche: false, halte: 'rase campagne'});
f('allure prudente : retirée avant le calcul, compte comme normale', {allure: 'prud'});

// ---- 3. Trajet complet : la boucle de marche d'origine, à 64 pas par jour ----
const trajets = [];
function t(nom, e) {
  const entree = {unites: REG, depart: 0, allure: 'norm', bagages: true, fatigue: 0, sol_ami: true, ...e};
  const S = ev('S');
  E.solAmi = entree.sol_ami; E.terrain = 'plaine'; E.fort = false; E.arrivees = []; E.villeAmie = false;
  let x = 0;
  const a = armee(entree.unites, {bag: entree.bagages, pace: entree.allure === 'norm' ? undefined : entree.allure,
    fat: entree.fatigue, at: null,
    legs: entree.troncons.map(([km, type, tf]) => ({x: (x += km), y: 0, type, tf: tf == null ? 1 : tf, n: null}))});
  S.day = entree.depart; S.gens = []; S.armies = [a];
  const releves = [];
  let pas = 0;
  while (a.legs.length && pas < 64 * 400) {
    ev('tick(1/64)'); pas++;
    if (pas % 64 === 0 && a.legs.length) releves.push([Math.round(a.x * 1e6) / 1e6, a.fat]);
  }
  trajets.push({nom, entree, attendu: {jours: pas / 64, km: x, fatigue_a_l_arrivee: a.fat || 0,
    position_et_fatigue_chaque_jour: releves}});
}
t('100 km de piste au printemps', {troncons: [[100, 'piste']]});
t('100 km de piste en marche forcée', {troncons: [[100, 'piste']], allure: 'force'});
t('100 km de piste sans bagages', {troncons: [[100, 'piste']], bagages: false});
t('route puis chemin puis col', {troncons: [[60, 'route'], [30, 'chemin'], [12, 'col']]});
t('route puis chemin puis col, forcée', {troncons: [[60, 'route'], [30, 'chemin'], [12, 'col']], allure: 'force'});
t('450 km de route : la fatigue passe 70 et ralentit la colonne', {troncons: [[450, 'route']]});
t('300 km de route en marche forcée', {troncons: [[300, 'route']], allure: 'force'});
t('l’hiver arrive en route (départ le 20 novembre)', {troncons: [[250, 'piste']], depart: 259});
t('200 km de piste en hiver, hors de ses terres', {troncons: [[200, 'piste']], depart: 280, sol_ami: false});
t('cavalerie, 200 km de route', {troncons: [[200, 'route']], unites: CAV});
t('train d’artillerie, 120 km de piste', {troncons: [[120, 'piste']], unites: ART});
t('route en terrain difficile', {troncons: [[80, 'route', 0.75], [40, 'route', 1]]});
t('détroit et hors route', {troncons: [[3, 'detroit'], [25, 'hors']]});
t('départ en milieu de journée', {troncons: [[50, 'piste']], depart: 10.5});
t('colonne déjà fatiguée', {troncons: [[90, 'piste']], fatigue: 68});
t('arrivée à la minute près d’un jour', {troncons: [[34, 'piste']]});
t('étape très courte', {troncons: [[0.2, 'piste']]});
t('quatre tronçons de piste', {troncons: [[10, 'piste'], [10, 'piste'], [10, 'piste'], [10, 'piste']]});
t('automne sur chemin', {troncons: [[70, 'chemin']], depart: 185});
t('été, voie pavée', {troncons: [[180, 'via']], depart: 95});

// ---- 4. Limite des neiges et fermeture des routes ----
const neige = [];
for (const saison of ['Printemps', 'Été', 'Automne', 'Hiver'])
  for (const latitude of [46, 60, 10, -33])
    neige.push({nom: `${saison} à ${latitude}°`, entree: {saison, latitude},
      attendu: {limite_des_neiges_m: ev(`snowAt(0,${latitude},${JSON.stringify(saison)})`),
        plafond_hors_route_m: ev(`hlimAt(0,${latitude},${JSON.stringify(saison)})`)}});
const fermeture = [];
for (const [type, sommet] of [['col', 2083], ['col', 1057], ['route', 1900], ['route', 1700], ['piste', 1750], ['chemin', 1550], ['via', 2100]])
  for (const saison of ['Été', 'Hiver', 'Automne']) {
    ev('N').length = 0; ev('N').push({x: 0, y: 45, col: type === 'col', id: 'essai'}, {x: 0, y: 45});
    ev('E').e = {a: 0, b: 1, type, top: sommet};
    fermeture.push({nom: `${type} à ${sommet} m, ${saison.toLowerCase()}`, entree: {type, sommet_m: sommet, saison, latitude: 45},
      attendu: ev(`edgeSnow(E.e,${JSON.stringify(saison)})`)});
  }

publier('marche', {
  vitesse_troncon: regle(['016-outils : legSpeed, armySpeed', '002-regiments : KSPEED, ROAD', '011-geographie : TERR',
    'couches 031, 032, 035, 042, 046, 058, 123'], 'code',
  'km par jour. Par défaut : piquiers et mousquetaires, piste, tf 1, printemps, plaine, sans bagages.', vitesse),
  fatigue_quotidienne: regle(['033-fatigue-allure-et-camps : daily'], 'code',
    'Fatigue après un jour (0 à 100). Par défaut : fatigue 0, en marche sur piste, allure normale, printemps, chez soi.', fatigue),
  trajet: regle(['020-simulation : tick', 'vitesse_troncon', 'fatigue_quotidienne'], 'code',
    'Boucle de marche d’origine à 64 pas par jour ; troncons = [km, type, tf] ; positions arrondies au millimètre. Par défaut : infanterie avec bagages, départ jour 0.', trajets),
  limite_des_neiges: regle(['014-routes : SNOW, HLIM, snowAt, hlimAt'], 'code',
    'Altitudes en mètres selon la saison du calendrier et la latitude (saisons inversées au sud).', neige),
  route_fermee_par_la_neige: regle(['014-routes : edgeSnow', '002-regiments : ROAD.snow'], 'code',
    'Vrai si le tronçon est fermé. sommet_m = point le plus haut du tronçon.', fermeture),
});
