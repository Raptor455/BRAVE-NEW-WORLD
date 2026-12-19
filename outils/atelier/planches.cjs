#!/usr/bin/env node
/* Planches de figurines à teindre, pour l'atelier des régiments (jeu/affichage/tenues/, copiées dans le lot Windows avec affichage/).
   Redessine miniature1607 (src/commun/figurines-1607.part) dans Chromium, sans le reste
   de l'ancien jeu. Chaque planche vient en deux images :
     <nom>.webp   le dessin avec la veste, les chausses et le galon en noir ;
     <nom>-m.webp la part de chacune de ces trois étoffes dans chaque pixel (rouge : veste,
                  vert : chausses, bleu : galon).
   Le shader de l'atelier rend alors n'importe quelle tenue : base + Σ part × couleur.
   C'est exact, car le dessin est linéaire en la couleur des étoffes (aplats, dégradés
   vers des teintes fixes, traits translucides). Les officiers portent l'habit (rouge)
   et l'écharpe (bleu) à la place de la veste et du galon.

   Demande Node, Playwright (Chromium) et Python avec Pillow.

     NODE_PATH=$(npm root -g) node outils/atelier/planches.cjs */
'use strict';
const fs = require('fs'), path = require('path');
const {chromium} = require('playwright');
const RACINE = path.resolve(__dirname, '..', '..');
const SORTIE = path.join(RACINE, 'jeu', 'affichage', 'tenues');
const T = 160;
// Revue de l'atelier : un corps par planche, 8 temps de l'animation des musiciens.
// Infanterie : rang, officier, enseigne, tambour, fifre. Cavalerie : un cavalier par robe
// (bai, noir, gris, alezan), puis l'officier. Artillerie : la pièce seule.
// miniature1607 ne distingue que la pique et le genre : six planches suffisent
// (Atelier.planche_de_revue donne celle de chaque corps). [corps dessiné, genre]
const CORPS = {mousquet:['mousquet','inf'],piquiers:['piquiers','inf'],cuirass:['cuirass','cav'],reitres:['reitres','cav'],
  chevleg:['chevleg','cav'],canon:['canleg','art']};
