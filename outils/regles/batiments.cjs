'use strict';
// Références des bâtiments de ville (mode pays) : marché, port marchand, greniers et
// temple, leur coût, leur durée, leur plafond et l'achèvement des travaux. Bloc 057
// (BLD, build, ecoDaily), exécuté tel quel. Voir docs/regles/batiments.md.
const {ligne, corps, monde, publier, regle, copie} = require('./ancien.cjs');

const N = [], NI = {};
const S = {gold: {}, bld: {}, bq: {}, ord: {}, conq: {}, q: {}, siege: {}, armies: [], eco0: 1, day: 0};
const ev = monde({
  S, N, NI, ME: () => 'fra', ownerN: i => N[i].o, ordTarget: () => 50,
  log: () => {}, renderAll: () => {},
}, [
  ligne('057', 'const MINES='), ligne('057', 'const BLD={', 9), ligne('057', 'const bl='),
  corps('057', 'function ecoInit()'), corps('057', 'function ecoDaily()'), ligne('057', 'function build(id,k)', 2),
]);

// Un petit monde : Paris (taille 3, sans port), Rouen (taille 2, port), Lyon (espagnole).
function poser(or) {
  N.length = 0;
  for (const k in NI) delete NI[k];
  [{id: 'paris', n: 'Paris', o: 'fra', port: false, size: 3}, {id: 'rouen', n: 'Rouen', o: 'fra', port: true, size: 2},
    {id: 'lyon', n: 'Lyon', o: 'esp', port: false, size: 2}].forEach((n, i) => { n.i = i; N.push(n); NI[n.id] = i; });
  S.gold = {fra: or}; S.bld = {}; S.bq = {}; S.ord = {paris: 50, rouen: 50};
}
// Étapes : ["batir", lieu, k] ou ["jours", n] ; on note or, niveaux et travaux après chacune.
function derouler(or, etapes) {
  poser(or);
  const suite = [];
  for (const e of etapes) {
    if (e[0] === 'batir') ev(`build(${JSON.stringify(e[1])},${JSON.stringify(e[2])})`);
    else for (let d = 0; d < e[1]; d++) ev('ecoDaily()');
    const bq = {};
    for (const id in S.bq) bq[id] = {k: S.bq[id].k, d: S.bq[id].d};
    suite.push({or: S.gold.fra, bld: copie(S.bld), bq});
  }
  return suite;
}
const CAS = [
  ['marche_trois_niveaux', 1000, [['batir', 'paris', 'mar'], ['batir', 'paris', 'mar'], ['jours', 29], ['jours', 1],
    ['batir', 'paris', 'mar'], ['jours', 45], ['batir', 'paris', 'mar'], ['jours', 60], ['batir', 'paris', 'mar']]],
  ['port_et_greniers', 400, [['batir', 'paris', 'port'], ['batir', 'rouen', 'port'], ['batir', 'paris', 'gre'],
    ['jours', 40], ['batir', 'rouen', 'port'], ['batir', 'rouen', 'gre'], ['jours', 30], ['batir', 'paris', 'gre']]],
  ['tresor_et_maitre', 70, [['batir', 'paris', 'mur'], ['batir', 'paris', 'tem'], ['batir', 'lyon', 'mar'],
    ['jours', 30], ['batir', 'rouen', 'tem'], ['batir', 'paris', 'tem']]],
];
const constantes = {};
for (const k of ['mar', 'port', 'gre', 'tem']) {
  const B = ev(`BLD.${k}`);
  constantes[k] = {max: B.max, cout: B.cost, jours: B.days, port: !!B.need};
}
publier('batiments', {
  constantes: regle('057 BLD', 'code', 'Plafond, coût et durée de chaque niveau ; port : il faut un port.',
    [{nom: 'BLD', entree: {}, attendu: constantes}]),
  travaux: regle('057 build, ecoDaily', 'code',
    'Un chantier à la fois par ville, payé au départ, achevé quand sa durée est écoulée ; or, niveaux et jours restants après chaque étape.',
    CAS.map(([nom, or, etapes]) => ({nom, entree: {or, etapes}, attendu: derouler(or, etapes)}))),
});
