'use strict';
// Références du mode pays (couronne), temps 1 : les États du royaume (trois ordres,
// autorité, stabilité, privilèges, légitimité), les décisions des États, le budget
// fiscal, les charges d'empire, les buts nationaux et le score. Voir docs/regles/couronne.md.
// Les buts eux-mêmes sont des données : jeu/donnees/1607/buts.json (outils/donnees/extraire.cjs).
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

const PUISSANCES = ['fra', 'ang', 'esp', 'por', 'hol', 'sue', 'dan'];
const E = {proprio: 'fra'};
const S = {day: 0, gold: {}, armies: []};
const N = [], NI = {};
// Le gouvernement (bloc 173) est une seule fermeture : on l'évalue tel quel et
// on ajoute seulement « etats » (la clôture des États) à ce qu'elle exporte.
const conseil = ligne('173', 'const conseil30=(()=>{', 445)
  .replace('return {actif,', 'return {etats,ia,actif,')
  // L'IA passe ses ordres par une fonction locale : on les note avant de les signer.
  .replace("const ordre=(page,action,id='')=>decider(f,{page,action,id,m});", "const ordre=(page,action,id='')=>{E.ordres.push([page,action]);return decider(f,{page,action,id,m})};");
const ev = monde({
  S, N, NI, E, MP: {role: null}, MONTHS: ['mars'],
  bnwOn: () => true, sidesList: () => PUISSANCES, mpdOn: () => false, isHuman: () => true,
  log: () => {}, ME: () => 'fra', ownerN: i => (N[i] ? N[i].o : E.proprio), capOf: () => null,
  comAmer: () => false, MONDE: true,
  // Une armée posée en y > 0 hiverne.
  seasonAt: (x, y) => (y > 0 ? 'Hiver' : 'Printemps'),
}, [
  ligne('016', 'const AN0='), ligne('016', 'function cal(d)'),
  conseil,
  // Charges d'empire (bloc 165) et solde de la milice du royaume (bloc 058).
  ligne('165', 'const EQE_FRANC='), ligne('165', 'const EQG_KM='),
  'let VILLES=0;const eqeVilles=()=>VILLES', ligne('165', 'const eqeTaux='),
  ligne('058', 'const MIL_PAYE='), 'const eqgSolde=u=>u.solde', ligne('165', 'function eqgLoin(side)', 6),
  // Buts et fin (bloc 162). Les mesures (établissements, commerce…) sont posées par chaque cas.
  ligne('162', 'const BUTS_FIN='), corps('162', 'const BZ={'), corps('162', 'const BUTS={'), corps('162', 'const BUTS_V={'),
  ligne('162', 'const butsZone='), ligne('162', 'const butsLL='), corps('162', 'function butsEval(side,o){'),
  ligne('162', 'const butsVerdict='),
  'const M={};const butsEtab=()=>M.compte,butsTraites=()=>M.compte,butsNavires=()=>M.compte;' +
  'const butsCommerce=k=>k===M.moiK?M.moi:(M.autres||{})[k];const BNW_K=[];',
]);
const C = ev('conseil30');

// ---- 1. Les royaumes au printemps 1607 ----
const creation = PUISSANCES.map(p => {
  const x = ev(`conseil30.etat(${JSON.stringify(p)})`);
  return {nom: p, entree: {puissance: p}, attendu: {maison: x.maison, ordres: x.ordres, autorite: x.pouvoir,
    stabilite: x.paix, legitimite: x.legitimite, releve: x.releve}};
});

