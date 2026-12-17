'use strict';
// Fait tourner des morceaux de l'ancien jeu navigateur sous Node, sans Chromium.
// Le texte des règles est lu dans src/campagne/*.part (gelé, jamais modifié) puis
// évalué dans un bac à sable. Seul l'entourage (état, carte, journal) est simulé.
const fs = require('node:fs'), path = require('node:path'), vm = require('node:vm');
const RACINE = path.resolve(__dirname, '../..');
const SRC = path.join(RACINE, 'src/campagne');
const REFERENCES = path.join(RACINE, 'jeu/tests/references');
const cache = new Map();

function lignes(bloc) {
  if (!cache.has(bloc)) {
    const noms = fs.readdirSync(SRC).filter(n => n.startsWith(bloc + '-') && n.endsWith('.part'));
    if (noms.length !== 1) throw Error('Bloc introuvable ou ambigu : ' + bloc);
    cache.set(bloc, {nom: noms[0], lignes: fs.readFileSync(path.join(SRC, noms[0]), 'utf8').split('\n')});
  }
  return cache.get(bloc);
}
function trouver(bloc, debut) {
  const f = lignes(bloc), i = f.lignes.findIndex(l => l.startsWith(debut));
  if (i < 0 || f.lignes.findIndex((l, k) => k > i && l.startsWith(debut)) >= 0)
    throw Error(`Repère absent ou en double dans ${f.nom} : ${debut}`);
  return {f, i};
}
// n lignes à partir de l'unique ligne qui commence par `debut`.
function ligne(bloc, debut, n = 1) {
  const {f, i} = trouver(bloc, debut);
  return f.lignes.slice(i, i + n).join('\n');
}
// De l'unique ligne qui commence par `debut` jusqu'à la fermeture de ses accolades.
function corps(bloc, debut) {
  const {f, i} = trouver(bloc, debut);
  let ouvert = 0, vu = false;
  for (let k = i; k < f.lignes.length && k < i + 80; k++) {
    for (const c of f.lignes[k]) {
      if ('{(['.includes(c)) { ouvert++; vu = true; }
      else if ('})]'.includes(c)) ouvert--;
    }
    if (vu && ouvert === 0) return f.lignes.slice(i, k + 1).join('\n');
  }
  throw Error(`Accolades non refermées dans ${f.nom} : ${debut}`);
}
// Évalue les extraits dans un monde neuf. `entourage` fournit ce que la règle
// lit autour d'elle. Rend une fonction qui évalue une expression dans ce monde.
function monde(entourage, extraits) {
  const ctx = vm.createContext({Math, JSON, console, Object, Array, Number, isFinite, ...entourage});
  vm.runInContext(extraits.join('\n;\n'), ctx, {filename: 'ancien-jeu.js'});
  return code => vm.runInContext(code, ctx);
}
// Jour de campagne qui tombe dans la saison voulue (jour 0 = 1er mars 1607).
const JOUR_DE = {Printemps: 0, 'Été': 90, Automne: 180, Hiver: 270};
const copie = o => JSON.parse(JSON.stringify(o));

// Écrit le fichier de références, ou vérifie avec --verifier qu'il n'a pas bougé.
function publier(domaine, regles) {
  const total = Object.values(regles).reduce((n, r) => n + r.cas.length, 0);
  // Un cas par ligne : le fichier reste lisible et ses différences aussi.
  const blocs = Object.entries(regles).map(([nom, r]) =>
    `  ${JSON.stringify(nom)}: {\n   "origine": ${JSON.stringify(r.origine)},\n   "mode": ${JSON.stringify(r.mode)},\n` +
    `   "note": ${JSON.stringify(r.note)},\n   "cas": [\n` +
    r.cas.map(c => '    ' + JSON.stringify(c)).join(',\n') + '\n   ]\n  }');
  const texte = `{\n "version": 1,\n "domaine": ${JSON.stringify(domaine)},\n` +
    ` "source": "Ancien jeu navigateur BRAVE NEW WORLD, src/campagne (gelé)",\n` +
    ` "genere_par": "node outils/regles/${domaine}.cjs",\n "regles": {\n${blocs.join(',\n')}\n }\n}\n`;
  JSON.parse(texte);
  const fichier = path.join(REFERENCES, domaine + '.json');
  if (process.argv.includes('--verifier')) {
    if (!fs.existsSync(fichier) || fs.readFileSync(fichier, 'utf8') !== texte) {
      console.error(`${domaine} : les références ne correspondent plus à l'ancien jeu.`);
      process.exitCode = 1;
    } else console.log(`${domaine} : ${Object.keys(regles).length} règles, ${total} cas, identiques.`);
    return;
  }
  fs.mkdirSync(REFERENCES, {recursive: true});
  fs.writeFileSync(fichier, texte);
  console.log(`${domaine} : ${Object.keys(regles).length} règles, ${total} cas écrits dans jeu/tests/references/${domaine}.json`);
}
// Une règle : son origine dans l'ancien jeu, la façon dont les cas sont obtenus
// ('code' = texte d'origine exécuté, 'formule' = formule recopiée faute de pouvoir
// isoler le code), et la liste des cas {nom, entree, attendu}.
const regle = (origine, mode, note, cas) => ({origine, mode, note, cas});

module.exports = {ligne, corps, monde, publier, regle, copie, JOUR_DE};
