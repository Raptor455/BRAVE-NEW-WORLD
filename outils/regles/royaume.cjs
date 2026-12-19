'use strict';
// Références des règles du royaume absentes de Godot (fil T8 du rattrapage V250) :
// les habitants des provinces (disette, épidémie, refuge, secours, lazaret).
// L'outre-mer (contestation, sécession) est porté à part : simulation/possessions.gd.
// Voir docs/regles/royaume.md.
// Tout vient du gouvernement de 1607 (bloc 173, conseil30), évalué tel quel ; on
// ajoute seulement à ce qu'il exporte les fonctions internes qu'on veut mesurer.
const {ligne, monde, publier, regle} = require('./ancien.cjs');

const PUISSANCES = ['fra', 'ang', 'esp', 'por', 'hol', 'sue', 'dan'];
const E = {cap: null, notes: []};
const S = {day: 0, gold: {}, armies: [], own: {}};
const N = [], NI = {};
const conseil = ligne('173', 'const conseil30=(()=>{', 445)
  .replace('return {actif,', 'return {interieur,population,habitants,succession,intrigues,indices,faible,creer,registre,peuples,actif,');
const ev = monde({
  S, N, NI, E, MP: {role: null}, territoryDirty: false,
  bnwOn: () => true, sidesList: () => PUISSANCES, mpdOn: () => false, isHuman: () => true,
  log: t => E.notes.push(t), ME: () => 'fra', ownerN: i => (N[i] ? N[i].o : 'fra'), capOf: () => E.cap,
  comAmer: n => !!(n && n.amer), popMax: () => 1000, MONDE: true,
  seasonAt: () => 'Printemps', atWar: (a, b) => (E.guerres || []).includes(b), relOf: (a, b) => (E.allies || []).includes(b) ? 'allie' : 'paix',
  iaVilles: () => ['x'], sideName: f => f,
  cours23: {traite: (a, b) => (E.traites || []).includes(b) ? {} : null, souvenir: (a, b, nom, op, foi, duree) => E.souvenirs.push([a, b, nom, op, foi, duree])},
}, [ligne('016', 'const MONTHS='), ligne('016', 'const AN0='), ligne('016', 'function cal(d)'), conseil]);
const C = ev('conseil30');

// Un royaume posé par un cas : celui de la puissance au mois 0, puis les changements.
const CHAMPS = {stabilite: 'paix', autorite: 'pouvoir', regence: 'crise'};
function royaumePose(p, e) {
  const x = C.creer(p, 0);
  for (const [k, v] of Object.entries(e.royaume || {})) x[CHAMPS[k] || k] = Array.isArray(v) ? [...v] : (v && typeof v === 'object' ? JSON.parse(JSON.stringify(v)) : v);
  x.journal = [];
  return x;
}
const vueMaison = x => ({ordres: x.ordres, autorite: x.pouvoir, stabilite: x.paix, legitimite: x.legitimite, regence: x.crise,
  candidat: x.candidat, alliance: x.alliance, dot: x.dot, mandat: x.mandat, releve: x.releve, complot: x.complot,
  meneur: x.meneur, treve: x.treve, guerre: x.guerre, enquete: x.enquete, note: x.journal[0]?.texte || ''});
// Une ville : {id, size, port, i, amer}. z : sa fiche du registre civil.
function poser(villes) {
  N.length = 0;
  for (const k of Object.keys(NI)) delete NI[k];
  villes.forEach((v, i) => {
    const n = {id: v.id, n: v.id, size: v.taille ?? 1, port: !!v.port, i: v.i ?? i, o: v.maitre || 'fra', amer: !!v.amerique};
    N[n.i] = n; NI[n.id] = n.i;
  });
}
const fiche = z => ({pop: z.pop, faim: z.faim, fievre: z.fievre, entrees: z.entrees, sorties: z.sorties, deces: z.deces,
  liberte: z.liberte, rupture: z.rupture, statut: z.statut, maitre: z.maitre});