// Un royaume posé par un cas : valeurs de départ de la France, puis les changements.
function royaume(e) {
  S.day = 30 * (e.mois || 0);
  delete S.conseil30;
  const x = C.etat(e.puissance || 'fra');
  if (e.ordres) x.ordres = [...e.ordres];
  if (e.autorite != null) x.pouvoir = e.autorite;
  if (e.stabilite != null) x.paix = e.stabilite;
  if (e.legitimite != null) x.legitimite = e.legitimite;
  if (e.lois) x.lois = e.lois.map(Boolean);
  if (e.revision) x.revision = [...e.revision];
  if (e.taxe != null) x.taxe = e.taxe;
  if (e.disettes) x.disettes = e.disettes;
  if (e.malades) x.malades = e.malades;
  if (e.regence) x.crise = e.regence;
  if (e.guerre_civile) x.guerre = {ordre: 0, villes: [], force: 72, fin: 99};
  if (e.acte_ce_mois) x.actes.etats = e.mois || 0;
  S.gold = {[e.puissance || 'fra']: e.tresor == null ? 300 : e.tresor};
  return x;
}
const vue = x => ({ordres: x.ordres, autorite: x.pouvoir, stabilite: x.paix, legitimite: x.legitimite,
  lois: x.lois, revision: x.revision, taxe: x.taxe || 0});

// ---- 2. Stabilité visée ----
const cible = [];
const c = (nom, e) => cible.push({nom, entree: e, attendu: C.mouvements(royaume(e)).cible});
c('France en 1607', {});
c('autorité 90', {autorite: 90});
c('autorité 10', {autorite: 10});
c('un ordre à 20', {ordres: [54, 20, 47]});
c('ordres à 80', {ordres: [80, 80, 80]});
c('légitimité 100', {legitimite: 100});
c('légitimité 0', {legitimite: 0});
c('deux villes en disette, une malade', {disettes: 2, malades: 1});
c('disettes et maladies plafonnées à 16', {disettes: 6, malades: 9});
c('régence', {regence: 5});
c('guerre civile', {guerre_civile: true});
c('le pire', {autorite: 0, ordres: [0, 0, 0], legitimite: 0, disettes: 8, regence: 3, guerre_civile: true});
c('le mieux', {autorite: 100, ordres: [100, 100, 100], legitimite: 100});

// ---- 3. Clôture mensuelle des États ----
const clotures = [];
function cl(nom, e) {
  const p = e.puissance || 'fra', x = royaume(e);
  C.etats(p, x, e.mois || 0);
  clotures.push({nom, entree: e, attendu: vue(x)});
}
cl('France, mois 0 (trimestre)', {mois: 0});
cl('France, mois 1 : seule la stabilité bouge', {mois: 1});
cl('Espagne, mois 3', {puissance: 'esp', mois: 3});
cl('Provinces-Unies, mois 6, stabilité basse', {puissance: 'hol', mois: 6, stabilite: 30});
cl('stabilité haute redescend de 3 au plus', {mois: 2, stabilite: 95});
cl('trésor vide', {mois: 3, tresor: 0});
cl('trésor vide hors trimestre', {mois: 4, tresor: 0.5});
cl('un privilège accordé', {mois: 3, lois: [1, 0, 0], ordres: [60, 51, 47]});
cl('trois privilèges', {mois: 6, lois: [1, 1, 1], autorite: 40});
cl('ordres au-dessus du but', {mois: 9, ordres: [90, 90, 90], autorite: 90});
cl('Suède, régence', {puissance: 'sue', mois: 12, regence: 20});
cl('Danemark, guerre civile', {puissance: 'dan', mois: 15, guerre_civile: true});