// Carte : les quatre planches de lecture_armees.gd, 16 pas de marche et le repos (comme figurines04.cjs).
const CARTE = {infanterie:['mousquet','inf'],piquiers:['piquiers','inf'],cuirassiers:['cuirass','cav'],legers:['chevleg','lcav']};
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  p.on('pageerror', e => { console.error(e); process.exitCode = 1; });
  await p.setContent('<html><body></body></html>');
  await p.addScriptTag({content: fs.readFileSync(path.join(RACINE, 'src/commun/figurines-1607.part'), 'utf8')});
  const planches = await p.evaluate(({CORPS, CARTE, T}) => {
    const png = c => c.toDataURL('image/png').split(',')[1];
    // Trois étoffes teintées, le reste de la tenue aux valeurs par défaut de wsPSDesign.
    const tenue = (base, r, v, bl) => {
      const metal = ['cuirass','tercio','piquiers','reitres'].includes(base);
      return {veste:r,bas:v,passement:bl,habit:r,echarpe:bl,tapis:r,coupe:'galon',coiffe:metal?'morion':'feutre',
        bottes:'brun',plume:'simple',plumage:'#f7ecd4',chef:'large',panache:'double',plumeChef:'#c34430',
        bottesChef:'revers',robe:'mix',selle:'brode',bride:'#673e2c'};
    };
    // lignes : [[poste, robe, phase(j)]…] ; une image par jeu de couleurs.
    const dessiner = (base, k, lignes, colonnes, d) => {
      const c = document.createElement('canvas'); c.width = colonnes * T; c.height = lignes.length * T;
      const g = c.getContext('2d');
      lignes.forEach(([poste, robe, phase], i) => {
        for (let j = 0; j < colonnes; j++) {
          // robe passée en clair : la tenue « mix » garde celle de la ligne
          g.drawImage(miniature1607(base, d.veste, k, phase(j), robe, 0, poste, false, j, d), j * T, i * T, T, T);
        }
      });
      return g.getImageData(0, 0, c.width, c.height);
    };
    const decomposer = (nom, base, k, lignes, colonnes) => {
      const noir = '#000000', blanc = '#ffffff';
      const z = dessiner(base, k, lignes, colonnes, tenue(base, noir, noir, noir));
      const parts = [tenue(base, blanc, noir, noir), tenue(base, noir, blanc, noir), tenue(base, noir, noir, blanc)]
        .map(d => dessiner(base, k, lignes, colonnes, d));
      const w = z.width, h = z.height;
      const fond = document.createElement('canvas'); fond.width = w; fond.height = h;
      const masque = document.createElement('canvas'); masque.width = w; masque.height = h;
      const m = masque.getContext('2d').createImageData(w, h);
      for (let i = 0; i < z.data.length; i += 4) {
        for (let c = 0; c < 3; c++) {
          const a = parts[c].data;
          // part de l'étoffe : moyenne des trois canaux de l'écart blanc − noir
          m.data[i + c] = Math.max(0, Math.min(255, Math.round((a[i] + a[i + 1] + a[i + 2] - z.data[i] - z.data[i + 1] - z.data[i + 2]) / 3)));
        }
        m.data[i + 3] = 255;
      }
      fond.getContext('2d').putImageData(z, 0, 0);
      masque.getContext('2d').putImageData(m, 0, 0);
      return [nom, png(fond), png(masque)];
    };
    const r = [];
    for (const [nom, [base, k]] of Object.entries(CORPS)) {
      const cav = k !== 'inf' && k !== 'art';
      const repos = () => cav ? -1 : 0;
      const lignes = k === 'art' ? [['', 0, () => 0]] : cav ? [['', 0, repos], ['', 1, repos], ['', 2, repos], ['', 3, repos], ['officier', 1, repos]]
        : [['rang', 1, repos], ['officier', 0, repos], ['enseigne', 2, repos], ['tambour', 4, repos], ['fifre', 3, repos]];
      r.push(decomposer('revue-' + nom, base, k, lignes, k === 'art' ? 1 : 8));
    }
    for (const [nom, [base, k]] of Object.entries(CARTE)) {
      const cav = k !== 'inf';
      const pas = j => cav ? (j === 16 ? -1 : 32 + j) : (j === 16 ? 0 : 17 + j);
      const lignes = (cav ? [0, 1, 2, 3] : [0, 1, 2, 4]).map(robe => ['rang', robe, pas]);
      r.push(decomposer('carte-' + nom, base, k, cav ? lignes.map(([, robe]) => ['', robe, pas]) : lignes, 17));
    }
    return r;
  }, {CORPS, CARTE, T});
  // WebP sans perte : moins de 1 Mo par fichier (les planches de cavalerie dépassent en PNG).
  fs.mkdirSync(SORTIE, {recursive: true});
  const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'tenues-'));
  for (const [nom, fond, masque] of planches) {
    fs.writeFileSync(path.join(tmp, nom + '.png'), Buffer.from(fond, 'base64'));
    fs.writeFileSync(path.join(tmp, nom + '-m.png'), Buffer.from(masque, 'base64'));
  }
  require('child_process').execFileSync('python3', ['-I', '-c', `
import glob, os, sys
from PIL import Image
for f in glob.glob(os.path.join(sys.argv[1], '*.png')):
    im = Image.open(f)
    im = im.convert('RGB') if f.endswith('-m.png') else im
    im.save(os.path.join(sys.argv[2], os.path.basename(f)[:-4] + '.webp'), 'WEBP', lossless=True, method=6)
`, tmp, SORTIE]);
  fs.rmSync(tmp, {recursive: true});
  console.log(planches.length, 'planches écrites dans', SORTIE);
  await b.close();
})();