// Fiche d'une ville au départ, avec les changements du cas.
function fichePosee(n, e) {
  return Object.assign({maitre: 'fra', pop: C.peuples(n), faim: 0, fievre: 0, secours: 0, lazaret: 0,
    entrees: 0, sorties: 0, deces: 0, statut: 'direct', liberte: 20, rupture: 0, foire: 0}, e || {});
}

// ---- 1. Une ville d'Europe à la clôture : faim, fièvre, décès, croissance ----
const interieur = [];
function vi(nom, e) {
  const v = Object.assign({id: 'a', taille: 1}, e.ville);
  poser([v]);
  const n = N[v.i ?? 0];
  S.siege = e.siege ? {a: 1} : {};
  S.marches22 = {villes: {a: {side: 'fra', manque: [e.manque ? 3 : 0]}}};
  S.pop = {};
  const z = fichePosee(n, e.z);
  const trouble = !!C.interieur(n, z, e.mois || 0);
  interieur.push({nom, entree: e, attendu: {trouble, recrues: S.pop.a ?? null, ...fiche(z)}});
}
vi('ville calme, hors trimestre', {mois: 1});
vi('ville calme, trimestre : +0,2 %', {mois: 3});
vi('grande ville calme, trimestre', {mois: 6, ville: {taille: 3}});
vi('manque de grains : faim +1', {mois: 1, manque: true});
vi('faim 4 sans manque : −2', {mois: 2, z: {faim: 4}});
vi('manque et soupes : la faim baisse', {mois: 2, manque: true, z: {faim: 3, secours: 4}});
vi('soupes échues le mois même', {mois: 4, manque: true, z: {faim: 1, secours: 4}});
vi('siège : faim +1', {mois: 1, siege: true, z: {faim: 5}});
vi('faim plafonnée à 6, décès', {mois: 5, manque: true, z: {faim: 6, pop: 3000}});
vi('fièvre en cours : décès, −1 mois', {mois: 1, z: {fievre: 3}});
vi('fièvre et lazaret : −3 mois', {mois: 1, z: {fievre: 2, lazaret: 3}});
vi('fièvre et faim : deux mortalités', {mois: 1, manque: true, z: {fievre: 2, faim: 3, pop: 9000}});
// Le foyer : (i·31 + m·13) % 241 = 0 dans un port ; % 19 si la ville a faim.
vi('port, pas de foyer ce mois', {mois: 2, ville: {port: true, i: 5}});
vi('port, foyer ce mois', {mois: 76, ville: {port: true, i: 7}});
vi('ville affamée, foyer ce mois', {mois: 21, manque: true, ville: {i: 1}, z: {faim: 2}});
vi('ville affamée, lazaret : pas de foyer', {mois: 21, manque: true, ville: {i: 1}, z: {faim: 2, lazaret: 24}});
vi('ville sans port ni faim : jamais de foyer', {mois: 76, ville: {i: 7}});
vi('plancher à un quart des habitants', {mois: 1, manque: true, z: {faim: 6, fievre: 2, pop: 901}});
vi('plafond au double, croissance bornée', {mois: 3, ville: {taille: 0}, z: {pop: 2399}});
vi('perte de dix habitants : une recrue de moins', {mois: 1, z: {fievre: 1, pop: 3600}});