// ---- 4. Décisions des États ----
const actes = [];
function a(nom, action, e) {
  const p = e.puissance || 'fra', x = royaume(e), m = e.mois || 0, avant = S.gold[p];
  S.conseil30 = {v: 1, dernier: -1, pays: {[p]: x}, villes: {}};
  const choix = C.choix(p, x, 'etats', '', m).find(k => k.k === action);
  const fait = C.decider(p, {page: 'etats', id: '', action, m});
  actes.push({nom, entree: {action, ...e}, attendu: {cout: choix.cout, refus: choix.raison, signe: fait,
    tresor: S.gold[p], depense: avant - S.gold[p], ...vue(x)}});
}
for (const i of [0, 1, 2]) a(`accorder le privilège ${i}`, 'loi' + i, {mois: 2});
a('révoquer un privilège', 'loi1', {mois: 8, lois: [0, 1, 0], revision: [0, 2, 0]});
a('révision en cours', 'loi0', {mois: 4, lois: [1, 0, 0], revision: [7, 0, 0]});
a('révision échue le mois même', 'loi0', {mois: 7, lois: [1, 0, 0], revision: [7, 0, 0]});
a('autorité trop faible pour accorder', 'loi2', {autorite: 7});
a('autorité faible : révoquer reste possible', 'loi2', {autorite: 7, lois: [0, 0, 1]});
a('révoquer sans le trésor', 'loi0', {lois: [1, 0, 0], tresor: 11});
a('bornes à 0 et 100', 'loi2', {ordres: [5, 5, 95], autorite: 9, stabilite: 99});
a('lever une contribution', 'lever', {mois: 5});
a('lever : nouvelle levée trop tôt', 'lever', {mois: 5, taxe: 6});
a('lever : un ordre refuse', 'lever', {ordres: [40, 11, 60]});
a('lever : ordres bas', 'lever', {ordres: [12, 12, 12], stabilite: 5});
a('réunir les États', 'convoquer', {mois: 1});
a('réunir les États sans le trésor', 'convoquer', {tresor: 29});
a('réunir les États sans autorité', 'convoquer', {autorite: 2});
a('un acte déjà signé ce mois', 'convoquer', {mois: 3, acte_ce_mois: true});
a('Angleterre réunit ses États', 'convoquer', {puissance: 'ang', mois: 10, ordres: [97, 97, 97]});

// ---- 5. Budget de la couronne (fisc, frais de campagne, crises) ----
const budget = [];
function b(nom, e) {
  const x = royaume(e);
  S.armies = [];
  for (let k = 0; k < (e.dehors || 0); k++) S.armies.push({side: 'fra', units: [{}], legs: [], at: null, x: 0, y: k < (e.hiver || 0) ? 1 : 0});
  if (e.train) x.marche = e.train;
  const r = C.budget('fra', x, 30 * (e.mois || 0));
  budget.push({nom, entree: e, attendu: {fisc: r.fisc, accord: r.accord, frais: r.frais, crise: r.crise, net: r.net}});
}
b('France en 1607, aucune armée', {});
b('trois privilèges, ordres à 50', {lois: [1, 1, 1], ordres: [50, 50, 50]});
b('trois privilèges, un ordre à 49', {lois: [1, 1, 1], ordres: [50, 49, 50]});
b('charte des métiers seule', {lois: [0, 0, 1]});
b('autorité 74, stabilité 72', {autorite: 74, stabilite: 72});
b('autorité 39, stabilité 39', {autorite: 39, stabilite: 39});
b('régence et guerre civile', {regence: 4, guerre_civile: true});
b('7 régiments en campagne', {dehors: 7});
b('7 régiments dont 3 en hiver', {dehors: 7, hiver: 3});
b('offices héréditaires : frais de moitié', {dehors: 7, hiver: 3, lois: [1, 0, 0]});
b('train allégé : aucun frais', {dehors: 9, train: 'rapide'});
b('magasins mobiles : frais doublés', {dehors: 9, train: 'reserve'});
b('magasins mobiles et offices', {dehors: 11, hiver: 11, train: 'reserve', lois: [1, 0, 0]});

// ---- 5 bis. Train de campagne : consommation de vivres d'une armée isolée ----
const train = [];
for (const t of ['normal', 'rapide', 'reserve']) for (const hiver of [false, true]) {
  const x = royaume({}); x.marche = t;
  train.push({nom: `${t}${hiver ? ', en hiver' : ''}`, entree: {train: t, hiver}, attendu: C.consommation({x: 0, y: hiver ? 1 : 0}, x, 0)});
}
train.push({nom: 'puissance sans gouvernement', entree: {train: null, hiver: true}, attendu: C.consommation({x: 0, y: 1}, null, 0)});

