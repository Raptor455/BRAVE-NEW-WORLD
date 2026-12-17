'use strict';
// Références de la diplomatie entre couronnes : date d'une trêve, coût d'une
// déclaration de guerre, renforts des alliés, jugement d'une paix proposée,
// regard d'une cour sur une autre. Voir docs/regles/diplomatie.md.
// Blocs 166 (diplomatie européenne) et 171 (cours d'Europe), gelés.
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

// Entourage simulé : ce que chaque cas fournit en entrée.
const E = {};
const cle = (a, b) => (a < b ? a + '|' + b : b + '|' + a);
const ev = monde({
  E, relKey: cle,
  S: {day: 0, gold: {}, cours23: null, ia: {obj: {}}, marches22: null},
  N: [], NI: {},
  // Relations, alliés, ennemis : tirés de E.rel {"a|b": "paix"|"allie"|"guerre"}.
  relOf: (a, b) => E.rel[cle(a, b)] || 'paix',
  atWar: (a, b) => (E.rel[cle(a, b)] || 'paix') === 'guerre',
  alliesOf: s => E.puissances.filter(x => x !== s && E.rel[cle(s, x)] === 'allie'),
  foesOf: s => E.puissances.filter(x => x !== s && E.rel[cle(s, x)] === 'guerre'),
  isMajor: s => E.puissances.includes(s), isHuman: s => (E.joueurs || []).includes(s),
  dePart: s => (E.union && E.union.includes(s) ? E.union.find(x => x !== s) : null),
  deTreve: (a, b) => (E.treves && E.treves[cle(a, b)]) || 0,
  deNomTreve: (a, b) => (E.noms && E.noms[cle(a, b)]) || 'trêve',
  deMotifs: () => E.motifs || [],
  deJour: () => E.jour, relSince: () => E.depuis,
  pwForce: s => E.forces[s], iaRec: () => E.guerre || null,
  ownerN: i => E.villes[i].h, iaTient: (s, id) => E.villes[E.NI[id]].h === s,
  iaNoms: L => L.map(id => E.villes[E.NI[id]].nom || id).join(', '),
  cours23: {neutre: () => false, defendre: () => []},
}, [
  ligne('166', 'const DE_T12='),
  ligne('166', 'const deQuand='),
  corps('166', 'function deCout(s,o){'),
  corps('166', 'function deRenforts(s,o){'),
  ligne('166', 'const deVal='),
  corps('166', 'function deJuge(s,from,T){'),
  // Le regard d'une cour (bloc 171) : profils, bornes, souvenirs.
  corps('171', '  const profils={'), ligne('171', '  const profil='), ligne('171', '  const jour='),
  'const lire=()=>S.cours23', 'const traite=(a,b)=>E.traite?{neutre:E.traite==="neutre",fin:1e9}:null',
  'const ferme=()=>!!E.ferme', 'const expansion=()=>E.expansion||0',
  'const liste=()=>E.souvenirs||[]', ligne('171', '  function poids(e)'),
  corps('171', '  function relation(a,b){'),
]);
const S = ev('S');

// ---- 1. Date d'une échéance, en saison et année ----
const quand = [0, 89, 90, 179, 180, 269, 270, 359, 360, 758, 5040, 5078, 12150, -1].map(j =>
  ({nom: `jour ${j}`, entree: {jour: j}, attendu: ev(`deQuand(${j})`)}));

// ---- 2. Coût d'une déclaration de guerre (s attaque o) ----
const P7 = ['fra', 'esp', 'ang', 'hol', 'por', 'sue', 'dan'];
function poser(e) {
  Object.assign(E, {puissances: P7, rel: {}, treves: {}, noms: {}, motifs: [], union: null, joueurs: [], jour: 0}, e);
}
const cout = [];
const motifFort = {k: 'rev', f: 1, t: 'revendication sur Dunkerque'};
const motifFaible = {k: 'front', f: 0, t: 'litige de frontière'};
for (const [nom, e] of [
  ['allié attaqué', {rel: {[cle('fra', 'esp')]: 'allie'}}],
  ['trêve rompue', {treves: {[cle('fra', 'esp')]: 5078}, noms: {[cle('fra', 'esp')]: 'trêve de Douze Ans'}}],
  ['trêve sans nom', {treves: {[cle('fra', 'esp')]: 900}}],
  ['allié et trêve : l\'alliance prime', {rel: {[cle('fra', 'esp')]: 'allie'}, treves: {[cle('fra', 'esp')]: 900}}],
  ['motif reconnu', {motifs: [motifFort]}],
  ['motif faible seul', {motifs: [motifFaible]}],
  ['faible puis fort : le fort compte', {motifs: [motifFaible, motifFort]}],
  ['trêve et motif : la trêve prime', {treves: {[cle('fra', 'esp')]: 900}, motifs: [motifFort]}],
  ['aucun motif', {}],
]) {
  poser(e);
  const r = ev('deCout("fra","esp")');
  cout.push({nom, entree: {relation: E.rel[cle('fra', 'esp')] || 'paix', treve: E.treves[cle('fra', 'esp')] || 0,
    nom_treve: E.noms[cle('fra', 'esp')] || '', motifs: E.motifs.map(m => ({fort: !!m.f, texte: m.t}))},
    attendu: {reputation: r.rep, mefiance: r.mef, texte: r.t}});
}