// ---- 2. Les villes d'une couronne : refuge et départs ----
const habitants = [];
function vh(nom, e) {
  poser(e.villes);
  S.siege = {}; S.marches22 = {villes: {}}; S.pop = {};
  for (const v of e.villes) {
    if (v.siege) S.siege[v.id] = 1;
    S.marches22.villes[v.id] = {side: 'fra', manque: [v.manque ? 2 : 0]};
  }
  const x = C.creer('fra', 0);
  x.accueil = e.accueil || '';
  const R = {villes: {}};
  S.conseil30 = {v: 1, dernier: -1, pays: {}, villes: {}};
  for (const v of e.villes) if (v.z) S.conseil30.villes[v.id] = fichePosee(N[NI[v.id]], v.z);
  E.notes = []; x.journal = [];
  C.habitants('fra', x, N.filter(Boolean), R, e.mois || 1);
  const villes = {};
  for (const [id, z] of Object.entries(R.villes)) villes[id] = fiche(z);
  habitants.push({nom, entree: e, attendu: {flux: x.flux, pertes: x.pertes, malades: x.malades, disettes: x.disettes,
    accueil: x.accueil, note: x.journal[0]?.texte || '', villes}});
}
vh('aucune ville en peine', {villes: [{id: 'a', taille: 2}, {id: 'b', taille: 1}]});
vh('une ville affamée part vers la plus grande', {villes: [{id: 'a', taille: 1, manque: true, z: {faim: 2}}, {id: 'b', taille: 3}, {id: 'c', taille: 2}]});
vh('faim légère : 0,3 % partent', {villes: [{id: 'a', taille: 2, manque: true}, {id: 'b', taille: 2}]});
vh('refuge désigné : 240 places', {accueil: 'c', villes: [{id: 'a', taille: 3, manque: true, z: {faim: 3}}, {id: 'b', taille: 3}, {id: 'c', taille: 1}]});
vh('refuge sans désignation : 60 places', {villes: [{id: 'a', taille: 3, manque: true, z: {faim: 3}}, {id: 'b', taille: 1}]});
vh('refuge assiégé : repli sur une autre', {accueil: 'b', villes: [{id: 'a', taille: 2, manque: true, z: {faim: 3}}, {id: 'b', taille: 3, siege: true}, {id: 'c', taille: 0}]});
vh('aucune ville pour accueillir', {villes: [{id: 'a', taille: 2, manque: true, z: {faim: 2}}, {id: 'b', taille: 1, siege: true}]});
vh('refuge plein : personne ne part', {villes: [{id: 'a', taille: 2, manque: true, z: {faim: 3}}, {id: 'b', taille: 0, z: {pop: 2400}}]});
vh('deux villes en peine se partagent les places', {villes: [{id: 'a', taille: 3, manque: true, z: {faim: 3}}, {id: 'b', taille: 3, z: {fievre: 2}}, {id: 'c', taille: 2}]});
vh('refuge désigné perdu : effacé', {accueil: 'z', villes: [{id: 'a', taille: 1}, {id: 'b', taille: 1}]});
vh('les villes d’Amérique ne comptent pas', {villes: [{id: 'a', taille: 2, amerique: true, manque: true, z: {faim: 4}}, {id: 'b', taille: 1}]});
vh('fiche d’un autre maître : repart de la taille', {villes: [{id: 'a', taille: 1, z: {maitre: 'esp', pop: 900, faim: 3, fievre: 1}}, {id: 'b', taille: 2}]});

// ---- 3. Actes des provinces ----
const actes = [];
function va(nom, page, action, e) {
  const v = Object.assign({id: 'a', taille: 2}, e.ville);
  poser([v]);
  const n = N[0], m = e.mois || 0;
  S.day = 30 * m; S.siege = e.siege ? {a: 1} : {};
  S.gold = {fra: e.tresor ?? 300};
  const x = C.creer('fra', 0);
  if (e.lois) x.lois = e.lois.map(Boolean);
  if (e.accueil) x.accueil = e.accueil;
  if (e.acte_ce_mois) x.actes[page] = m;
  x.journal = [];
  S.conseil30 = {v: 1, dernier: -1, pays: {fra: x}, villes: {a: fichePosee(n, e.z)}};
  const choix = C.choix('fra', x, page, 'a', m);
  const k = choix.find(a => a.k === action);
  const signe = C.decider('fra', {page, id: 'a', action, m});
  const z = S.conseil30.villes.a;
  actes.push({nom, entree: {page, action, ...e}, attendu: {actions: choix.map(a => a.k), cout: k ? k.cout : null,
    refus: k ? k.raison : null, signe, tresor: S.gold.fra, accueil: x.accueil, autorite: x.pouvoir,
    secours: z.secours, lazaret: z.lazaret, statut: z.statut, liberte: z.liberte, rupture: z.rupture, foire: z.foire}});
}
va('ouvrir un refuge', 'province', 'accueil', {mois: 2});
va('refuge déjà désigné', 'province', 'accueil', {accueil: 'a'});
va('refuge dans une ville assiégée', 'province', 'accueil', {siege: true});
va('financer les soupes', 'province', 'ble', {mois: 4});
va('soupes : dîme des hospices, moitié prix', 'province', 'ble', {lois: [0, 1, 0]});
va('soupes en cours', 'province', 'ble', {mois: 4, z: {secours: 6}});
va('soupes pendant un siège', 'province', 'ble', {siege: true});
va('ouvrir un lazaret', 'province', 'soins', {mois: 7});
va('lazaret : dîme des hospices', 'province', 'soins', {lois: [0, 1, 0]});
va('lazaret déjà ouvert', 'province', 'soins', {mois: 2, z: {lazaret: 3}});
va('lazaret sans le trésor', 'province', 'soins', {tresor: 23});
va('un acte déjà signé ce mois', 'province', 'ble', {mois: 1, acte_ce_mois: true});

