'use strict';
// Références des cours d'Europe (bloc 171) : clauses d'un traité, raisons
// d'impossibilité, jugement de la cour qui reçoit la proposition, dette d'un prêt.
// Voir docs/regles/diplomatie.md, section « Traités ».
const {ligne, corps, monde, publier, regle} = require('./ancien.cjs');

const E = {};
const cle = (a, b) => (a < b ? a + '|' + b : b + '|' + a);
const ev = monde({
  E, relKey: cle,
  S: {day: 0, gold: {}, cours23: null},
  relOf: (a, b) => (E.allie ? 'allie' : E.guerre ? 'guerre' : 'paix'),
  atWar: () => !!E.guerre,
  deUnion: () => !!E.union,
  marches22: {present: () => ({pays: E.marche ? {[E.b]: E.marche} : {}})},
}, [
  corps('171', '  const profils={'), ligne('171', '  const profil='), ligne('171', '  const jour='),
  ligne('171', '  const lire='), 'const vide=()=>({})',
  corps('171', '  const traite=(a,b,d=jour())=>{'), ligne('171', '  const embargo='), ligne('171', '  const ferme='),
  ligne('171', '  const base='), corps('171', '  function clauses(c){'),
  ligne('171', '  const cout='), ligne('171', '  const debiteur='), ligne('171', '  const preteur='), ligne('171', '  const dette='),
  corps('171', '  function impossible(a,b,c){'),
  'const relation=()=>E.regard',
  corps('171', '  function evaluer(a,b,c){'),
]);
const S = ev('S');
const B = () => ev('base()');

// ---- 1. Clauses : lecture d'une proposition ----
const clauses = [];
for (const [nom, x] of [
  ['accord commercial de base', {}],
  ['six mois, ports', {mois: 6, ports: true}],
  ['durée interdite', {mois: 18}],
  ['soixante mois, neutralité', {mois: 60, neutre: true}],
  ['don au plafond', {don: 1000}],
  ['don trop fort', {don: 1001}],
  ['subsides trop forts', {aide: 31}],
  ['prêt de 500', {pret: 500}],
  ['prêt trop fort', {pret: 501}],
  ['lots sans marchandise', {lots: 2}],
  ['marchandise sans lots', {bien: 1}],
  ['deux lots de grain', {bien: 0, lots: 2}],
  ['rien d\'engagé', {commerce: false}],
  ['don seul', {commerce: false, don: 50}],
  ['montant non entier', {don: 12.5}],
  ['booléen absent', {ports: 1}],
]) {
  const c = Object.assign(B(), x);
  clauses.push({nom, entree: c, attendu: ev(`clauses(${JSON.stringify(c)})`)});
}

// ---- 2. Impossibilités (a propose à b) ----
function poser(e) {
  for (const k of Object.keys(E)) delete E[k];
  Object.assign(E, {a: 'fra', b: 'ang', guerre: false, allie: false, union: false, or: {fra: 500, ang: 500}}, e);
  S.day = E.jour || 0;
  S.gold = Object.assign({}, E.or);
  const traites = {};
  if (E.traite) traites[cle('fra', 'ang')] = {fin: 1e9};
  for (const [i, d] of (E.debiteurs || []).entries())
    traites['x' + i] = {a: d === 'fra' ? 'sue' : 'fra', b: d, emprunt: false, reste: 100};
  S.cours23 = {traites, embargos: E.embargo ? {'ang>fra': 1} : {}, defauts: E.defauts || {}, temperament: E.temperament != null ? {ang: E.temperament} : {}};
}
function entree(c) {
  return {a: 'fra', b: 'ang', c, jour: E.jour || 0, guerre: E.guerre, allie: E.allie, union: E.union,
    embargo: !!E.embargo, traite: !!E.traite, or: E.or, debiteurs: E.debiteurs || [], defauts: E.defauts || {}};
}
const impossibles = [];
function imp(nom, e, x) {
  poser(e);
  const c = x === null ? null : Object.assign(B(), x);
  impossibles.push({nom, entree: entree(c), attendu: ev(`impossible('fra','ang',${JSON.stringify(c)})`)});
}
imp('clauses illisibles', {}, null);
imp('rien ne s\'oppose', {}, {});
imp('en guerre', {guerre: true}, {});
imp('embargo', {embargo: true}, {});
imp('traité déjà en cours', {traite: true}, {});
imp('trésor insuffisant pour le don', {or: {fra: 40, ang: 500}}, {don: 50});
imp('trésor juste suffisant', {or: {fra: 50, ang: 500}}, {don: 50});
imp('neutralité avec un allié', {allie: true}, {neutre: true});
imp('neutralité sous un même roi', {union: true}, {neutre: true});
imp('trois mois de subsides', {or: {fra: 100, ang: 500}}, {don: 50, aide: 20});
imp('prêteur sans capital', {or: {fra: 500, ang: 100}}, {pret: 200, emprunt: true});
imp('emprunt déjà en cours', {debiteurs: ['fra']}, {pret: 100, emprunt: true});
imp('prêt à un débiteur', {debiteurs: ['ang']}, {pret: 100});
imp('crédit suspendu', {jour: 100, defauts: {fra: 500}}, {pret: 100, emprunt: true});
imp('défaut ancien', {jour: 600, defauts: {fra: 500}}, {pret: 100, emprunt: true});

