'use strict';
// Références du mode compagnie : création, solde hebdomadaire, recrues, officier,
// contrats locaux (offre, signature, mission, règlement), commissions auprès
// d'un général (avance, quinzaines, fin), renom et carrière. Voir docs/regles/compagnie.md.
const {ligne, corps, monde, publier, regle, copie} = require('./ancien.cjs');

// ---------------------------------------------------------------------------
// Entourage commun : une compagnie, ses officiers, quelques villes et armées.
// Les fonctions de l'ancien jeu lisent ce monde ; les cas le reposent à chaque fois.
const E = {notes: [], ordres: [], rel: {}, grains: {}, plans: {}, guerres: {}, cour: 0, gestion: 0, lie: {}};
const N = [], NI = {};
const S = {day: 0, armies: [], gold: {}, siege: {}, compagnie: null, libres: null, fac: {}};
const entourage = {
  MONDE: true, S, N, NI, E,
  MP: {role: null}, MAXU: 40,
  // Carte : une ville est un point {x, y} en km ; le propriétaire est `o`.
  ownerN: i => N[i] && N[i].o, sidesList: () => ['fra', 'esp', 'ang', 'pb'],
  foesOf: s => E.guerres[s] || [], atWar: (a, b) => (E.guerres[a] || []).includes(b),
  setRel: (a, b, r) => { E.rel[a + '/' + b] = r; },
  deN: n => 'de ' + n, sideName: s => s, ncArmy: () => false,
  plan: (a, x, y, i) => E.plans[N[i].id] != null ? {legs: [1], days: E.plans[N[i].id]} : null,
  order: (a, x, y, i) => { E.ordres.push(i); return true; },
  popGet: n => n.pop, popTake: (s, i, k) => Math.min(k, N[i].pop),
  armyFoodMax: a => 30 * a.units.length, aFood: a => a.food,
  cleanArmy: () => {}, log: () => {}, save: () => {}, renderAll: () => {}, closeModal: () => {},
  marches22: {lieu: n => n.marche !== false},
  ambassades6: {interdit: () => false}, couronnes10: {oblige: () => null}, guerres8: {actuel: () => null},
  mandats5: {registre: () => ({}), fin: () => {}}, chartes: {clore: () => {}},
  etablissements8: {present: () => false},
  capitaines: {bonus: k => E[k] || 0, troupes: () => [], lie: cle => !!E.lie[cle], quitter: cle => E.notes.push('quitte ' + cle),
    effectif: () => 0, apprendre: xp => { S.compagnie.experience = (S.compagnie.experience || 0) + xp; }},
  traditions11: undefined,
};
// Les blocs 186 à 191 se lisent entre eux par leurs objets publics : on les relie ici.
const ev = monde(entourage, [
  corps('002', 'const UT={'), ligne('075', 'const MEN_K='), ligne('075', 'function menScale()'), 'menScale()',
  ligne('168', 'const EFF_1607='), ligne('168', 'function effScale()'), 'effScale()',
  // cf1607 (bloc 233), sans l'écran.
  `const LIB='franc',jour=()=>Math.floor(S.day),me=()=>S.compagnie,
   armee=()=>S.armies.find(a=>a.franc&&!a.dead&&a.id===me()?.id),
   hommes=a=>Math.round(a.units.reduce((s,u)=>s+u.men,0)),
   lieu=a=>a&&!a.ship&&!a.legs.length&&a.at!=null&&!N[a.at].col?N[a.at]:null,
   distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y),
   cible=j=>j.general?S.armies.find(a=>a.id===j.general&&!a.dead&&!a.ship&&a.side===j.pays):N[NI[j.ville]],
   actif=()=>!!S.compagnie,
   note=t=>E.notes.push(t),contrats=()=>{},renderTop=()=>{},libres={rapports:()=>{}}`,
  // Le grain du marché local (bloc 233, grain) est remplacé par un stock simple en lots de 10.
  `function grain(n,delta=0){if(!n||E.grains[n.id]==null)return null;
   if(delta){if(E.grains[n.id]+delta<0)return null;E.grains[n.id]+=delta}
   return {q:E.grains[n.id],prix:7}}`,
  // carriere3 (bloc 188) : appuis, expérience des unités, postes, termes d'une commission.
  'const carriere3=(()=>{const etat=()=>S.compagnie.car??={postes:[],appuis:{},victoires:0,prises:0,achats:[],dernier:jour()};',
  ligne('188', ' const credit=p=>'), ligne('188', ' const fiche=u=>'), ligne('188', ' function former(a,xp)'),
  corps('188', ' function merite(p,xp=1){'), ligne('188', ' const listeOff=()=>'), ligne('188', ' const present=cle=>'),
  ligne('188', ' const postes=()=>'), corps('188', ' function termes(a,b,d,base,choix){'),
  'return {credit,fiche,merite,listeOff,present,postes,termes}})()',
  // officiers (bloc 187) : la fidélité.
  'const officiers=(()=>{const c=()=>S.compagnie;',
  ligne('187', ' function installer(L)'), corps('187', ' function fidelite(delta){'),
  'return {fidelite}})()',
  // Bloc 191 : la solde dépend de l'effectif et des officiers ; l'expérience donne des points.
  'const solde=a=>{const effectif=()=>hommes(a),C=carriere3,bonus=k=>E[k]||0;' +
    ligne('191', ' const solde=()=>').replace(' const solde=()=>', 'return ') + '}',
  'function apprendre(chef0,pts){const note=()=>{},chef=()=>chef0;' + corps('191', ' function apprendre(pts){').replace(/^ function apprendre\(pts\)\{/, '').replace(/\}$/, '') + ';return chef0}',
  // Bloc 233 : recrues, offres, signature, règlement, mission, paie.
  ligne('233', ' function recrues(a,n)'),
  corps('233', ' function offres(a,general){'),
  corps('233', ' function signer(a,j){'),
  corps('233', ' function regler(ok,raison){'),
  corps('233', ' function mission(a,d){'),
  'let daily=d=>null;const jour0=daily;',
  corps('233', ' daily=function(d){'),
  // Bloc 186 : prix et signature d'une commission, quinzaines, fin.
  'const registre=()=>S.libres,unite=id=>S.armies.find(a=>a.id===id&&!a.dead),emploi=a=>a&&registre()?.marches.find(j=>j.id===a.id),' +
    'chef=b=>b&&!b.dead&&!b.g&&!b.ship&&!b.bande&&!b.franc&&!b.det4&&!b.louee&&sidesList().includes(b.side)&&!ncArmy(b),' +
    'publier=()=>{},rapports=()=>{},suivre=()=>true,neutralite=()=>{}',
  ligne('186', ' const libre=p=>'), ligne('186', ' const prix=(a,d)=>'),
  corps('186', ' function signer(a,b,d,choix=').replace(' function signer(', ' function signerCommission('),
  corps('186', ' function fin(ref,ok,motif){'),
  corps('186', ' function serviceJour(j,d){'),
]);

