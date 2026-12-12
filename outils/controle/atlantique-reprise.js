'use strict';
// Convois de la Compagnie de l'Atlantique après sauvegarde et reprise (ticket #29).
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/atlantique-reprise.js
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js)
//
// Complète atlantique.js (règles du bloc 153 isolées dans un contexte node) et atlantique-jeu.js
// (affrètement depuis l'interface puis reprise sans recharger la page). Ici la reprise est réelle :
// la page est rechargée et la partie reprise par « Continuer la campagne », comme un joueur.
//   1. Brest → Port-Royal, sauvegarde en mer : la suite continue et la suite reprise donnent le même
//      jour d'arrivée, les mêmes stocks, le même trésor, et une seule livraison.
//   2. Une sauvegarde faite après l'arrivée et reprise ne livre rien une seconde fois ; le délai de
//      90 jours entre deux affrètements et le compteur des convois survivent à la reprise.
//   3. Foire avec les Mi'kmaq, traité de commerce modifié en route, avec une reprise en mer :
//      traité tenu, traité rompu, traité expiré, traité à terme le jour même de l'arrivée (clos avant le
//      débarquement, comme dans le jeu où trDaily passe avant comDaily) puis le lendemain, traité rompu puis
//      signé de nouveau avant l'arrivée.
// La navigation passe par comDaily (arrivées, mer) et trDaily (échéances), jour après jour, avec
// Math.random bloqué au plus haut pendant le trajet : ni prise ni pirate, pour comparer deux suites.
// Le reste de la campagne (IA, mois de commerce, armées) ne tourne pas pendant ces trajets.

const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), assert = require('node:assert/strict');

const DEPOT = path.resolve(__dirname, '..', '..'), RAPPORT = path.join(__dirname, 'rapport');
const BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB;