// ---- 3. Jugement par la cour b (evaluer) ----
const juges = [];
function juge(nom, e, x) {
  poser(e);
  E.regard = Object.assign({opinion: 0, confiance: 50, exposition: 0, rival: false}, e.regard);
  const c = Object.assign(B(), x);
  const r = ev(`evaluer('fra',${JSON.stringify(E.b)},${JSON.stringify(c)})`);
  const en = entree(c);
  en.b = E.b;
  en.regard = E.regard;
  en.marche = E.marche || null;
  en.temperament = E.temperament || 0;
  juges.push({nom, entree: en, attendu: r});
}
juge('accord commercial, cour neutre', {}, {});
juge('accord commercial, Provinces-Unies marchandes', {b: 'hol', or: {fra: 500, hol: 500}}, {});
juge('cour hostile', {regard: {opinion: -40, confiance: 20}}, {});
juge('cour favorable et exposée', {regard: {opinion: 30, confiance: 70, exposition: 40}}, {});
juge('ports pour une cour maritime', {}, {ports: true});
juge('ports pour une cour impériale', {b: 'esp', or: {fra: 500, esp: 500}}, {ports: true});
juge('neutralité longue avec un rival', {b: 'esp', or: {fra: 500, esp: 500}, regard: {rival: true, confiance: 40}}, {neutre: true, mois: 60});
juge('neutralité sans confiance', {regard: {confiance: 20}}, {neutre: true});
juge('livraisons, marché tendu', {marche: {stock: [5, 5, 5], besoin: [10, 10, 10]}}, {bien: 0, lots: 3});
juge('livraisons, marché garni', {marche: {stock: [20, 5, 5], besoin: [10, 10, 10]}}, {bien: 0, lots: 3});
juge('don et subsides', {}, {don: 200, aide: 15});
juge('prêt accordé', {or: {fra: 500, ang: 1000}}, {pret: 400});
juge('endettement trop risqué', {or: {fra: 1000, ang: 500}}, {pret: 400});
juge('emprunt accordé', {or: {fra: 500, ang: 1000}, regard: {confiance: 60}}, {pret: 300, emprunt: true});
juge('emprunt sans réserve', {or: {fra: 500, ang: 400}, regard: {confiance: 60}}, {pret: 300, emprunt: true});
juge('tempérament ombrageux', {temperament: -5}, {});
juge('refus qui appelle un don', {regard: {opinion: -20, confiance: 40}}, {});
juge('impossible : guerre', {guerre: true}, {});

// ---- 4. Dette d'un prêt (intérêt de 10 %) ----
const dettes = [0, 1, 9, 10, 99, 100, 333, 500].map(p => ({nom: `prêt de ${p}`, entree: {pret: p}, attendu: ev(`dette({pret:${p}})`)}));

publier('cours', {
  clauses: regle(['171-cours-europe : base, clauses'], 'code',
    'proposition complète (base + changements) → clauses retenues, ou null si une valeur est hors bornes', clauses),
  impossible: regle(['171-cours-europe : impossible'], 'code',
    'la France propose à l\'Angleterre ; debiteurs : couronnes qui doivent encore un prêt ; texte vide si possible', impossibles),
  evaluer: regle(['171-cours-europe : evaluer, profils'], 'code',
    'regard de la cour b sur a donné en entrée ; marche : stocks et besoins de b ; plus = don qui ferait accepter', juges),
  dette: regle(['171-cours-europe : dette'], 'code', 'somme à rembourser pour un prêt (10 % d\'intérêt, arrondi au-dessus)', dettes),
});