// Pose un monde neuf. `e` décrit seulement ce qui compte pour le cas.
function poser(e = {}) {
  N.length = 0; for (const k in NI) delete NI[k];
  E.notes = []; E.ordres = []; E.rel = {}; E.grains = {}; E.plans = {}; E.guerres = copie(e.guerres || {});
  E.cour = e.cour || 0; E.gestion = e.gestion || 0; E.lie = {};
  for (const [id, v] of Object.entries(e.villes || {})) {
    const n = {i: N.length, id, n: id, x: v.x || 0, y: v.y || 0, o: v.a || 'fra', pop: v.pop == null ? 500 : v.pop, col: false};
    NI[id] = n.i; N.push(n);
    if (v.grain != null) E.grains[id] = v.grain;
    if (v.jours != null) E.plans[id] = v.jours;
  }
  S.day = e.jour || 0; S.siege = {}; S.gold = {franc: 100, fra: 500, esp: 500, ang: 500, pb: 500, ...(e.or || {})};
  const c = e.compagnie || {};
  S.armies = [{id: 1, franc: 1, side: 'franc', name: 'Les Loups', x: c.x || 0, y: c.y || 0, legs: c.en_marche ? [1] : [],
    at: c.lieu != null ? NI[c.lieu] : null, food: c.vivres == null ? 12 : c.vivres, mor: c.moral == null ? 80 : c.moral,
    units: (c.unites || [36]).map(men => ({t: 'cfranche', men}))}];
  for (const [k, b] of (e.armees || []).entries())
    S.armies.push({id: 10 + k, side: b.a, name: b.nom || 'Armée ' + k, x: b.x || 0, y: b.y || 0, legs: [], at: b.lieu != null ? NI[b.lieu] : null,
      g: !!b.garnison, mor: b.moral == null ? 70 : b.moral, units: [{t: 'piquiers', men: 1200}]});
  const off = (e.officiers || []).map(o => ({cle: o[0], nom: o[0], loyaute: o[1], paie: {quartier: 1, secretaire: 2, lieutenant: 2}[o[0]]}));
  S.compagnie = {id: 1, nom: 'Les Loups', renom: c.renom || 0, contrat: e.contrat ? copie(e.contrat) : null, journal: [], accompli: copie(e.accompli || {}),
    officier: off[0] || null, adjoints: off.slice(1), car: {postes: [], appuis: copie(e.appuis || {}), victoires: 0, prises: 0, achats: [], dernier: 0}, experience: 0};
  if (c.delais) S.compagnie.delais = copie(c.delais);
  S.libres = {marches: copie(e.marches || [])};
  for (const m of S.libres.marches) if (m.id === 1) S.compagnie.contrat = {type: m.type, id: m.id};
}
const a = () => S.armies[0];
const compagnie = () => {
  const c = S.compagnie, eq = [c.officier, ...(c.adjoints || [])].filter(Boolean);
  return {or: S.gold.franc, renom: c.renom, contrat: c.contrat, accompli: c.accompli, appuis: c.car.appuis,
    experience: c.experience, officiers: eq.map(o => [o.cle, o.loyaute]), hommes: ev('hommes(S.armies[0])'),
    moral: a().mor, vivres: a().food, xp: a().units.map(u => (u.cadre ? u.cadre.xp : 0))};
};