// Même service que controle.js : pages du dépôt, accès de test window.__ev ajouté en mémoire.
function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')],
    [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')], [/FBXLoader/, find('three', 'examples/js/loaders/FBXLoader.js')],
    [/NURBSCurve/, find('three', 'examples/js/curves/NURBSCurve.js')], [/NURBSUtils/, find('three', 'examples/js/curves/NURBSUtils.js')],
    [/fflate/, find('three', 'examples/js/libs/fflate.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f;
  return null;
}
function serveur() {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (p === '/index.html') { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); corps = Buffer.from(i < 0 ? t : t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(corps);
  });
  return new Promise(ok => srv.listen(0, () => ok(srv)));
}

// ---------- dans la page
// Compteur de livraisons (avec la réputation gagnée au débarquement même) et navigation jour après jour. À réinstaller après chaque rechargement.
// Ordre du jeu : daily() passe par trDaily (bloc 087) avant comDaily (bloc 131) ; un traité qui s'achève le jour de l'arrivée est donc déjà clos au débarquement.
const OUTILS = `(()=>{
  S.paused=true;window.__livr=[];
  if(!window.__atlL){window.__atlL=atlLivrer;atlLivrer=function(c){const avant=S.com.cv.includes(c),rep=indRep(c.side),perdus=S.com.lost[c.side]||0;const r=window.__atlL.apply(this,arguments);
    if(avant&&!S.com.cv.includes(c))window.__livr.push({id:c.id,j:Math.floor(S.day),rep:indRep(c.side)-rep,attente:c.attente??null,perdu:(S.com.lost[c.side]||0)-perdus});return r}}
  window.__nav=(id,jours,stop)=>{const R=Math.random;Math.random=()=>.9999;
    try{for(let j=0;j<jours;j++){const c=S.com.cv.find(c=>c.id===id);if(!c||stop&&stop(c))break;S.day+=1;comTick(1);trDaily(Math.floor(S.day));comDaily(Math.floor(S.day))}}
    finally{Math.random=R}};
  return true})()`;
// État comparé entre la suite continue et la suite reprise.
const ETAT = `JSON.stringify({jour:Math.floor(S.day),or:S.gold.fra,europe:S.com.eu.fra?.manuf??null,magasin:comSt('portroyal'),
  convois:S.com.cv.filter(c=>c.charte).map(c=>({id:c.id,t:Math.round(c.t),km:c.km,cargo:c.cargo,esc:c.esc,charte:c.charte,attente:c.attente??null})),
  chartes:S.com.chartes,uid:S.com.uid,perdus:S.com.lost.fra||0,rep:indRep('fra'),livraisons:window.__livr||[],
  traites:S.tr.filter(t=>t.f==='mik').map(t=>({until:t.until,cl:Object.keys(t.cl)}))})`;

async function main() {
  fs.mkdirSync(RAPPORT, { recursive: true });
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  const p = await ctx.newPage(); p.errs = [];
  p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
  p.ev = c => p.evaluate(c => window.__ev(c), c);
  const etat = async () => JSON.parse(await p.ev(ETAT));
  const outils = () => p.ev(OUTILS);
  const nav = (id, jours, stop = '') => p.ev(`window.__nav(${id},${jours}${stop ? ',' + stop : ''});true`);
  const envoyer = (k, f = null) => p.ev(`(()=>{const a=comNode('brest'),b=comNode('portroyal'),d=atlDevis(a,b,'${k}',true,${JSON.stringify(f)});
    const c=atlEnvoyer(a,b,'${k}',true,${JSON.stringify(f)},d.or);return c?c.id:d.erreur})()`);
  // vraie reprise : la page est rechargée, la sauvegarde relue par « Continuer la campagne »
  // (sauver=false : reprendre la dernière sauvegarde, sans enregistrer la suite déjà jouée)
  const reprendre = async (sauver = true) => {
    if (sauver) await p.ev('save();true');
    await p.reload();
    await p.waitForSelector('#chgCont', { state: 'visible', timeout: 120000 });
    await p.click('#chgCont');
    await p.waitForFunction(() => !document.getElementById('chg') && window.__ev, null, { timeout: 60000 });
    await outils();
  };
  const signer = (dur = 360) => p.ev(`(()=>{trApply('mik',{cl:{commerce:1},dur:${dur}});try{closeModal()}catch(e){}return trHas('mik','commerce')&&atlAccord('mik')})()`);
  // un affrètement par destination tous les 90 jours : on avance le calendrier sans jouer
  const delai = () => p.ev(`S.day=Math.max(S.day,S.com.chartes.fra.portroyal);true`);
  const resultats = {};

  await p.goto(base + 'index.html');
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 });
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=fra]');
  await p.click('#stGo');
  await p.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo');
  await outils();

  // ---------- 1. sauvegarde en mer, suite continue contre suite reprise
  const depart = await etat();
  const id = await envoyer('secours');
  assert.equal(typeof id, 'number', 'affrètement Brest → Port-Royal : ' + id);
  await nav(id, 400, 'c=>c.t>=c.km/2');
  const enMer = await etat();
  const c0 = enMer.convois[0];
  assert.ok(c0 && c0.t > 0 && c0.t < c0.km, 'convoi en mer au moment de la sauvegarde');
  assert.ok(enMer.or < depart.or, 'affrètement payé');
  await p.ev('save();true');
  await nav(id, 400);
  const continu = await etat();
  await reprendre(false);
  const relu = await etat();
  assert.deepEqual({ ...relu, livraisons: [] }, { ...enMer, livraisons: [] }, 'la reprise redonne l\'état sauvegardé en mer');
  await nav(id, 400);
  const repris = await etat();
  assert.equal(continu.livraisons.length, 1, 'une livraison sans reprise');
  assert.equal(repris.livraisons.length, 1, 'une livraison après reprise');
  assert.equal(repris.livraisons[0].perdu, 0, 'cargaison débarquée, pas perdue');
  assert.deepEqual(repris, continu, 'mêmes arrivée, stocks, trésor et journal des convois');
  assert.equal(repris.convois.length, 0);
  assert.equal(repris.or, enMer.or, 'le trésor n\'est ni débité deux fois ni remboursé');
  // valeur attendue et non seulement égalité des deux suites : 12 balles de plus au magasin de Port-Royal
  assert.equal((repris.magasin.manuf || 0) - (depart.magasin.manuf || 0), 12, 'secours : 12 balles de plus au magasin');
  assert.equal((continu.magasin.manuf || 0) - (depart.magasin.manuf || 0), 12, 'secours sans reprise : 12 balles de plus au magasin');
  resultats.reprise = { km: c0.km, sauvegarde: `jour ${enMer.jour}, ${c0.t} km`, arrivee: repris.livraisons[0].j,
    magasin: repris.magasin.manuf, or: [depart.or, enMer.or, repris.or] };

  // ---------- 2. reprise d'une sauvegarde faite après l'arrivée
  await reprendre();
  await p.ev('(()=>{const R=Math.random;Math.random=()=>.9999;try{for(let j=0;j<20;j++){S.day+=1;comDaily(Math.floor(S.day))}}finally{Math.random=R}return true})()');
  const apres = await etat();
  assert.deepEqual(apres.livraisons, [], 'aucune seconde livraison');
  assert.deepEqual(apres.magasin, repris.magasin);
  assert.equal(apres.or, repris.or);
  const refus = await envoyer('secours');
  assert.equal(typeof refus, 'string', 'le délai de 90 jours survit à la reprise');
  assert.match(refus, /Nouvel affrètement possible/);
  await delai();
  const id2 = await envoyer('secours');
  assert.ok(id2 > id, 'le compteur des convois reprend après le dernier numéro');
  await p.ev(`comDrop(S.com.cv.find(c=>c.id===${id2}));true`);
  resultats.apresArrivee = { refus, nouveau: id2 };

  // ---------- 3. foire et traité de commerce modifié en route
  // cas : action en route (avant ou après la reprise), puis bilan à l'arrivée
  // terme : le traité s'achève « terme » jours après le jour d'arrivée (0 = le jour même). Le jour d'arrivée est d'abord
  // relevé en jouant la fin du trajet, puis la sauvegarde en mer est reprise une seconde fois et le terme posé.
  const foire = async (nom, enRoute, apresReprise = '', terme = null) => {
    await delai();
    if (!(await p.ev(`trHas('mik','commerce')`))) assert.ok(await signer(), nom + ' : traité signé');
    const avant = await etat();
    const f = await envoyer('foire', 'mik');
    assert.equal(typeof f, 'number', nom + ' : départ ' + f);
    await nav(f, 400, 'c=>c.t>=c.km/3');
    if (enRoute) await p.ev(`(()=>{${enRoute}})();true`);
    await reprendre();
    if (apresReprise) await p.ev(`(()=>{${apresReprise}})();true`);
    let prevu = null;
    if (terme != null) {
      await nav(f, 400);
      prevu = (await etat()).livraisons[0].j;
      await reprendre(false);
      await p.ev(`S.tr.find(t=>t.f==='mik'&&t.cl.commerce!=null).until=${prevu + terme};true`);
    }
    await nav(f, 400);
    const fin = await etat();
    if (prevu != null) assert.equal(fin.livraisons[0] && fin.livraisons[0].j, prevu, nom + ' : même jour d\'arrivée après la seconde reprise');
    assert.equal(fin.livraisons.length, 1, nom + ' : une livraison');
    assert.equal(fin.livraisons[0].perdu, 0, nom + ' : cargaison débarquée, pas perdue');
    return { depart: avant.jour, attente: fin.livraisons[0].attente, rep: fin.livraisons[0].rep, repTrajet: fin.rep - avant.rep, magasin: Math.round(((fin.magasin.manuf || 0) - (avant.magasin.manuf || 0)) * 100) / 100,
      accord: await p.ev(`trHas('mik','commerce')`), jour: fin.jour, traites: fin.traites };
  };
  const rompre = `trBreak(S.tr.find(t=>t.f==='mik'&&t.cl.commerce!=null),'essai');try{closeModal()}catch(e){}`;
  resultats.tenu = await foire('traité tenu');
  assert.deepEqual([resultats.tenu.rep, resultats.tenu.magasin], [2, 0]);
  resultats.rompu = await foire('traité rompu en route', rompre);
  assert.deepEqual([resultats.rompu.rep, resultats.rompu.magasin, resultats.rompu.accord], [0, 12, false]);
  // le traité arrive à son terme (trDaily) après la reprise, pendant le trajet
  resultats.expire = await foire('traité expiré en route', '', `const T=S.tr.find(t=>t.f==='mik');T.until=Math.floor(S.day)+3`);
  assert.deepEqual([resultats.expire.rep, resultats.expire.magasin, resultats.expire.accord], [0, 12, false]);
  // le traité s'achève le jour même de l'arrivée : trDaily le clôt avant le débarquement, les balles restent en magasin
  resultats.termeJourJ = await foire('traité à terme le jour de l\'arrivée', '', '', 0);
  assert.deepEqual([resultats.termeJourJ.rep, resultats.termeJourJ.magasin, resultats.termeJourJ.accord], [0, 12, false]);
  // témoin : terme le lendemain de l'arrivée, la foire se tient
  resultats.termeLendemain = await foire('traité à terme le lendemain de l\'arrivée', '', '', 1);
  assert.deepEqual([resultats.termeLendemain.rep, resultats.termeLendemain.magasin, resultats.termeLendemain.accord], [2, 0, true]);
  // rompu en route, puis un nouveau traité avant l'arrivée : seul l'état à l'arrivée compte
  resultats.resigne = await foire('traité rompu puis signé de nouveau', rompre,
    `S.fac.mik.cd=0;trApply('mik',{cl:{commerce:1},dur:360});try{closeModal()}catch(e){}`);
  assert.equal(resultats.resigne.accord, true);
  assert.deepEqual([resultats.resigne.rep, resultats.resigne.magasin], [2, 0]);

  await p.screenshot({ path: path.join(RAPPORT, 'atlantique-reprise.jpg'), quality: 85 });
  assert.deepEqual(p.errs, [], 'aucune erreur JavaScript dans la page');
  console.log(JSON.stringify(resultats, null, 1));
  console.log('OK · reprise réelle en mer, livraison unique, délai et numéros après reprise, traité tenu, rompu, expiré en route, à terme le jour de l\'arrivée ou le lendemain, renouvelé en route');
  await br.close(); srv.close();
}
main().catch(e => { console.error('ÉCHEC', e && e.message || e); process.exit(1); });