// ---- 4. Ordre public local et production ----
const local = [];
function vl(nom, e) {
  poser([{id: 'a', taille: 1, amerique: !!e.amerique}]);
  const n = N[0];
  S.day = 30 * (e.mois || 0);
  S.conseil30 = {v: 1, dernier: -1, pays: {fra: Object.assign(C.creer('fra', 0), {paix: e.stabilite ?? 62})},
    villes: e.z ? {a: fichePosee(n, e.z)} : {}};
  if (e.guerre_villes) S.conseil30.pays.fra.guerre = {ordre: 0, villes: ['a'], force: 50, fin: 9};
  const f = C.facteurs(n, 30 * (e.mois || 0));
  local.push({nom, entree: e, attendu: {ordre: C.ordre(n), facteurs: f}});
}
vl('ville sans fiche, stabilité 62', {});
vl('stabilité 95 : +7', {stabilite: 95});
vl('stabilité 0 : −10 (borne)', {stabilite: 0});
vl('faim 2 : −5', {z: {faim: 2}});
vl('faim 1 : rien', {z: {faim: 1}});
vl('fièvre : −4, production −18 %', {z: {fievre: 2}});
vl('ville tenue par la guerre civile : −20', {guerre_villes: true});
vl('population au double : besoin ×1,2', {mois: 2, z: {pop: 7200, lazaret: 4, secours: 2}});
vl('population au quart : besoin ×0,8', {z: {pop: 900}});
vl('fiche d’un autre maître : ignorée', {z: {maitre: 'esp', faim: 4}});

// ---- 5. Succession et régence ----
const succession = [];
function su(nom, e) {
  const p = e.puissance || 'fra', m = e.mois || 0;
  S.gold = {[p]: e.tresor ?? 300};
  E.allies = e.allies || []; E.traites = e.traites || []; E.guerres = e.guerres || []; E.souvenirs = [];
  const x = royaumePose(p, e);
  C.succession(p, x, m);
  succession.push({nom, entree: e, attendu: {...vueMaison(x), tresor: S.gold[p], souvenirs: E.souvenirs}});
}
su('rien à faire', {mois: 10});
su('un an avant la relève', {mois: 84});
su('relève sans candidat : régence', {mois: 96});
su('ligne directe soutenue', {mois: 96, royaume: {candidat: 'direct', legitimite: 55, ordres: [54, 51, 47]}});
su('ligne directe à 104 points : régence', {mois: 96, royaume: {candidat: 'direct', legitimite: 50, ordres: [54, 51, 47]}});
su('branche cadette par la bourgeoisie', {mois: 96, royaume: {candidat: 'cadet', legitimite: 60, ordres: [30, 51, 47]}});
su('garantie familiale et héritage', {mois: 96, allies: ['esp'], royaume: {candidat: 'direct', legitimite: 40, alliance: 'esp', dot: 75}});
su('garantie rompue par la guerre', {mois: 50, guerres: ['esp'], allies: ['esp'], royaume: {alliance: 'esp', dot: 75, legitimite: 60}});
su('garantie tenue par un traité', {mois: 50, traites: ['ang'], royaume: {alliance: 'ang', dot: 75}});
su('garantie sans alliance ni traité : rompue', {mois: 50, royaume: {alliance: 'ang', dot: 75, legitimite: 10}});
su('fin de la régence', {mois: 40, royaume: {regence: 40, legitimite: 20}});
su('régence en cours', {mois: 39, royaume: {regence: 40, legitimite: 20}});
su('Provinces-Unies : relève tous les quatre ans', {puissance: 'hol', mois: 48, royaume: {candidat: 'cadet', legitimite: 50}});
su('après une relève réussie, mandat 2', {mois: 180, royaume: {releve: 180, mandat: 2, candidat: 'direct', legitimite: 70}});