// ---------------------------------------------------------------------------
const UT = ev('UT');
const creation = [{nom: 'nouvelle compagnie', entree: {}, attendu: {hommes: 36, or: 85, vivres: 12, moral: 80, renom: 0,
  effectif_max: UT.cfranche.men, ralliement: {hommes: 12, vivres: 7, moral: 50, renom: 0}}}];

const soldes = [[36, []], [1, []], [6, []], [7, []], [120, []], [36, ['quartier']], [36, ['quartier', 'secretaire', 'lieutenant']],
  [36, [], 1], [6, ['quartier'], 2], [0, [], 0], [240, ['lieutenant'], 1]]
  .map(([hommes, offs, gestion = 0]) => {
    poser({compagnie: {unites: [hommes]}, officiers: offs.map(k => [k, 65]), gestion});
    return {nom: `${hommes} hommes, ${offs.length} officier(s), gestion ${gestion}`, entree: {hommes, officiers: offs, gestion},
      attendu: ev('solde(S.armies[0])')};
  });

// La paie tombe les jours multiples de 7 : la solde est retirée de la caisse ;
// si la caisse ne suffit pas, tout ce qu'elle contient part, et la troupe déserte.
const paies = [
  {nom: 'paie versée', jour: 7, or: 50, hommes: [36], officiers: [['quartier', 65]]},
  {nom: 'jour sans paie', jour: 8, or: 50, hommes: [36], officiers: [['quartier', 65]]},
  {nom: 'caisse juste suffisante', jour: 14, or: 7, hommes: [36], officiers: [['quartier', 65]]},
  {nom: 'solde impayée', jour: 21, or: 3, hommes: [36], officiers: [['quartier', 65]]},
  {nom: 'impayée, deux unités', jour: 70, or: 0, hommes: [40, 18], officiers: [['quartier', 20], ['lieutenant', 50]], moral: 10},
  {nom: 'fidélité plafonnée', jour: 7, or: 100, hommes: [60], officiers: [['secretaire', 99]]},
].map(k => {
  poser({jour: k.jour, or: {franc: k.or}, compagnie: {unites: k.hommes, moral: k.moral}, officiers: k.officiers});
  ev(`daily(${k.jour})`);
  const c = compagnie();
  return {nom: k.nom, entree: {jour: k.jour, or: k.or, unites: k.hommes, officiers: k.officiers, moral: k.moral == null ? 80 : k.moral},
    attendu: {or: c.or, unites: a().units.map(u => u.men), moral: c.moral, officiers: c.officiers}};
});