// ---- 5 ter. Décisions de l'IA (rubriques États et Campagne) ----
const ia = [];
function i(nom, e) {
  const p = e.puissance || 'fra', x = royaume(e), m = e.mois || 0;
  if (e.train) x.marche = e.train;
  S.conseil30 = {v: 1, dernier: -1, pays: {[p]: x}, villes: {}};
  E.ordres = [];
  C.ia(p, x, [], m);
  ia.push({nom, entree: e, attendu: {decisions: E.ordres.map(o => o[0] === 'armee' ? 'train_' + o[1] : o[1].replace('loi', 'privilege')),
    tresor: S.gold[p], ...vue(x), train: x.marche}});
}
i('France en 1607, mois 0', {});
i('trésor bas : contribution', {mois: 1, tresor: 25});
i('trésor bas mais stabilité 54', {mois: 1, tresor: 25, stabilite: 54});
i('trésor bas mais un ordre à 34', {mois: 1, tresor: 25, ordres: [34, 60, 60]});
i('trésor 29 et mois 6 : la contribution passe d’abord', {mois: 6, tresor: 29});
i('mois 6, un ordre faible : privilège', {mois: 6, ordres: [54, 40, 47]});
i('mois 6, ordre faible déjà privilégié', {mois: 6, ordres: [54, 40, 47], lois: [0, 1, 0]});
i('mois 6, ordre faible mais autorité 40', {mois: 6, ordres: [54, 40, 47], autorite: 40});
i('mois 7 : pas de privilège hors semestre', {mois: 7, ordres: [54, 40, 47]});
i('mois 12, stabilité 39 : réunir les États', {mois: 12, stabilite: 39, tresor: 101, ordres: [60, 60, 60]});
i('mois 12, stabilité 39, trésor 100', {mois: 12, stabilite: 39, tresor: 100, ordres: [60, 60, 60]});
i('égalité des ordres faibles : le premier', {mois: 6, ordres: [45, 45, 60]});
i('trésor 64 : train allégé', {mois: 3, tresor: 64});
i('hiver qui vient, trésor 251 : magasins mobiles', {mois: 8, tresor: 251});
i('hiver qui vient, trésor 250', {mois: 9, tresor: 250});
i('déjà en train allégé, trésor 64', {mois: 3, tresor: 64, train: 'rapide'});
i('Provinces-Unies, mois 18', {puissance: 'hol', mois: 18, tresor: 400});

// ---- 6. Effet de la stabilité sur l'ordre public d'une ville ----
const ordre = [];
for (const stabilite of [0, 10, 30, 52, 60, 62, 64, 72, 95, 100]) {
  const x = royaume({stabilite});
  S.conseil30 = {v: 1, dernier: -1, pays: {fra: x}, villes: {}};
  ordre.push({nom: `stabilité ${stabilite}`, entree: {stabilite}, attendu: C.ordre({i: 0, id: 'v0'})});
}
for (const [stabilite, dedans] of [[62, true], [62, false], [30, true]]) {
  const x = royaume({stabilite, guerre_civile: true});
  x.guerre.villes = dedans ? ['v0'] : ['v9'];
  S.conseil30 = {v: 1, dernier: -1, pays: {fra: x}, villes: {}};
  ordre.push({nom: `stabilité ${stabilite}, ville ${dedans ? 'soulevée' : 'fidèle'}`, entree: {stabilite, ville_soulevee: dedans},
    attendu: C.ordre({i: 0, id: 'v0'})});
}

// ---- 7. Charges d'empire : administration et garnisons lointaines ----
const administration = [];
for (const [villes, recettes] of [[1, 50], [15, 120], [16, 120], [30, 300], [60, 400], [107, 1200], [135, 1200], [300, 900]]) {
  ev(`VILLES=${villes}`);
  const taux = ev('eqeTaux("esp")');
  administration.push({nom: `${villes} villes, ${recettes} or de recettes`, entree: {villes, recettes},
    attendu: {taux, charge: Math.round(recettes * taux)}});
}
const garnisons = [];
function g(nom, armees) {
  N.length = 0; N.push({i: 0, x: 0, y: 0, o: 'esp'});
  ev('capOf=()=>0');
  S.armies = armees.map(r => ({side: 'esp', x: r.km, y: 0, inG: !!r.garnison,
    units: r.soldes.map(s => ({gm: s.milice !== false, solde: s.solde == null ? s : s.solde}))}));
  garnisons.push({nom, entree: {armees: armees}, attendu: ev('eqgLoin("esp")')});
}
g('aucune troupe', []);
g('milice à 800 km : pas encore lointaine', [{km: 800, garnison: true, soldes: [240]}]);
g('milice en garnison à 801 km', [{km: 801, garnison: true, soldes: [240]}]);
g('milice en campagne à 2000 km', [{km: 2000, soldes: [240, 240, 360]}]);
g('troupe réglée : pas de supplément', [{km: 5000, garnison: true, soldes: [{solde: 600, milice: false}]}]);
g('trois places outre-mer', [{km: 6000, garnison: true, soldes: [240, 240]}, {km: 1200, garnison: true, soldes: [480]},
  {km: 6500, soldes: [240, {solde: 600, milice: false}]}]);