// ---- 6. Complot et guerre civile ----
const intrigues = [];
function ig(nom, e) {
  const p = 'fra', m = e.mois || 0;
  poser(e.villes || []);
  S.day = 30 * m; S.siege = {}; S.armies = [];
  for (const v of e.villes || []) {
    if (v.siege) S.siege[v.id] = 1;
    if (v.tenue) S.armies.push({side: p, units: [{}], legs: [], at: NI[v.id]});
  }
  E.cap = e.capitale != null ? NI[e.capitale] : null;
  S.own = {}; for (const v of e.villes || []) S.own[v.id] = p;
  S.gold = {[p]: 300};
  const x = royaumePose(p, e);
  S.conseil30 = {v: 1, dernier: -1, pays: {[p]: x}, villes: {}};
  for (const n of N.filter(Boolean)) S.conseil30.villes[n.id] = fichePosee(n);
  C.intrigues(p, x, N.filter(Boolean), m);
  intrigues.push({nom, entree: e, attendu: {...vueMaison(x), perdues: Object.keys(S.own).filter(id => S.own[id] === null)}});
}
const trois = [{id: 'a', taille: 1}, {id: 'b', taille: 3}, {id: 'c', taille: 2}, {id: 'd', taille: 2}];
ig('royaume calme : complot −3', {royaume: {complot: 10}});
ig('complot ne descend pas sous 0', {royaume: {complot: 2}});
ig('stabilité basse et ordre faible : +11', {royaume: {complot: 20, stabilite: 30, ordres: [54, 30, 47]}});
ig('régence, disettes, autorité forte : +11', {royaume: {complot: 50, regence: 9, disettes: 3, autorite: 80}});
ig('complot franchit 60 : avis', {royaume: {complot: 55, stabilite: 30}});
ig('complot à 90 : guerre civile', {villes: trois, royaume: {complot: 85, stabilite: 30}});
ig('guerre civile : villes tenues en dernier', {villes: [{id: 'a', taille: 3, tenue: true}, {id: 'b', taille: 1}, {id: 'c', taille: 2}, {id: 'd', taille: 2, siege: true}, {id: 'e', taille: 3}], capitale: 'e', royaume: {complot: 95, ordres: [20, 51, 47]}});
ig('complot à 90 pendant la trêve', {mois: 5, villes: trois, royaume: {complot: 95, treve: 8}});
ig('complot à 90 sans ville', {villes: [], royaume: {complot: 95}});
ig('guerre : force −12 par ville tenue', {mois: 2, villes: [{id: 'a', taille: 1, tenue: true}, {id: 'b', taille: 1}], royaume: {stabilite: 30, guerre: {ordre: 1, villes: ['a', 'b'], force: 72, fin: 6}}});
ig('guerre : stabilité 50, −6', {mois: 2, villes: trois, royaume: {stabilite: 55, guerre: {ordre: 1, villes: ['a', 'b'], force: 40, fin: 6}}});
ig('guerre : aucune ville tenue, stabilité basse, +4', {mois: 2, villes: trois, royaume: {stabilite: 30, guerre: {ordre: 0, villes: ['a', 'b'], force: 60, fin: 6}}});
ig('guerre : force à zéro, paix et trêve', {mois: 3, villes: [{id: 'a', taille: 1, tenue: true}], royaume: {stabilite: 60, guerre: {ordre: 0, villes: ['a'], force: 10, fin: 6}}});
ig('guerre : les villes perdues sortent de la liste', {mois: 3, villes: [{id: 'b', taille: 1}], royaume: {stabilite: 30, guerre: {ordre: 0, villes: ['a', 'b'], force: 50, fin: 6}}});
ig('guerre : échéance, une ville non tenue fait sécession', {mois: 6, villes: [{id: 'a', taille: 1, tenue: true}, {id: 'b', taille: 1}], royaume: {stabilite: 30, autorite: 60, guerre: {ordre: 2, villes: ['a', 'b'], force: 70, fin: 6}}});
ig('guerre : échéance, toutes tenues', {mois: 6, villes: [{id: 'a', taille: 1, tenue: true}, {id: 'b', taille: 1, tenue: true}], royaume: {stabilite: 30, guerre: {ordre: 2, villes: ['a', 'b'], force: 99, fin: 6}}});

