#!/usr/bin/env node
/* Tronçons de route de 1607 pour la simulation Godot (jeu/donnees/1607/routes.json).
   Les longueurs, le type de route, le facteur de terrain et le point le plus haut de chaque tronçon
   dépendent du relief : ils sont calculés par l'ancien jeu lui-même, ouvert sans écran dans Chromium.

     BNW_MONDE=<édition hors ligne> node outils/donnees/routes.cjs             écrit le fichier
     BNW_MONDE=<édition hors ligne> node outils/donnees/routes.cjs --verifier  échoue s'il a changé

   L'édition hors ligne se fabrique comme dans la CI (controle.yml) : npm pack des cinq dépendances
   dans un dossier vendor, puis python3 outils/hors-ligne.py vendor <dossier neuf>.

   Deux réseaux :
   - « atlas » : les routes de la carte du monde (blocs 011 et 014), entre les 397 lieux de lieux.json,
     telles que l'ancien jeu les trace sur le relief ; les liaisons de mer et les détroits en font partie.
   - « localites » : les liaisons du réseau détaillé d'Europe (localites.json), tracées sur le relief
     par la même règle que les pistes de l'atlas (shapeRoad, dryLine, edgeStats). Une paire déjà reliée
     par l'atlas garde le tronçon de l'atlas. */
'use strict';
const fs = require('fs'), path = require('path');
const RACINE = path.resolve(__dirname, '..', '..');
const SORTIE = path.join(RACINE, 'jeu', 'donnees', '1607', 'routes.json');
const VERSION = 1;
const {ouvrir} = require(path.join(RACINE, 'jeu', 'outils', 'campagne.cjs'));

const localites = JSON.parse(fs.readFileSync(path.join(RACINE, 'jeu', 'donnees', '1607', 'localites.json'), 'utf8'));
const lieux = JSON.parse(fs.readFileSync(path.join(RACINE, 'jeu', 'donnees', '1607', 'lieux.json'), 'utf8'));

// Code exécuté dans la page de l'ancien jeu, une fois la campagne de 1607 lancée.
const CALCUL = `(()=>{
  const L=${JSON.stringify(localites.lieux.map(l => [l.id, l.lon, l.lat]))};
  const R=${JSON.stringify(localites.routes)};
  const r3=v=>Math.round(v*1000)/1000;
  const out=[];
  for(const e of EDGES)out.push({a:N[e.a].id,b:N[e.b].id,km:r3(e.km),type:e.type,tf:r3(e.tf),
    sommet:Math.round(e.top||0),reseau:'atlas'});
  const pos={};for(const [id,lon,lat] of L)pos[id]=NI[id]!=null?[N[NI[id]].x,N[NI[id]].y]:prj(lon,lat);
  const vus=new Set(EDGES.map(e=>[N[e.a].id,N[e.b].id].sort().join('|')));
  for(const ch of R)for(let i=1;i<ch.length;i++){
    const [a,b]=[ch[i-1],ch[i]].sort(),k=a+'|'+b;if(a===b||vus.has(k))continue;vus.add(k);
    const P=dryLine(shapeRoad(pos[a],pos[b],'piste'));let ln=0,tfs=0,top=0;
    for(let q=1;q<P.length;q++){const l=Math.hypot(P[q][0]-P[q-1][0],P[q][1]-P[q-1][1]),mx=(P[q][0]+P[q-1][0])/2,my=(P[q][1]+P[q-1][1])/2;
      top=Math.max(top,demH(mx,my));tfs+=(isMountain(mx,my)?.75:terrainAt(mx,my)==='marais'?.8:1)*l;ln+=l}
    out.push({a,b,km:r3(Math.max(.5,ln)),type:'piste',tf:r3(Math.max(.55,ln?tfs/ln:1)),sommet:Math.round(top),reseau:'localites'});
  }
  return JSON.stringify(out);
})()`;

(async () => {
  const troncons = JSON.parse(await ouvrir(async ({ev}) => ev(CALCUL)));
  const ids = new Set([...lieux.lieux.map(l => l.id), ...localites.lieux.map(l => l.id)]);
  for (const t of troncons) if (!ids.has(t.a) || !ids.has(t.b)) throw new Error('lieu inconnu : ' + t.a + ' / ' + t.b);
  const types = {};
  for (const t of troncons) types[t.type] = (types[t.type] || 0) + 1;
  const tete = {
    version: VERSION,
    sources: ['Blocs 011-geographie-calculee et 014-routes-sur-le-relief (tracé, longueur, tf, sommet)',
      'jeu/donnees/1607/localites.json (liaisons du réseau d\'Europe)', 'Calcul : outils/donnees/routes.cjs'],
    types: {via: 'grand chemin pavé', route: 'route', piste: 'piste', chemin: 'chemin de terre', col: 'col',
      mer: 'liaison de mer', detroit: 'détroit franchi à pied ou en bac'},
  };
  // Un tronçon par ligne : le fichier reste lisible et ses différences aussi.
  const texte = JSON.stringify(tete, null, 1).replace(/\n}$/, ',\n "troncons": [\n') +
    troncons.map(t => '  ' + JSON.stringify(t)).join(',\n') + '\n ]\n}\n';
  JSON.parse(texte);
  if (process.argv.includes('--verifier')) {
    if (!fs.existsSync(SORTIE) || fs.readFileSync(SORTIE, 'utf8') !== texte) {
      console.error('routes.json ne correspond plus à l\'ancien jeu.');
      process.exitCode = 1;
    } else console.log('routes.json identique (' + troncons.length + ' tronçons).');
    return;
  }
  fs.writeFileSync(SORTIE, texte);
  console.log(troncons.length + ' tronçons écrits', JSON.stringify(types), Math.round(texte.length / 1024) + ' Ko');
})().catch(e => { console.error(e); process.exit(1); });