// ---- 3. Renforts : qui entre en guerre aux côtés de o si s l'attaque ----
const renforts = [];
for (const [nom, e] of [
  ['allié libre', {rel: {[cle('esp', 'por')]: 'allie'}}],
  ['allié lié par une trêve à l\'agresseur', {rel: {[cle('esp', 'por')]: 'allie'}, treves: {[cle('fra', 'por')]: 900}}],
  ['allié des deux camps', {rel: {[cle('esp', 'por')]: 'allie', [cle('fra', 'por')]: 'allie'}}],
  ['allié déjà en guerre contre une couronne', {rel: {[cle('esp', 'por')]: 'allie', [cle('por', 'hol')]: 'guerre'}}],
  ['allié déjà en guerre contre l\'agresseur', {rel: {[cle('esp', 'por')]: 'allie', [cle('fra', 'por')]: 'guerre'}}],
  ['allié joué par un joueur', {rel: {[cle('esp', 'por')]: 'allie'}, joueurs: ['por']}],
  ['union des couronnes', {union: ['esp', 'por']}],
  ['union et alliés', {union: ['esp', 'por'], rel: {[cle('esp', 'dan')]: 'allie', [cle('esp', 'ang')]: 'allie'}}],
  ['union même liée par une trêve', {union: ['esp', 'por'], treves: {[cle('fra', 'por')]: 900}}],
  ['aucun allié', {}],
]) {
  poser(e);
  const rel = Object.entries(E.rel).map(([k, v]) => [...k.split('|'), v]);
  renforts.push({nom, entree: {agresseur: 'fra', attaque: 'esp', relations: rel, treves: Object.keys(E.treves),
    union: E.union || [], joueurs: E.joueurs}, attendu: ev('deRenforts("fra","esp")')});
}

// ---- 4. Jugement d'une paix proposée par « from » à l'ordinateur s ----
// Villes : h (tenue par), o0 (maître de 1607), taille. Termes : c {ville: qui la reçoit}, or (> 0 : from verse).
const juge = [];
function paix(nom, e) {
  poser({rel: {[cle('fra', 'esp')]: 'guerre'}});
  Object.assign(E, {jour: 0, depuis: 0, forces: {fra: 100, esp: 100, ang: 50, hol: 50}, villes: [], NI: {}, guerre: null}, e);
  E.villes.forEach((v, i) => { E.NI[v.id] = i; });
  ev('E').N = E.villes.map((v, i) => ({i, id: v.id, n: v.nom || v.id, size: v.taille, o0: v.o0}));
  ev('N.length=0;E.N.forEach(n=>N.push(n));for(const k in NI)delete NI[k];Object.assign(NI,E.NI)');
  const T = e.termes || {};
  const J = ev(`deJuge("esp","fra",${JSON.stringify(T)})`);
  juge.push({nom, entree: {jour: E.jour, depuis: E.depuis, forces: E.forces, villes: E.villes, termes: T,
    guerre: E.guerre, guerres: Object.entries(E.rel).filter(([, v]) => v === 'guerre').map(([k]) => k.split('|')), union: E.union || []},
    attendu: {accepte: J.ok, score: J.score, raisons: J.L.map(([t, v]) => [t, v])}});
}
paix('paix blanche dès la déclaration', {});
paix('paix blanche après deux ans', {jour: 720, guerre: {a: 'fra', b: 'esp', d0: 0, pr: {}, ba: [], bb: []}});
paix('lassitude plafonnée à 30', {jour: 2000, guerre: {a: 'fra', b: 'esp', d0: 0, pr: {}, ba: [], bb: []}});
paix('sans guerre notée : durée de la relation', {depuis: 400});
paix('ils sont plus faibles', {forces: {fra: 200, esp: 80}});
paix('ils se croient plus forts', {forces: {fra: 50, esp: 200}});
paix('force nulle', {forces: {fra: 0, esp: 30}});
paix('ils ont d\'autres ennemis', {rel: {[cle('fra', 'esp')]: 'guerre', [cle('esp', 'ang')]: 'guerre', [cle('esp', 'hol')]: 'guerre'}});
paix('or versé', {termes: {c: {}, or: 300}});
paix('or réclamé', {termes: {c: {}, or: -150}});
const villes = [{id: 'arras', nom: 'Arras', h: 'fra', o0: 'esp', taille: 2}, {id: 'cambrai', nom: 'Cambrai', h: 'esp', o0: 'esp', taille: 1},
  {id: 'calais', nom: 'Calais', h: 'esp', o0: 'fra', taille: 2}];
paix('on leur rend leur ville', {villes, termes: {c: {arras: 'esp'}, or: 0}});
paix('ils cèdent une ville', {villes, termes: {c: {calais: 'fra'}, or: 0}});
paix('ils cèdent une ville de 1607', {villes, termes: {c: {cambrai: 'fra'}, or: 0}});
paix('ville laissée à son maître', {villes, termes: {c: {cambrai: 'esp'}, or: 0}});
paix('buts atteints', {villes, jour: 400, termes: {c: {arras: 'esp'}, or: 0},
  guerre: {a: 'esp', b: 'fra', d0: 0, pr: {}, ba: ['arras'], bb: []}});
