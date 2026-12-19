#!/usr/bin/env node
/* Ponts de 1607 pour la simulation Godot (jeu/donnees/1607/ponts.json).
   Un pont est là où une route de l'atlas franchit un fleuve ou un bras de mer étroit (bloc 013,
   buildBridges). Les ponts sont relevés dans le réseau que l'ancien jeu a lui-même calculé :
   jeu/donnees/provinces55.json, fabriqué par jeu/outils/geographie.cjs (édition hors ligne).

     node outils/donnees/ponts.cjs             écrit le fichier
     node outils/donnees/ponts.cjs --verifier  échoue s'il a changé

   Les positions sont celles de la carte (km), comme les tracés de routes.json. */
'use strict';
const fs = require('fs'), path = require('path');
const RACINE = path.resolve(__dirname, '..', '..');
const SOURCE = path.join(RACINE, 'jeu', 'donnees', 'provinces55.json');
const SORTIE = path.join(RACINE, 'jeu', 'donnees', '1607', 'ponts.json');

const grille = JSON.parse(fs.readFileSync(SOURCE, 'utf8')).grille;
const reseau = typeof grille.reseau === 'string' ? JSON.parse(grille.reseau) : grille.reseau;
const routes = JSON.parse(fs.readFileSync(path.join(RACINE, 'jeu', 'donnees', '1607', 'routes.json'), 'utf8'));
const paires = new Set(routes.troncons.map(t => t.a + '|' + t.b));
const r2 = v => Math.round(v * 100) / 100;

const ponts = reseau.ponts.map(p => {
  const v = reseau.voies[p.k], a = reseau.lieux[v.a][0], b = reseau.lieux[v.b][0];
  if (!paires.has(a + '|' + b)) throw new Error(`pont ${p.id} : tronçon ${a} / ${b} absent de routes.json`);
  const o = {id: p.id, a, b, x: r2(p.x), y: r2(p.y), riviere: p.riv, route: p.road};
  if (p.sea) o.mer = true;
  return o;
});
const texte = JSON.stringify({
  version: 1,
  sources: ['src/campagne/013-eau-cotes-precises-fleuves-et-ponts.part (buildBridges, bridgesDaily)',
    'réseau calculé par l’ancien jeu : jeu/outils/geographie.cjs → donnees/provinces55.json'],
  ponts,
}, null, 0).replace(/\},\{/g, '},\n{') + '\n';

if (process.argv.includes('--verifier')) {
  if (!fs.existsSync(SORTIE) || fs.readFileSync(SORTIE, 'utf8') !== texte) {
    console.error('ponts.json ne correspond plus au réseau : relancer node outils/donnees/ponts.cjs');
    process.exit(1);
  }
  console.log(ponts.length, 'ponts conformes');
} else {
  fs.writeFileSync(SORTIE, texte);
  console.log(ponts.length, 'ponts écrits dans', path.relative(RACINE, SORTIE));
}