// ---- 8. Buts nationaux : part accomplie d'un but ----
const BUTS = ev('BUTS'), BZ = ev('BZ');
const M = ev('M');
const sortes = [];
function but(nom, p, id, mesure) {
  const o = BUTS[p].o.find(x => x.id === id);
  Object.keys(M).forEach(k => delete M[k]);
  N.length = 0; Object.keys(NI).forEach(k => delete NI[k]);
  if (mesure.compte != null) M.compte = mesure.compte;
  if (o.k === 'lieux') o.ids.forEach((lid, i) => {
    if (i >= (mesure.existants == null ? o.ids.length : mesure.existants)) return;
    NI[lid] = N.length; N.push({i: N.length, id: lid, o: i < mesure.tenus ? p : 'xxx'});
  });
  if (o.k === 'garder') {
    const z = BZ[o.z][0], lon = (z[0] + z[1]) / 2, lat = (z[2] + z[3]) / 2;
    for (let i = 0; i < mesure.d_origine; i++) N.push({i, o0: p, lon, lat, o: i < mesure.tenus ? p : 'xxx'});
    N.push({i: N.length, o0: p, lon: 170, lat: 0, o: p});   // hors de la zone : ne compte pas
  }
  if (o.k === 'commerce' || o.k === 'premier') { M.moiK = p; M.moi = mesure.or; M.autres = {}; }
  if (o.k === 'premier') {
    (mesure.autres || []).forEach((v, i) => { M.autres['r' + i] = v; });
    ev('BNW_K.length=0;BNW_K.push(' + JSON.stringify(p) + (mesure.autres || []).map((v, i) => `,"r${i}"`).join('') + ')');
    ev('sidesList=()=>BNW_K');
  }
  const r = ev(`butsEval(${JSON.stringify(p)},BUTS.${p}.o.find(x=>x.id===${JSON.stringify(id)}))`);
  sortes.push({nom, entree: {puissance: p, but: id, mesure}, attendu: {part: r.p, texte: r.t}});
}
but('établissements : 4 sur 6', 'fra', 'nfrance', {compte: 4});
but('établissements : 9 sur 6', 'fra', 'nfrance', {compte: 9});
but('établissements : aucun', 'por', 'sacramento', {compte: 0});
but('lieux : 2 sur 3', 'fra', 'precarre', {tenus: 2});
but('lieux : 6 sur 6', 'esp', 'couronnes', {tenus: 6});
but('lieux : il en faut 5 sur 6', 'por', 'afrique', {tenus: 4});
but('lieux : un lieu absent de la carte', 'hol', 'comptoirs', {tenus: 1, existants: 1});
but('garder : 9 sur 10', 'esp', 'indes', {d_origine: 10, tenus: 9});
but('garder : 8 sur 10', 'esp', 'indes', {d_origine: 10, tenus: 8});
but('garder tout : 7 sur 8', 'hol', 'republique', {d_origine: 8, tenus: 7});
but('commerce : 640 sur 1000', 'ang', 'negoce', {or: 640});
but('commerce : 7000 sur 6000', 'esp', 'argent', {or: 7000});
but('premier : devant les autres', 'hol', 'rouliers', {or: 900, autres: [500, 800]});
but('premier : derrière', 'hol', 'rouliers', {or: 400, autres: [500, 800]});
but('premier : à égalité', 'hol', 'rouliers', {or: 800, autres: [800, 300]});
but('premier : personne ne commerce', 'hol', 'rouliers', {or: 0, autres: [0]});
but('traités : 3 sur 5', 'fra', 'paix', {compte: 3});
but('flotte : 12 sur 30', 'ang', 'mers', {compte: 12});