const recrues = [[36, 500, []], [36, 5, []], [115, 500, []], [120, 500, []], [36, 500, ['lieutenant']], [36, 500, ['quartier']], [110, 9.7, ['lieutenant']]]
  .map(([men, pop, offs]) => {
    poser({villes: {amiens: {pop}}, compagnie: {unites: [men], lieu: 'amiens'}, officiers: offs.map(k => [k, 65])});
    return {nom: `${men} hommes, réserve ${pop}, ${offs.join('+') || 'sans officier'}`, entree: {hommes: men, reserve: pop, officiers: offs},
      attendu: ev('recrues(S.armies[0],N[0])')};
  });

const postes = [0, 3, 4, 7, 8, 30].map(renom => {
  poser({compagnie: {renom}});
  return {nom: `renom ${renom}`, entree: {renom}, attendu: ev('carriere3.postes()')};
});

const fidelites = [[[['quartier', 65]], 3], [[['quartier', 99]], 3], [[['quartier', 65]], -30], [[['quartier', 12], ['lieutenant', 40]], -12],
  [[['quartier', 30], ['secretaire', 5]], -30], [[], 10]].map(([offs, delta]) => {
  poser({officiers: offs});
  ev(`officiers.fidelite(${delta})`);
  return {nom: `${offs.map(o => o.join(' ')).join(', ') || 'aucun'} ${delta > 0 ? '+' : ''}${delta}`, entree: {officiers: offs, delta},
    attendu: compagnie().officiers};
});

const experience = [[0, 1, 1], [1, 1, 1], [3, 2, 0], [0, 4, 2], [5, 3, 1]].map(([xp, points, pts]) => ({
  nom: `${xp} d'expérience + ${pts}`, entree: {experience: xp, points, gain: pts},
  attendu: (r => ({experience: r.experience, points: r.points}))(ev(`apprendre({experience:${xp},points:${points}},${pts})`))}));

// Offres locales : convoi de grain vers une ville voisine, garde d'une garnison,
// service auprès d'un général proche (en guerre : « front », sinon « liaison »).
// L'entrée décrit ce que la compagnie voit : sa ville (pays, lots de grain en dixièmes,
// garnison amie), les villes voisines du même pays à moins de 300 km avec la durée du
// trajet prévue par la marche (de la plus proche à la plus lointaine), les généraux à
// moins de 430 km (du plus proche au plus lointain) et le trésor des couronnes.
const offresCas = [
  {nom: 'convoi de grain', ville: {pays: 'fra', grain: 30}, voisins: [['abbeville', 2.4]]},
  {nom: 'convoi, renom 25, secrétaire et cour 2', ville: {pays: 'fra', grain: 30}, voisins: [['abbeville', 5]], renom: 25, secretaire: true, cour: 2},
  {nom: 'convoi payé par la guilde', ville: {pays: 'fra', grain: 30}, voisins: [['abbeville', 2]], tresors: {fra: 10}},
  {nom: 'pas de grain au marché', ville: {pays: 'fra', grain: 5}, voisins: [['abbeville', 2]]},
  {nom: 'premier voisin déjà servi', ville: {pays: 'fra', grain: 30}, voisins: [['abbeville', 2], ['beauvais', 3.5]], jour: 4, accompli: {'blé-abbeville': 20}},
  {nom: 'garde de garnison', ville: {pays: 'fra', garnison: true}},
  {nom: 'général en paix', ville: {pays: 'fra'}, generaux: [['esp', 125, false]]},
  {nom: 'général en guerre', ville: {pays: 'fra'}, generaux: [['esp', 304.1, true]]},
  {nom: 'couronne sans le sou', ville: {pays: 'fra'}, generaux: [['esp', 50, false]], tresors: {esp: 15}},
  {nom: 'en marche, trois généraux', ville: null, generaux: [['esp', 20, false], ['pb', 50, true], ['esp', 200, false]]},
  {nom: 'quatre couronnes, trois retenues', ville: null, generaux: [['esp', 20, false], ['pb', 30, false], ['ang', 40, false], ['fra', 50, false]]},
  {nom: 'contrat déjà rempli ici', ville: {pays: 'fra', garnison: true}, generaux: [['esp', 50, false]], jour: 10, accompli: {'liaison-g1': 25}},
].map(k => {
  const villes = {}, armees = [], guerres = {};
  if (k.ville) villes.ici = {a: k.ville.pays, grain: k.ville.grain};
  for (const [id, jours] of k.voisins || []) villes[id] = {a: 'fra', x: 40 + Object.keys(villes).length, jours};
  if (k.ville && k.ville.garnison) armees.push({a: k.ville.pays, lieu: 'ici', garnison: true});
  // Les généraux sont posés sur l'axe des x, à leur distance.
  for (const [pays, d, guerre] of k.generaux || []) { armees.push({a: pays, x: d}); if (guerre) guerres[pays] = ['ennemi']; }
  poser({villes, armees, guerres, jour: k.jour, accompli: k.accompli, compagnie: {lieu: k.ville ? 'ici' : null, en_marche: !k.ville, renom: k.renom},
    officiers: k.secretaire ? [['secretaire', 65]] : [], cour: k.cour, or: k.tresors});
  // Les généraux reçoivent les identifiants g1, g2… dans l'ordre de l'entrée.
  let g = 0; for (const b of S.armies) if (b.id >= 10 && !b.g) b.id = 'g' + (++g);
  const o = ev('offres(S.armies[0],null)');
  const entree = {jour: k.jour || 0, renom: k.renom || 0, cour: k.cour || 0, secretaire: !!k.secretaire, accompli: k.accompli || {},
    ville: k.ville ? {id: 'ici', pays: k.ville.pays, grain: k.ville.grain || 0, garnison: !!k.ville.garnison} : null,
    voisins: (k.voisins || []).map(([id, jours]) => ({id, jours})),
    generaux: (k.generaux || []).map(([pays, distance, en_guerre], i) => ({id: 'g' + (i + 1), pays, distance, en_guerre})),
    tresors: {fra: 500, esp: 500, ang: 500, pb: 500, ...(k.tresors || {})}};
  return {nom: k.nom, entree, attendu: o.map(j => ({type: j.type, pays: j.pays, prime: j.prime, fin: j.fin, reste: j.reste == null ? 0 : j.reste,
    prive: !!j.prive, cle: j.cle, ville: j.ville || '', general: j.general || ''}))};
});

