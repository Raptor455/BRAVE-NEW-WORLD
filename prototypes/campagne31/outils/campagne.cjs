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
// Même édition et même carte que lors de l'export. Une copie ancienne ou
// abîmée doit simplement reprendre le calcul complet au démarrage.
const sha = data => require('node:crypto').createHash('sha256').update(data).digest('hex');
const signature = root => sha(['index.html','carte/lecteur.js','empreintes.json']
  .map(n=>sha(fs.readFileSync(path.join(root,n)))).join(''));
const initialiser='buildRelief();buildTGrid();routeEdges();';
function preparerProvinces(html,root){
  const fichier=path.join(__dirname,'../donnees/provinces55.json');
  if(!fs.existsSync(fichier))return html;
  try{
    const {source,somme,grille}=JSON.parse(fs.readFileSync(fichier,'utf8'));
    if(source!==signature(root)||somme!==sha(JSON.stringify(grille)))return html;
    const {G,gw,gh,villes,series}=grille;
    if(![G,gw,gh].every(n=>Number.isSafeInteger(n)&&n>0)||
      !Array.isArray(villes)||!Array.isArray(series)||series.length%2)return html;
    let total=0;
    for(let i=0;i<series.length;i+=2){
      const v=series[i],n=series[i+1];
      if(!Number.isSafeInteger(v)||v< -1||v>=villes.length||!Number.isSafeInteger(n)||n<1)return html;
      total+=n;
    }
    if(total!==gw*gh)return html;
    const debut='NP=gw*gh,nT=towns.length;',fin='TLAB={lab,G,gw,gh};';
    const a=html.indexOf(debut),b=html.indexOf(fin);
    if(a<0||b<a||a!==html.lastIndexOf(debut)||b!==html.lastIndexOf(fin))return html;
    const suite=a+debut.length;
    const donnees=JSON.stringify(grille).replaceAll('<','\\u003c');
    // Les voies sont celles d’avant le calcul des courbes de navigation.
    // La simulation garde la construction du relief et les événements qui
    // affectent ultérieurement les ponts ou la circulation.
    if(typeof grille.reseau==='string'&&html.indexOf(initialiser)>b&&
       html.indexOf(initialiser)===html.lastIndexOf(initialiser)){
      html=html.replace(initialiser,`buildRelief();buildTGrid();
        {
          const r=window.__reseau55&&JSON.parse(window.__reseau55);
          delete window.__reseau55;
          if(r&&JSON.stringify(N.map(n=>[n.id,n.x,n.y]))===JSON.stringify(r.lieux)){
            EDGES.length=0;
            for(const e of r.voies)EDGES.push(e);
            ADJ=r.voisins;
            BR=r.ponts;
            BR.forEach((pont,i)=>{BRI[pont.id]=i});
            window.__routes55=true;
          }else routeEdges();
        }`);
    }
    // La grille et les routes sont réutilisables uniquement si les villes
    // ont les mêmes coordonnées dans le même ordre.
    return html.slice(0,suite)+`
      const grille55=${donnees};
      const lab=(()=>{
        if(MONDE&&G===grille55.G&&gw===grille55.gw&&gh===grille55.gh&&
          JSON.stringify(towns.map(n=>[n.id,n.x,n.y]))===JSON.stringify(grille55.villes)){
          const a=new Int16Array(NP),r=grille55.series;
          for(let i=0,p=0;i<r.length;i+=2){a.fill(r[i],p,p+r[i+1]);p+=r[i+1]}
          window.__provinces55=true;
          window.__reseau55=grille55.reseau;
          return a;
        }
        ${html.slice(suite,b)}
        return lab;
      })();
    `+html.slice(b);
  }catch(e){
    console.warn('Recalcul des provinces',e.message.slice(0,140));
    return html;
  }
}
async function ouvrir(action,{terroirs=false,godot=false,navigateur=null,exporter=false}={}) {
  const root = process.env.BNW_MONDE;
  if (!root || !fs.existsSync(path.join(root, 'carte/lecteur.js'))) throw Error('BNW_MONDE hors ligne requis');
  const fichier = path.resolve(root, 'index.html');
  let html = fs.readFileSync(fichier, 'utf8')
    .replace('return {cite,village,echelleVillage,cultures,',s=>terroirs?s+'parcelles,':s)
    .replace('function dive(payload){','function dive(payload){if(window.__dive38)return window.__dive38(payload);');
  if(exporter){
    if(!html.includes(initialiser)||html.indexOf(initialiser)!==html.lastIndexOf(initialiser))
      throw Error('Initialisation du réseau introuvable');
    html=html.replace(initialiser,initialiser+`
      window.__export55=JSON.stringify({
        lieux:N.map(n=>[n.id,n.x,n.y]),voies:EDGES,voisins:ADJ,ponts:BR
      });`);
  }
  let direct=false;
  if(godot){
    html=require('./economie102.cjs').preparer(html);
    html=preparerProvinces(html,root);
    // Le scénario passe par les mêmes boutons, sans animer le menu invisible.
    const fin=/requestAnimationFrame\(frame\);\s*\},20\);/;
    const accueil='setTimeout(chgAccueil,wait+450)',depart='setTimeout(chgFin,1300)';
    direct=fin.test(html)&&html.includes(accueil)&&html.includes(depart);
    if(direct)html=html.replace(accueil,'chgAccueil()').replace(depart,'chgFin()')
      .replace(fin,'window.__prete55=true;},20);');
    // Point d'intégration de la marche dans la copie en mémoire uniquement.
    // Les franchissements et l'ancienne formule demeurent disponibles.
    const pas='a.x+=(L.x-a.x)*budget/need;a.y+=(L.y-a.y)*budget/need;';
    if(html.indexOf(pas)>=0&&html.indexOf(pas)===html.lastIndexOf(pas))
      html=html.replace(pas,'if(!window.__deplacer53?.(a,L,sp,budget)){'+pas+'}');
  }
  const i = html.lastIndexOf('/* ================= BOUCLE');
  if (i < 0) throw Error('Boucle de campagne introuvable');
  const br = navigateur || await chromium.launch({headless:true});
  let page;
  try {
    page = await br.newPage({viewport:{width:1600,height:900}, offline:true});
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
    if(direct){
      await page.waitForFunction(()=>window.__prete55&&!!document.querySelector('#chgNew'),null,{timeout:90000,polling:50});
      await ev(`$('chgNew').click();document.querySelector('#stPeo [data-peo=fra]').click();true`);
    }else{
      await page.click('#chgNew',{timeout:90000});
      await page.click('#stPeo [data-peo=fra]');
    }
    await ev(`(()=>{const rng=Math.random;let seed=16070301;
      Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
      try{$('stGo').click()}finally{Math.random=rng}
    })()`);
    if(direct){
      await page.waitForFunction(()=>!!document.getElementById('mGo'),null,{timeout:90000,polling:50});
      await ev(`$('mGo').click();if(ME()!=='fra'||S.bnw!==1607||S.day!==0)throw Error('Départ de campagne invalide');true`);
    }else{
      await page.click('#mGo',{timeout:90000});
      await page.mouse.move(2,2);
    }
    await ev(`S.paused=true;S.speed=1;horizon20.choisir(9);computeVis();
      centerOn(N[NI.paris].x,N[NI.paris].y,.38);true`);
    const res = await action({page,ev,erreurs,version:br.version()});
    if(erreurs.length)throw Error(erreurs.join(', '));
    return res;
  } finally {
    if(navigateur)await page?.context().close();
    else await br.close();
  }
}
module.exports = {ouvrir, sortie, ecrire, signature, sha};