// ---- 9. Score et verdict ----
const score = [[0, 0, 0, 0, 0], [1, 1, 1, 1, 1], [1, 1, 1, 0.5, 0.25], [1, 1, 1, 0.55, 0.7], [1, 1, 0.25, 0, 0],
  [0.4, 0.6, 0.5, 0.75, 0], [1, 0.9, 0.6, 0.33, 0.4], [1, 1, 1, 1, 0.25], [1, 1, 0.5, 0, 0], [0.3, 0.3, 0.3, 0.3, 0.025]]
  .map(parts => {
    const s = Math.round(parts.reduce((t, p) => t + 20 * p, 0));
    return {nom: parts.join(' · '), entree: {parts}, attendu: {score: s, verdict: ev(`butsVerdict(${s})`)}};
  });

publier('couronne', {
  royaumes_1607: regle(['173-gouvernement-1607 : royaumes, creer'], 'code',
    'Maison, appui des trois ordres (noblesse, clergé, bourgeoisie), autorité, stabilité, légitimité et mois de la relève au printemps 1607.', creation),
  stabilite_visee: regle(['173-gouvernement-1607 : mouvements'], 'code',
    'Valeur vers laquelle tend la stabilité (0 à 100). Valeurs de départ de la France, puis les changements du cas. regence = mois de fin de la régence.', cible),
  cloture_des_etats: regle(['173-gouvernement-1607 : etats'], 'code',
    'Le royaume après la clôture du mois. Les ordres et l’autorité bougent d’un point vers leur but les mois multiples de 3. tresor = or au moment de la clôture.', clotures),
  decisions_des_etats: regle(['173-gouvernement-1607 : choix (rubrique « États »), decider'], 'code',
    'Accorder ou révoquer un privilège (loi0 offices héréditaires, loi1 dîme des hospices, loi2 charte des métiers), lever une contribution, réunir les États. Trésor 300 sauf mention.', actes),
  budget_de_la_couronne: regle(['173-gouvernement-1607 : budget, service'], 'code',
    'Solde fiscal du mois, hors recettes des villes. dehors = régiments en campagne hors du royaume, hiver = ceux qui hivernent, train = normal, rapide ou reserve.', budget),
  train_de_campagne: regle(['173-gouvernement-1607 : campagnes, consommation'], 'code',
    'Multiplicateur des vivres consommés par une armée en campagne selon le train choisi par la couronne et l’hiver.', train),
  decisions_de_l_ia: regle(['173-gouvernement-1607 : ia (rubriques États et Campagne)'], 'code',
    'Ordres tentés par une couronne de l’ordinateur à la clôture du mois, dans l’ordre, puis le royaume, le trésor et le train après signature. Sans disette, colonie, complot ni succession.', ia),
  ordre_public_par_la_stabilite: regle(['173-gouvernement-1607 : ordre'], 'code',
    'Points ajoutés à l’ordre public d’une ville du royaume selon la stabilité (sans disette, fièvre ni soulèvement local).', ordre),
  administration_de_l_empire: regle(['165-equilibre-empire : EQE_FRANC, EQE_PAR, EQE_MAX, eqeTaux, income'], 'code',
    'Part des recettes mangée par l’administration selon le nombre de villes tenues, et charge mensuelle en or.', administration),
  garnisons_lointaines: regle(['165-equilibre-empire : EQG_KM, EQG_LOIN, eqgLoin', '058 : MIL_PAYE'], 'code',
    'Supplément de solde par mois des milices à plus de 800 km de la capitale. soldes = solde annuelle de chaque unité (milice sauf mention). x = or, k = troupes concernées.', garnisons),
  part_d_un_but: regle(['162-buts-et-fin : BUTS, BZ, butsEval'], 'code',
    'Part accomplie (0 à 1) et texte du but. La mesure (établissements, lieux tenus, commerce annuel…) vient des autres domaines.', sortes),
  score_et_verdict: regle(['162-buts-et-fin : butsEtat, BUTS_SEUILS, butsVerdict'], 'code',
    'Chaque but vaut 20 points au prorata ; score arrondi. Triomphe à 85, victoire à 70, paix honorable à 45.', score),
});