// Signature : l'employeur réserve la prime sur son trésor ; un convoi retire un lot du marché.
const signatures = [
  {nom: 'garde', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 7}},
  {nom: 'trésor insuffisant', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 7}, or: {fra: 20}},
  {nom: 'convoi', contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 31, fin: 9}},
  {nom: 'convoi de la guilde', contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 16, fin: 9, prive: true}, or: {fra: 0}},
  {nom: 'convoi sans grain', contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 31, fin: 9}, grain: 5},
  {nom: 'front', contrat: {type: 'front', pays: 'esp', general: 'g1', prime: 94, fin: 30, reste: 7}, guerres: {esp: ['pb']}},
  {nom: 'déjà engagé', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 7}, deja: true},
].map(k => {
  poser({villes: {amiens: {grain: k.grain == null ? 30 : k.grain}, abbeville: {x: 40}}, compagnie: {lieu: 'amiens'}, or: k.or, guerres: k.guerres,
    armees: [{a: 'esp', x: 30}], contrat: k.deja ? {type: 'garde', pays: 'fra', ville: 'amiens', prime: 5, fin: 9} : null});
  E.signe = copie(k.contrat); ev('signer(S.armies[0],E.signe)');
  const rel = Object.entries(E.rel).filter(([, r]) => r === 'guerre').map(([c]) => c.split('/')[1]).sort();
  return {nom: k.nom, entree: {contrat: k.contrat, tresor: (k.or || {})[k.contrat.pays] == null ? 500 : k.or[k.contrat.pays],
    grain: k.grain == null ? 30 : k.grain, deja_engage: !!k.deja, guerres: k.guerres || {}},
    attendu: {signe: !k.deja && !!S.compagnie.contrat,
      tresor: S.gold[k.contrat.pays], grain: E.grains.amiens, en_guerre_avec: rel}};
});

