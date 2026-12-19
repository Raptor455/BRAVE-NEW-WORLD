#!/usr/bin/env node
/* Atelier des régiments : patrons, livrées, choix de tenue et dessins des drapeaux,
   relus dans les blocs gelés de l'ancien jeu (src/campagne/003, src/commun/figurines-1607).
   Écrit jeu/donnees/atelier/atelier.json. Rien n'est saisi ici : tout vient des sources.

     node outils/donnees/atelier.cjs             écrit le fichier
     node outils/donnees/atelier.cjs --verifier  échoue s'il ne correspond plus aux sources */
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm');
const RACINE = path.resolve(__dirname, '..', '..');
const SORTIE = path.join(RACINE, 'jeu', 'donnees', 'atelier', 'atelier.json');
const lire = f => fs.readFileSync(path.join(RACINE, f), 'utf8');
const atelier = lire('src/campagne/003-atelier-unites-composees-par-le-joueur.part');
const figurines = lire('src/commun/figurines-1607.part');
// Morceau du bloc entre deux repères, exécuté seul.
const morceau = (t, debut, fin) => {
  const i = t.indexOf(debut), j = t.indexOf(fin, i);
  if (i < 0 || j < 0) throw new Error('repère introuvable : ' + debut);
  return t.slice(i, j);
};
const ctx = vm.createContext({ ME: () => 'fra' });
vm.runInContext(morceau(atelier, 'const WS1607=', 'function wsPSStats') +
  morceau(figurines, 'const motifs1607=', 'function sceaux1607') +
  ';this.r={WS1607,WS_DRILL,WS_CLOTH,WS_MOTIFS,WS_ARMES,WS_CHEFS,WS_PLUMES,WS_BOTTES,WS_COUPE,WS_LIVREES,' +
  'series:Object.fromEntries(Object.keys(WS_SERIES).map(p=>[p,WS_SERIES[p].map((_,i)=>wsSerie(p,i))])),' +
  'livrees:WS_LIVREES.map(([nom],i)=>({nom,teintes:wsLivree(i)})),defaut:wsPSDesign("mousquet",{}),motifs1607,armes1607};', ctx);
const r = ctx.r;
const nettoyer = d => { const c = { ...d }; delete c.id; delete c.side; return c; };
const sortie = {
  version: 1,
  sources: ['src/campagne/003-atelier-unites-composees-par-le-joueur.part (WS1607, WS_DRILL, WS_SERIES, WS_PATRONS, WS_LIVREES, wsPSDesign)',
    'src/commun/figurines-1607.part (motifs1607, armes1607, sceaux1607)',
    'Repères visuels du Rijksmuseum : Moreelse, quartier III (1616), pavillon bourguignon (1570-1630). Interprétations graphiques, sans uniforme réglementaire en 1607.'],
  // corps : dotation, tenue, rôle (le moral de référence de la V250 suit une autre échelle : non repris)
  corps: Object.fromEntries(Object.entries(r.WS1607).map(([k, v]) => [k, { dotation: v[0], tenue: v[1], role: v[2] }])),
  // instruction : nom, multiplicateur du prix, multiplicateur du délai, moral ajouté
  instruction: Object.fromEntries(Object.entries(r.WS_DRILL).map(([k, v]) => [k, { nom: v[0], prix: v[1], delai: v[2], moral: v[3] }])),
  etoffes: Object.fromEntries(Object.entries(r.WS_CLOTH).map(([k, v]) => [k, { nom: v[0], couleur: v[1] }])),
  choix: {
    coupe: r.WS_COUPE, coiffe: r.WS_CHEFS, bottes: r.WS_BOTTES, plume: r.WS_PLUMES,
    chef: r.WS_CHEFS, bottesChef: r.WS_BOTTES, panache: r.WS_PLUMES,
    robe: { mix: 'Variée', bai: 'Bai', noir: 'Noir', gris: 'Gris', alezan: 'Alezan' },
    selle: { simple: 'Simple', brode: 'Brodé', frange: 'À franges' },
    pattern: r.WS_MOTIFS, embleme: r.WS_ARMES,
    place: { centre: 'Centre', canton: 'Canton', trio: 'Deux et un', paire: 'Paire', quatre: 'Quatre coins' }
  },
  defaut: nettoyer(r.defaut),
  livrees: r.livrees,
  patrons: Object.fromEntries(Object.entries(r.series).map(([p, l]) => [p, l.map(nettoyer)])),
  // Drapeaux : chemins SVG dans un repère de 200 × 100 (champ) et 100 × 100 (emblème).
  drapeaux: { motifs: r.motifs1607, armes: r.armes1607,
    sceaux: { centre: [[100, 50, 82]], canton: [[32, 28, 48]], trio: [[54, 28, 41], [146, 28, 41], [100, 73, 41]],
      paire: [[49, 50, 68], [151, 50, 68]], quatre: [[47, 26, 43], [153, 26, 43], [47, 74, 43], [153, 74, 43]] } }
};
// Contrôle : les sceaux recopiés sont ceux de sceaux1607.
vm.runInContext(morceau(figurines, 'function sceaux1607', 'const pavillons1607') + ';this.s=sceaux1607;', ctx);
for (const [place, l] of Object.entries(sortie.drapeaux.sceaux))
  if (JSON.stringify(ctx.s({ place })) !== JSON.stringify(l)) throw new Error('sceaux différents : ' + place);
// Deux niveaux dépliés, le reste sur une ligne : un patron ou une livrée par ligne.
const ecrire = (v, n) => n >= 2 || v === null || typeof v !== 'object' ? JSON.stringify(v) :
  Array.isArray(v) ? '[\n' + v.map(x => ' '.repeat(n + 1) + ecrire(x, n + 1)).join(',\n') + '\n' + ' '.repeat(n) + ']' :
  '{\n' + Object.entries(v).map(([k, x]) => ' '.repeat(n + 1) + JSON.stringify(k) + ': ' + ecrire(x, n + 1)).join(',\n') + '\n' + ' '.repeat(n) + '}';
const texte = ecrire(sortie, 0) + '\n';
if (process.argv.includes('--verifier')) {
  if (!fs.existsSync(SORTIE) || fs.readFileSync(SORTIE, 'utf8') !== texte) { console.error('atelier.json ne correspond plus aux sources'); process.exit(1); }
  console.log('atelier.json conforme');
} else { fs.mkdirSync(path.dirname(SORTIE), { recursive: true }); fs.writeFileSync(SORTIE, texte); console.log('écrit', SORTIE, texte.length, 'octets'); }