paix('buts encore tenus', {villes, jour: 400, guerre: {a: 'esp', b: 'fra', d0: 0, pr: {}, ba: ['arras'], bb: []}});
paix('termes mêlés', {villes, jour: 900, forces: {fra: 150, esp: 120}, termes: {c: {arras: 'esp', calais: 'fra'}, or: 200},
  guerre: {a: 'fra', b: 'esp', d0: 100, pr: {}, ba: ['calais'], bb: ['arras']}});

// ---- 5. Regard d'une cour sur une autre (bloc 171) ----
const regard = [];
function cour(nom, a, b, e) {
  poser({});
  Object.assign(E, {jour: 0, forces: {[a]: 100, [b]: 100}, traite: null, ferme: false, expansion: 0, souvenirs: [], flux: null}, e);
  S.day = E.jour; S.ia.obj = E.objectifs || {};
  S.cours23 = {flux: E.flux ? {[a]: E.flux} : {}};
  S.marches22 = E.besoins ? {pays: {[a]: {besoin: E.besoins}}} : null;
  const r = ev(`relation(${JSON.stringify(a)},${JSON.stringify(b)})`);
  regard.push({nom, entree: {a, b, relation: E.rel[cle(a, b)] || 'paix', forces: E.forces, objectifs: E.objectifs || {},
    traite: E.traite || '', ferme: E.ferme, expansion: E.expansion, flux: E.flux || {}, besoins: E.besoins || [],
    souvenirs: E.souvenirs.map(s => ({op: s.op, foi: s.foi, age: E.jour - s.jour, duree: s.duree})), jour: E.jour},
    attendu: {opinion: r.opinion, confiance: r.confiance, danger: r.danger, dependance: r.dep, exposition: r.exposition, rival: r.rival, attitude: r.attitude}});
}
cour('France et Espagne, rivales', 'fra', 'esp', {});
cour('Espagne vue de France', 'esp', 'fra', {});
cour('sans profil', 'ang', 'sue', {});
cour('alliés', 'fra', 'hol', {rel: {[cle('fra', 'hol')]: 'allie'}});
cour('en guerre', 'dan', 'sue', {rel: {[cle('dan', 'sue')]: 'guerre'}});
cour('voisin trois fois plus fort', 'por', 'ang', {forces: {por: 40, ang: 120}});
cour('voisin dix fois plus fort : pression plafonnée', 'por', 'ang', {forces: {por: 10, ang: 100}});
cour('force nulle', 'por', 'ang', {forces: {por: 0, ang: 100}});
cour('il nous réclame des villes', 'ang', 'hol', {objectifs: {hol: {f: 'ang'}}});
cour('nous le visons', 'ang', 'hol', {objectifs: {ang: {f: 'hol'}}});
cour('traité simple', 'ang', 'por', {traite: 'simple'});
cour('traité de neutralité', 'ang', 'por', {traite: 'neutre'});
cour('ports fermés', 'ang', 'por', {ferme: true});
cour('il s\'étend', 'fra', 'ang', {expansion: 1.5});
cour('commerce : dépendance', 'hol', 'por', {flux: {por: 6, ang: 2}, besoins: [2, 3]});
cour('commerce : une petite cargaison', 'hol', 'por', {flux: {por: 1}, besoins: [20, 30]});
cour('souvenirs récents et anciens', 'fra', 'ang', {jour: 1000, souvenirs: [{op: 20, foi: 20, jour: 900, duree: 3600}, {op: -22, foi: -30, jour: 0, duree: 1800}, {op: -40, foi: -40, jour: 0, duree: 900}]});
cour('alarmée', 'dan', 'sue', {forces: {dan: 30, sue: 100}, objectifs: {sue: {f: 'dan'}}, expansion: 1});

publier('diplomatie', {
  date_echeance: regle(['166-diplomatie-europeenne : deQuand'], 'code',
    'jour de campagne (0 = 1er mars 1607, années de 360 jours) → « au printemps 1609 »', quand),
  cout_guerre: regle(['166-diplomatie-europeenne : deCout'], 'code',
    'motifs dans l\'ordre de deMotifs ; reputation = points retirés, mefiance = jours sans alliance', cout),
  renforts: regle(['166-diplomatie-europeenne : deRenforts'], 'code',
    'sept couronnes ; relations absentes = paix ; ligues et neutralités du bloc 171 absentes (écartées)', renforts),
  juge_paix: regle(['166-diplomatie-europeenne : deJuge, deVal'], 'code',
    'l\'Espagne (ordinateur) juge les termes proposés par la France ; or > 0 : la France verse', juge),
  regard_cour: regle(['171-cours-europe : relation, profils, poids'], 'code',
    'regard de a sur b ; souvenirs : âge en jours ; flux : dixièmes de lots cumulés de a par pays', regard),
});