// Règlement : réussite (prime, renom +2, appui de la couronne) ou échec (prime rendue, renom −2).
const reglements = [
  {nom: 'réussite', ok: true, contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, cle: 'garde-amiens'}},
  {nom: 'réussite, guilde', ok: true, contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 16, fin: 9, prive: true, cle: 'blé-abbeville'}},
  {nom: 'échec', ok: false, contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, cle: 'garde-amiens'}, renom: 5},
  {nom: 'échec, renom nul', ok: false, contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 31, fin: 9, cle: 'blé-abbeville'}, renom: 1},
  {nom: 'réussite, front', ok: true, contrat: {type: 'front', pays: 'esp', general: 'g1', prime: 94, fin: 30, cle: 'front-g1'}, appuis: {esp: 2}, officiers: [['quartier', 98]]},
].map(k => {
  poser({jour: 6, villes: {amiens: {grain: 20}, abbeville: {x: 40}}, compagnie: {lieu: 'amiens', renom: k.renom}, contrat: k.contrat, appuis: k.appuis,
    officiers: k.officiers || [['quartier', 65]]});
  ev(`regler(${k.ok},'')`);
  const c = compagnie();
  return {nom: k.nom, entree: {ok: k.ok, jour: 6, contrat: k.contrat, renom: k.renom || 0, appuis: k.appuis || {}, officiers: k.officiers || [['quartier', 65]],
    or: 100, tresor: 500, grain: 20},
    attendu: {or: c.or, tresor: S.gold[k.contrat.pays], renom: c.renom, accompli: c.accompli, appuis: c.appuis, experience: c.experience, xp: c.xp,
      officiers: c.officiers, grain: E.grains.amiens, contrat: c.contrat}};
});

// Mission, chaque jour : délai, présence près du général (15 km), garde sur place, convoi arrivé.
const missions = [
  {nom: 'garde, un jour de plus', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 7}, jour: 3, d: 3, garnison: true},
  {nom: 'garde, dernier jour', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 1}, jour: 9, d: 9, garnison: true},
  {nom: 'garde, garnison partie', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 3}, jour: 5, d: 5},
  {nom: 'délai dépassé', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 3}, jour: 11, d: 11, garnison: true},
  {nom: 'convoi arrivé', contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 31, fin: 9}, jour: 3, d: 0, lieu: 'abbeville'},
  {nom: 'convoi en route', contrat: {type: 'blé', pays: 'fra', depart: 'amiens', ville: 'abbeville', prime: 31, fin: 9}, jour: 3, d: 3, en_marche: true},
  {nom: 'liaison, à 12 km', contrat: {type: 'liaison', pays: 'esp', general: 'g1', prime: 45, fin: 30, reste: 2}, jour: 4, d: 4, general_x: 12},
  {nom: 'liaison, à 16 km', contrat: {type: 'liaison', pays: 'esp', general: 'g1', prime: 45, fin: 30, reste: 2}, jour: 4, d: 4, general_x: 16},
  {nom: 'liaison, dernier jour', contrat: {type: 'liaison', pays: 'esp', general: 'g1', prime: 45, fin: 30, reste: 1}, jour: 4, d: 4, general_x: 5},
  {nom: 'front, la paix est signée', contrat: {type: 'front', pays: 'esp', general: 'g1', prime: 94, fin: 30, reste: 5}, jour: 4, d: 4, general_x: 5},
  {nom: 'front, guerre en cours', contrat: {type: 'front', pays: 'esp', general: 'g1', prime: 94, fin: 30, reste: 5}, jour: 4, d: 4, general_x: 5, guerres: {esp: ['pb']}},
  {nom: 'ville perdue', contrat: {type: 'garde', pays: 'fra', ville: 'amiens', prime: 23, fin: 10, reste: 3}, jour: 5, d: 5, garnison: true, proprietaire: 'esp'},
].map(k => {
  const armees = [];
  if (k.general_x != null) armees.push({a: 'esp', x: k.general_x, nom: 'Spinola'});
  if (k.garnison) armees.push({a: 'fra', lieu: 'amiens', garnison: true});
  // Le général, s'il y en a un, est l'armée g1 ; la garnison vient après lui.
  poser({jour: k.jour, villes: {amiens: {grain: 20, a: k.proprietaire || 'fra'}, abbeville: {x: 40, grain: 0}}, guerres: k.guerres,
    compagnie: {lieu: k.lieu || (k.general_x != null ? null : 'amiens'), en_marche: k.en_marche, vivres: 5, x: k.lieu === 'abbeville' ? 40 : 0},
    contrat: {...k.contrat, cle: 'x'}, armees});
  const g = S.armies.find(b => b.g), gen = S.armies.find(b => b.id === 10 && !b.g);
  if (gen) gen.id = 'g1';
  ev(`mission(S.armies[0],${k.d})`);
  const c = compagnie();
  return {nom: k.nom, entree: {jour: k.jour, jour_paye: k.d, contrat: k.contrat, garnison: !!k.garnison, proprietaire: k.proprietaire || 'fra',
    lieu: k.lieu || (k.general_x != null ? null : 'amiens'), en_marche: !!k.en_marche, distance_general: k.general_x == null ? null : k.general_x,
    guerres: k.guerres || {}, vivres: 5, unites: 1},
    attendu: {regle: c.contrat === null, reussi: c.contrat === null && c.renom === 2, reste: c.contrat && c.contrat.reste != null ? c.contrat.reste : null, vivres: c.vivres,
      moral_garnison: g ? g.mor : null, moral_general: gen ? gen.mor : null, grain_arrivee: E.grains.abbeville == null ? null : E.grains.abbeville}};
});

