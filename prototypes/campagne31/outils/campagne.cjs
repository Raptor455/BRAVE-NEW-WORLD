'use strict';
// Ouvre exclusivement une édition de test produite par outils/hors-ligne.py.
// Aucun serveur, aucun profil du joueur, pas de modification de la page sur disque.
const fs = require('node:fs'), path = require('node:path');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');
const sortie = process.env.BNW_MESURES || path.join(__dirname, '../rapport');
const ecrire = (nom, obj) => {
  fs.mkdirSync(sortie, {recursive:true});
  fs.writeFileSync(path.join(sortie, nom), JSON.stringify(obj));
};
async function ouvrir(action,{terroirs=false,godot=false}={}) {
  const root = process.env.BNW_MONDE;
  if (!root || !fs.existsSync(path.join(root, 'carte/lecteur.js'))) throw Error('BNW_MONDE hors ligne requis');
  const fichier = path.resolve(root, 'index.html');
  const html = fs.readFileSync(fichier, 'utf8')
    .replace('return {cite,village,echelleVillage,cultures,',s=>terroirs?s+'parcelles,':s)
    .replace('function dive(payload){','function dive(payload){if(window.__dive38)return window.__dive38(payload);');
  const i = html.lastIndexOf('/* ================= BOUCLE');
  if (i < 0) throw Error('Boucle de campagne introuvable');
  const br = await chromium.launch({headless:true});
  try {
    const page = await br.newPage({viewport:{width:1600,height:900}, offline:true});
    const erreurs = [];
    page.on('pageerror', e => {erreurs.push(e.message); console.error(e.message.slice(0,220))});
    const url = pathToFileURL(fichier).href;
    // Dans la campagne Godot, seule la scène native produit les images.
    // Les essais web et exports de données gardent leur rendu habituel.
    const rendu=godot?'imageCarte=()=>{};drawDynamic=()=>{};':'';
    await page.route(url, r => r.fulfill({contentType:'text/html; charset=utf-8',
      body:html.slice(0,i) + rendu + '\nwindow.__essai31 = code => eval(code);\n' + html.slice(i)}));
    await page.goto(url, {timeout:90000});
    const ev = code => page.evaluate(c => window.__essai31(c), code);
    await page.click('#chgNew',{timeout:90000});
    await page.click('#stPeo [data-peo=fra]');
    await ev(`(()=>{const rng=Math.random;let seed=16070301;
      Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
      try{$('stGo').click()}finally{Math.random=rng}
    })()`);
    await page.click('#mGo',{timeout:90000});
    await page.mouse.move(2,2);
    await ev(`S.paused=true;S.speed=1;horizon20.choisir(9);computeVis();
      centerOn(N[NI.paris].x,N[NI.paris].y,.38);true`);
    const res = await action({page,ev,erreurs,version:br.version()});
    if(erreurs.length)throw Error(erreurs.join(', '));
    return res;
  } finally { await br.close(); }
}
module.exports = {ouvrir, sortie, ecrire};
