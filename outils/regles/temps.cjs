'use strict';
// Références du calendrier et du pas de temps. Voir docs/regles/temps.md.
const {ligne, monde, publier, regle} = require('./ancien.cjs');

const ev = monde({MONDE: true, S: {day: 0}, latOf: (x, y) => y}, [
  ligne('016', 'const MONTHS='),
  ligne('016', 'const AN0='),
  ligne('016', 'function cal(d)'),
  ligne('016', 'const season='),
  ligne('014', 'const SEAS_INV='),
  ligne('014', 'const seasonAt='),
  ligne('002', 'const SEA_KMD='),
  // Le texte de la date vient de l'adaptateur de la V250 (simulation.cjs).
  "const date=j=>{const c=cal(Math.floor(j));return (c.dm===1?'1er':c.dm)+' '+MONTHS[c.mo]+' '+c.year}",
]);

const jours = [0, 1, 29, 30, 59, 89, 90, 91, 179, 180, 269, 270, 299, 300, 359, 360, 659, 660, 3600, 38159, 38160, 38519];
const calendrier = jours.map(jour => {
  const c = ev(`cal(${jour})`);
  return {nom: `jour ${jour}`, entree: {jour},
    attendu: {jour_du_mois: c.dm, mois: c.mo + 1, annee: c.year, saison: c.season, date: ev(`date(${jour})`)}};
});

const fractions = [0, 0.5, 29.984375, 30, 300.25, 659.999].map(jour => ({
  nom: `jour ${jour}`, entree: {jour}, attendu: ev(`date(${jour})`)}));

// Le sud de l'équateur vit la saison opposée (latitude en degrés, nord positif).
const saisons = [];
for (const saison of ['Printemps', 'Été', 'Automne', 'Hiver'])
  for (const latitude of [48.9, 0, -0.1, -12, -33.5])
    saisons.push({nom: `${saison} à ${latitude}°`, entree: {saison, latitude},
      attendu: ev(`seasonAt(0,${latitude},${JSON.stringify(saison)})`)});

// Le pas de temps est repris de tick (bloc 020) : le jour avance de dd, puis
// la règle quotidienne joue une fois par jour entier franchi, et la clôture
// mensuelle joue les jours multiples de 30.
const avancer = (jour, dd) => {
  const avant = Math.floor(jour), apres = jour + dd, quotidiens = [];
  for (let k = 0; k < Math.floor(apres) - avant; k++) quotidiens.push(avant + k + 1);
  return {jour: apres, quotidiens, clotures: quotidiens.filter(d => d % 30 === 0)};
};
const pas = [[0, 1 / 64], [0.984375, 1 / 64], [29.984375, 1 / 64], [29.5, 1], [28.25, 2.5], [58, 3], [89.984375, 0.03125],
  [0, 0], [359.75, 0.25], [119.5, 0.25], [0, 30], [299.984375, 0.015625]]
  .map(([jour, dd]) => ({nom: `jour ${jour} + ${dd}`, entree: {jour, dd}, attendu: avancer(jour, dd)}));

publier('temps', {
  calendrier: regle(['016-outils : cal, MONTHS, AN0'], 'code',
    'Douze mois de trente jours ; jour 0 = 1er mars 1607 ; mois de 1 (janvier) à 12.', calendrier),
  date_en_toutes_lettres: regle(['016-outils : cal', 'prototypes/campagne31/outils/simulation.cjs : date'], 'code',
    'Le jour fractionnaire est arrondi vers le bas.', fractions),
  saison_selon_latitude: regle(['014-routes : SEAS_INV, seasonAt'], 'code',
    'Saisons inversées au sud de l’équateur (latitude strictement négative).', saisons),
  pas_de_temps: regle(['020-simulation : tick, daily'], 'formule',
    'tick ne peut pas tourner seul pour cette mesure : la formule de ses trois premières lignes est recopiée.', pas),
  constantes: regle(['002-regiments : DAY_S', 'prototypes/campagne31/deplacement.gd : PAS'], 'code',
    'Secondes réelles par jour à vitesse 1, et pas fixes par jour de la V250.',
    [{nom: 'secondes par jour', entree: {}, attendu: ev('DAY_S')}, {nom: 'pas par jour (V250)', entree: {}, attendu: 64}]),
});