// Commissions auprès d'un général : 30 ou 90 jours, payées par quinzaine.
const prix = [[36, 30, 0, [], 0], [36, 90, 0, [], 0], [120, 30, 5, ['secretaire'], 1], [120, 90, 12, [], 2], [7, 30, 3, [], 0]]
  .map(([men, d, renom, offs, cour]) => {
    poser({compagnie: {unites: [men], renom}, officiers: offs.map(k => [k, 65]), cour});
    return {nom: `${men} hommes, ${d} j, renom ${renom}`, entree: {hommes: men, duree: d, renom, officiers: offs, cour}, attendu: ev(`prix(S.armies[0],${d})`)};
  });
const termes = [[30, 17, 'fixe', 0], [90, 22, 'fixe', 0], [90, 22, 'fixe', 2], [30, 17, 'avance', 0], [90, 22, 'victoire', 0], [90, 22, 'avance', 5], [30, 17, 'victoire', 3]]
  .map(([d, base, choix, appui]) => {
    poser({appuis: {esp: appui}});
    return {nom: `${d} j, base ${base}, ${choix}, appui ${appui}`, entree: {duree: d, base, choix, appui},
      attendu: ev(`carriere3.termes(S.armies[0],{side:'esp'},${d},${base},${JSON.stringify(choix)})`)};
  });
const commissions = [
  {nom: 'signée, avance', d: 30, choix: 'avance'},
  {nom: 'signée, fixe 90 j', d: 90, choix: 'fixe'},
  {nom: 'trop loin', d: 30, choix: 'fixe', x: 421},
  {nom: 'durée refusée', d: 60, choix: 'fixe'},
  {nom: 'employeur déjà servi', d: 30, choix: 'fixe', autre: true},
  {nom: 'délai après rupture', d: 30, choix: 'fixe', delai: 40},
  {nom: 'trésor insuffisant', d: 90, choix: 'victoire', tresor: 50},
].map(k => {
  poser({jour: 10, compagnie: {delais: k.delai ? {esp: k.delai} : undefined}, or: {esp: k.tresor || 500},
    armees: [{a: 'esp', x: k.x || 100, nom: 'Spinola'}], marches: k.autre ? [{id: 77, pays: 'esp'}] : []});
  const ok = ev(`signerCommission(S.armies[0],S.armies[1],${k.d},${JSON.stringify(k.choix)})`);
  const j = S.libres.marches.find(m => m.id === 1);
  return {nom: k.nom, entree: {jour: 10, duree: k.d, choix: k.choix, distance: k.x || 100, or: 100, tresor: k.tresor || 500, hommes: 36, renom: 0,
    employeur_servi: !!k.autre, delai: k.delai || 0},
    attendu: {signe: ok, or: S.gold.franc, tresor: S.gold.esp,
      commission: j ? {prime: j.prime, quinzaine: j.quinzaine, avance: j.avance, bonus: j.bonus, verse: j.verse, debut: j.debut, fin: j.fin} : null}};
});
// Une quinzaine se paie si la compagnie a passé au moins 10 jours sur 15 à moins de 15 km.
const quinzaines = [
  {nom: 'présence suffisante', presence: 9, d: 25, proche: true},
  {nom: 'présence insuffisante', presence: 8, d: 25, proche: true},
  {nom: 'jour ordinaire', presence: 3, d: 20, proche: false},
  {nom: 'dernière quinzaine', presence: 14, d: 40, proche: true, fin: 40},
  {nom: 'jour de la signature', presence: 0, d: 10, proche: true},
].map(k => {
  const j = {type: 'commission', id: 1, pays: 'esp', general: 'g1', prime: 60, quinzaine: 13, avance: 8, bonus: 0, debut: 10, fin: k.fin || 100,
    duree: 90, verse: 8, presence: k.presence, auto: true};
  poser({jour: k.d, or: {franc: 20, esp: 300}, compagnie: {vivres: 5, renom: 3}, armees: [{a: 'esp', x: k.proche ? 10 : 30, moral: 70}],
    marches: [j], officiers: [['quartier', 60]]});
  S.armies[1].id = 'g1';
  ev(`serviceJour(S.libres.marches[0],${k.d})`);
  const m = S.libres.marches[0], c = compagnie();
  return {nom: k.nom, entree: {jour: k.d, debut: 10, fin: j.fin, presence: k.presence, proche: k.proche, prime: 60, quinzaine: 13, verse: 8,
    or: 20, tresor: 300, renom: 3, vivres: 5, unites: 1, moral_general: 70, duree: 90},
    attendu: {en_cours: !!m, presence: m ? m.presence : null, verse: m ? m.verse : null, or: c.or, tresor: S.gold.esp, renom: c.renom,
      vivres: c.vivres, moral_general: S.armies[1].mor, appuis: c.appuis, officiers: c.officiers}};
});