// ---- 7. Renseignements : rumeurs et enquête ----
const indices = [];
function ind(nom, e) {
  const x = royaumePose('fra', e);
  indices.push({nom, entree: e, attendu: C.indices(x, e.mois || 0)});
}
ind('rumeurs, complot 0', {});
ind('rumeurs, complot 55, mois 7', {mois: 7, royaume: {complot: 55}});
ind('rumeurs, complot 100, mandat 2', {mois: 3, royaume: {complot: 100, mandat: 2}});
ind('enquête de moins de trois mois', {mois: 5, royaume: {complot: 70, enquete: {m: 3, ordre: 1, valeur: 64}}});
ind('enquête trop ancienne', {mois: 6, royaume: {complot: 70, enquete: {m: 3, ordre: 1, valeur: 64}}});
ind('guerre civile déclarée', {royaume: {guerre: {ordre: 2, villes: [], force: 50, fin: 9}}});

// ---- 8. Actes de la maison et des renseignements ----
const actesMaison = [];
function am(nom, page, action, e) {
  const p = e.puissance || 'fra', m = e.mois || 0, id = e.id || '';
  S.day = 30 * m; S.gold = {[p]: e.tresor ?? 300};
  E.allies = e.allies || []; E.traites = []; E.guerres = []; E.souvenirs = [];
  const x = royaumePose(p, e);
  if (e.acte_ce_mois) x.actes[page] = m;
  S.conseil30 = {v: 1, dernier: -1, pays: {[p]: x}, villes: {}};
  const choix = C.choix(p, x, page, id, m);
  const k = choix.find(a => a.k === action);
  const signe = C.decider(p, {page, id, action, m});
  actesMaison.push({nom, entree: {page, action, ...e}, attendu: {actions: choix.map(a => a.k), nom: k ? k.nom : null,
    cout: k ? k.cout : null, refus: k ? k.raison : null, signe, tresor: S.gold[p], souvenirs: E.souvenirs, ...vueMaison(x)}});
}
am('investir la ligne directe', 'maison', 'direct', {mois: 80});
am('branche cadette', 'maison', 'cadet', {mois: 80, royaume: {legitimite: 95}});
am('candidature déjà déclarée', 'maison', 'direct', {royaume: {candidat: 'direct'}});
am('Provinces-Unies : candidat des villes', 'maison', 'cadet', {puissance: 'hol'});
am('mariage avec un allié', 'maison', 'noces', {id: 'esp', allies: ['esp']});
am('pacte de famille hollandais', 'maison', 'noces', {puissance: 'hol', id: 'ang', allies: ['ang']});
am('famille déjà liée', 'maison', 'noces', {id: 'esp', allies: ['esp'], royaume: {alliance: 'ang'}});
am('mariage sans alliance : pas proposé', 'maison', 'noces', {id: 'esp'});
am('recueillir les serments', 'maison', 'serment', {royaume: {legitimite: 95}});
am('serments à 100 de légitimité', 'maison', 'serment', {royaume: {legitimite: 100}});
am('serments sans autorité', 'maison', 'serment', {royaume: {autorite: 1}});
am('négocier la fin de la régence', 'maison', 'regence', {mois: 10, royaume: {regence: 15, legitimite: 30}});
am('pas de régence : pas proposé', 'maison', 'regence', {});
am('régence sans le trésor', 'maison', 'regence', {tresor: 49, royaume: {regence: 15}});
am('un acte déjà signé ce mois', 'maison', 'serment', {mois: 2, acte_ce_mois: true});
am('recouper les dépêches', 'agents', 'espion', {mois: 4, royaume: {complot: 66, ordres: [54, 30, 47]}});
am('parlementer avec le meneur', 'agents', 'parler', {id: '1', royaume: {complot: 66, ordres: [54, 30, 47]}});
am('parlementer avec un autre ordre', 'agents', 'parler', {id: '0', royaume: {complot: 66, ordres: [54, 30, 47]}});
am('parlementer en guerre civile', 'agents', 'parler', {id: '2', royaume: {ordres: [54, 51, 20], guerre: {ordre: 2, villes: ['a'], force: 20, fin: 9}}});
am('écarter les bons chefs', 'agents', 'forcer', {id: '1', royaume: {complot: 66, ordres: [54, 30, 47]}});
am('écarter les mauvais chefs', 'agents', 'forcer', {id: '2', royaume: {complot: 66, ordres: [54, 30, 47]}});
am('écarter pendant la guerre civile', 'agents', 'forcer', {id: '0', royaume: {guerre: {ordre: 0, villes: [], force: 50, fin: 9}}});
am('paix générale', 'agents', 'paix', {mois: 7, royaume: {guerre: {ordre: 0, villes: ['a'], force: 50, fin: 9}}});
am('paix sans le trésor', 'agents', 'paix', {tresor: 79, royaume: {guerre: {ordre: 0, villes: [], force: 50, fin: 9}}});
am('renseignements sans ordre choisi', 'agents', 'parler', {royaume: {complot: 66}});