publier('compagnie', {
  creation: regle(['233-compagnies : prendre, relever', '002-regiments et 168-effectifs-1607 : UT.cfranche'], 'formule',
    'Valeurs de départ recopiées de prendre et relever (noyées dans l’écran) ; seul effectif_max est calculé par le code d’origine.', creation),
  solde_hebdomadaire: regle(['191-capitaines : solde'], 'code',
    'Or par semaine : un sixième de l’effectif arrondi au-dessus, plus la paie des officiers, moins le talent de gestion, au moins 1.', soldes),
  paie: regle(['233-compagnies : daily', '187-officiers : fidelite'], 'code',
    'Les jours multiples de 7. Impayé : toute la caisse part, moral −15, effectifs ×0,85 (réels), fidélité −30.', paies),
  recrues: regle(['233-compagnies : recrues'], 'code',
    'Volontaires levés en une fois dans une ville ; 1 or par homme. Le lieutenant porte la levée de 12 à 18. « hommes » = première unité.', recrues),
  postes_d_officier: regle(['188-carriere : postes'], 'code', 'Sans établissements (abandonnés).', postes),
  fidelite: regle(['187-officiers : fidelite'], 'code', 'Plafond 100 ; à zéro ou moins l’officier part (liste rendue : clé, fidélité).', fidelites),
  experience_du_capitaine: regle(['191-capitaines : apprendre'], 'code', 'Un point de talent tous les deux points d’expérience.', experience),
  offres_locales: regle(['233-compagnies : offres'], 'code',
    'Distances en km, durée des trajets en jours. Le grain est compté en dixièmes de lot (10 = un lot). reste = jours de service (0 pour un convoi).', offresCas),
  signature_locale: regle(['233-compagnies : signer'], 'code', 'Un seul contrat à la fois ; la prime est réservée sur le trésor de l’employeur.', signatures),
  reglement_local: regle(['233-compagnies : regler', '188-carriere : merite', '187-officiers : fidelite'], 'code',
    'Le contrat se règle au jour 6. accompli : jour avant lequel le même contrat ne revient pas.', reglements),
  mission_locale: regle(['233-compagnies : mission'], 'code',
    'Un appel par jour de jeu (jour_paye = jour courant) et à l’arrivée en ville (jour_paye = 0).', missions),
  prix_commission: regle(['186-service-libre : prix'], 'code', 'Taux de base par quinzaine d’une commission.', prix),
  termes_commission: regle(['188-carriere : termes'], 'code',
    'Prime totale réservée, part fixe par quinzaine, avance à la signature, bonus de victoire. « appui » = crédit auprès de l’employeur.', termes),
  signature_commission: regle(['186-service-libre : signer'], 'code', 'Employeur à 420 km au plus, 30 ou 90 jours, un seul compte par employeur.', commissions),
  quinzaine_commission: regle(['186-service-libre : serviceJour, fin'], 'code',
    'Appelé chaque jour. « proche » = à 15 km au plus du général ce jour-là.', quinzaines),
});