publier('royaume', {
  ville_a_la_cloture: regle(['173-gouvernement-1607 : interieur, population'], 'code',
    'Une ville d’Europe à la clôture du mois. ville = {taille 0-3, port, i (rang dans les lieux)}, manque = grains manquants au dernier marché, z = fiche civile (pop, faim 0-6, fievre en mois, secours et lazaret = mois de fin). recrues = réservoir de recrues après la clôture (1 000 au plus, 800 au départ), null s’il n’a pas bougé.', interieur),
  habitants_des_provinces: regle(['173-gouvernement-1607 : habitants'], 'code',
    'Toutes les villes d’une couronne à la clôture, dans l’ordre des lieux : villes en disette ou malades, pertes, et familles qui partent vers le refuge (60 places, 240 dans le refuge désigné).', habitants),
  actes_des_provinces: regle(['173-gouvernement-1607 : choix (rubrique Provinces), decider'], 'code',
    'Actes d’une ville d’Europe : refuge, soupes, lazaret. Trésor 300 sauf mention.', actes),
  succession: regle(['173-gouvernement-1607 : succession, union'], 'code',
    'La maison à la clôture du mois : garantie familiale (alliance ou traité, sans guerre), fin de régence, relève du pouvoir (légitimité + appui de la noblesse ou de la bourgeoisie + 12 de garantie ≥ 105). allies, traites, guerres = couronnes liées à la France.', succession),
  complot_et_guerre_civile: regle(['173-gouvernement-1607 : intrigues, mobilisation, solder, secession'], 'code',
    'Complot (0 à 100) et guerre civile à la clôture. villes = villes d’Europe dans l’ordre des lieux ; tenue = une armée immobile y stationne. perdues = villes passées à l’indépendance.', intrigues),
  renseignements: regle(['173-gouvernement-1607 : indices'], 'code',
    'Ce que le joueur sait du complot : une rumeur bruitée par tranches de 20, une enquête datée de moins de trois mois, ou la guerre déclarée.', indices),
  actes_de_la_maison: regle(['173-gouvernement-1607 : choix (rubriques Succession et Renseignements), decider'], 'code',
    'Candidat, mariage, serments, fin de régence ; enquête, parlementer, écarter les chefs, paix générale. id = couronne partenaire ou ordre (0, 1, 2). Trésor 300 sauf mention.', actesMaison),
  ordre_et_production: regle(['173-gouvernement-1607 : ordre, facteurs'], 'code',
    'Points d’ordre public d’une ville (stabilité, faim, fièvre, guerre civile) et facteurs de besoin et de production pour les marchés.', local),
});
