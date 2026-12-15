// Contrôle automatique de BRAVE NEW WORLD : à lancer avant chaque version.
//
//   node outils/controle/controle.js            (depuis la racine du dépôt)
//   node outils/controle/controle.js rapide     (sans l'année de commerce)
//
// Il sert les pages du dépôt sur un petit serveur local, ajoute en mémoire seulement un accès
// de test (window.__ev, juste avant le bloc BOUCLE), et vérifie :
//   1. que src/ et les pages concordent (outils/assembler.py --verifier) ;
//   2. qu'une bataille de campagne de 1607 (France contre Espagne) s'ouvre depuis la carte, se déploie et se joue ;
//   2 bis. qu'une bataille Pike & Shot (Espagne contre France, les treize types de régiment) s'ouvre directement
//      dans bataille.html (#c=… comme outils/banc), se déploie et se joue 3 minutes avec des pertes des deux côtés ;
//   (les scénarios de la Méditerranée antique sont retirés du jeu : leurs étapes peuples, an, guide, puissances, joueur, deux
//    et trois aussi. La partie à deux se contrôle par deux-monde.js, la reprise d'une sauvegarde par l'étape colonie,
//    lieux-reprise.js et atlantique-reprise.js, les puissances à l'IA par l'étape 1607 et diplomatie1607.js.)
//  10. qu'une bataille navale à bordées (naval.html, les deux camps à l'IA) se livre jusqu'au bout,
//      qu'une configuration venue de la campagne (anciens types quin/tri/trans, puis nouveaux types galion/fregate/flute/sloop/vaisseau)
//      rend ses pertes sous les mêmes clés, et qu'une configuration avec de vraies côtes (land) se livre sans erreur ni navire à terre ;
//  11. que la carte du monde (?carte=monde, si carte/monde/ est là) se charge et qu'une armée y marche ;
//  11 bis. que le scénario 1607 (carte du monde, carte par défaut) démarre pour chaque puissance jouable et tienne 60 jours ;
//  11 ter. que les lieux de 1607 et les nations amérindiennes (?carte=monde&lieux=1607) soient cohérents et jouables 30 jours ;
//  12. qu'un an de commerce sur la carte du monde passe sans erreur (comptoir, navires vendus en Europe, flotte de l'argent,
//      recettes par marchandise égales à l'or encaissé, prix qui baisse quand on inonde le marché) ;
//  13. qu'en un an du scénario 1607 une nation amérindienne signe un traité et une autre entre en guerre, que les clauses
//      propres aux nations s'appliquent et que rompre un traité avec l'une fâche toutes les autres ;
//  14. qu'une colonie y fonde 2 villages et 1 fort en un an, qu'un bourg de 2 000 habitants y devienne ville, et que la reprise
//      d'une sauvegarde redonne les mêmes villages, villes et zones explorées (étape « colonie »).
//
//  Parties témoins, à la demande : seul=milan (Italie du Nord, milan.js) et seul=quebec (Québec 1608, quebec.js), chacune avec
//      sa sauvegarde figée dans outils/controle/fixtures/.
//
//   node outils/controle/controle.js seul=puissances   (ne lance qu'une étape : bataille, naval, monde, 1607, lieux, commerce, nations, colonie)
// Toute erreur JavaScript de la page fait échouer le contrôle. Le rapport et les captures
// vont dans outils/controle/rapport/.
//
// Hors ligne (ex. conteneur sans CDN) : CONTROLE_LIB=<dossier> où l'on a décompressé
// `npm pack three@0.128.0 d3-delaunay@6.0.4 peerjs@1.5.4` (un sous-dossier par paquet).

const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');

const DEPOT = path.resolve(__dirname, '..', '..');
const RAPPORT = path.join(__dirname, 'rapport');
const RAPIDE = process.argv.includes('rapide');
const SEUL = (process.argv.find(a => a.startsWith('seul=')) || '').slice(5), veut = k => !SEUL || SEUL === k;
const BOUCLE = '/* ================= BOUCLE';
const sideName0 = k => ({ fra: 'France', ang: 'Angleterre', esp: 'Espagne', hol: 'Provinces-Unies', por: 'Portugal' })[k] || k;

fs.mkdirSync(RAPPORT, { recursive: true });
const resultats = [];
const note = (nom, ok, detail) => { resultats.push({ nom, ok, detail }); console.log(`${ok ? 'OK   ' : 'ÉCHEC'} ${nom}${detail ? ' · ' + detail : ''}`); };

// ---------- bibliothèques hors ligne (facultatif)
const LIB = process.env.CONTROLE_LIB;
function libFile(re) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')],
    [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')], [/FBXLoader/, find('three', 'examples/js/loaders/FBXLoader.js')],
    [/NURBSCurve/, find('three', 'examples/js/curves/NURBSCurve.js')], [/NURBSUtils/, find('three', 'examples/js/curves/NURBSUtils.js')],
    [/fflate/, find('three', 'examples/js/libs/fflate.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(re) && f && fs.existsSync(f)) return f;
  return null;
}

// ---------- serveur local : pages du dépôt + accès de test injecté en mémoire
// Lors d'un recadrage le navigateur compose les toiles visibles.
// Reproduire leur matrice et leur opacité pour les sondes instantanées.
function capturerCarte(echantillon=false){
  const im=document.createElement('canvas');
  im.width=echantillon?240:cv.width;im.height=echantillon?135:cv.height;
  const g=im.getContext('2d',{willReadFrequently:echantillon});
  g.drawImage(cv,0,0,im.width,im.height);
  for(const c of [cameraCarte.visible,cameraCarte.precedente,cameraCarte.voileFin?.im])if(c?.isConnected){
    const t=new DOMMatrix(c.style.transform);
    g.setTransform(dpr*im.width/cv.width,0,0,dpr*im.height/cv.height,0,0);g.transform(t.a,t.b,t.c,t.d,t.e,t.f);
    g.globalAlpha=Number(c.style.opacity);g.drawImage(c,0,0)
  }
  if(echantillon)return g.getImageData(0,0,im.width,im.height).data;
  return im.toDataURL('image/jpeg',.92)
}
function avecAcces(texte) { const i = texte.lastIndexOf(BOUCLE); return i < 0 ? texte : texte.slice(0, i) + capturerCarte.toString() + '\nwindow.__ev=c=>eval(c);\n' + texte.slice(i); }
function serveur() {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (/^\/(index|bataille)\.html$/.test(p)) corps = Buffer.from(avecAcces(corps.toString('utf8')), 'utf8');
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(corps);
  });
  return new Promise(ok => srv.listen(0, () => ok(srv)));
}

async function main() {
  // 1. concordance src/ ↔ pages
  try { execFileSync('python3', [path.join(DEPOT, 'outils', 'assembler.py'), '--verifier'], { stdio: 'pipe' }); note('src/ et pages concordent', true); }
  catch (e) { note('src/ et pages concordent', false, String(e.stdout || e.message).trim().replace(/\n/g, ' ; ')); }

  const srv = await serveur(), port = srv.address().port, base = `http://localhost:${port}/`;
  const br = await chromium.launch(LIB ? {} : {});
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  const page = async (q = '') => {
    const p = await ctx.newPage(); p.errs = [];
    p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
    await p.goto(base + 'index.html' + q);
    await p.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 });
    await p.waitForTimeout(1500);
    p.ev = c => p.evaluate(c => window.__ev(c), c);
    return p;
  };
  const commencer = async (p, peuple) => {
    await p.click('#chgNew'); await p.waitForTimeout(600);
    if (peuple) await p.evaluate(n => [...document.querySelectorAll('button')].filter(b => b.offsetParent).find(b => b.innerText.trim().startsWith(n)).click(), peuple);
    await p.evaluate(() => [...document.querySelectorAll('button')].filter(b => b.offsetParent).find(b => b.innerText.trim() === 'Commencer').click());
    await p.waitForFunction(() => typeof window.__ev === 'function' && !(document.querySelector('#chgNew') || {}).offsetParent, null, { timeout: 90000 }).catch(() => {});
    await p.waitForTimeout(4000);
    await p.evaluate(() => { const b = [...document.querySelectorAll('button')].filter(b => b.offsetParent).find(b => b.innerText.trim() === 'Commencer'); if (b) b.click(); });
  };
  // fait passer n jours, ferme les fenêtres qui s'ouvrent ; renvoie les exceptions levées par tick()
  const jours = (p, n) => p.ev(`(()=>{const err=[];for(let i=0;i<${n * 4};i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
    const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
    if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}return JSON.stringify({err:[...new Set(err)].slice(0,3),day:Math.round(S.day),over:!!S.over})})()`).then(JSON.parse);

  // Essais de rendu sur demande, sans ajouter de dépendance à la CI standard.
  if (['continuite','rythme','arrivee','passages','camera','echelles','paris','fluidite','gouvernement','cours','marches','paysages','milan','quebec','projection','godot','plaine','atlantique','fin'].includes(SEUL)) {
    const p = SEUL === 'plaine' ? await ctx.newPage() : await page('?carte=monde');
    try {
      if (SEUL === 'continuite') await require('./continuite.js')(p, RAPPORT);
      else if (SEUL === 'rythme') await require('./rythme.js')(p, RAPPORT);
      else if (SEUL === 'arrivee') await require('./arrivee.js')(p, RAPPORT);
      else if (SEUL === 'passages') await require('./passages.js')(p, RAPPORT);
      else if (SEUL === 'camera') await require('./camera.js')(p, RAPPORT);
      else if (SEUL === 'echelles') await require('./echelles.js')(p, RAPPORT);
      else if (SEUL === 'paris') await require('./paris.js')(p, RAPPORT);
      else if (SEUL === 'fluidite') await require('./fluidite.js')(p, RAPPORT);
      else if (SEUL === 'paysages') await require('./paysages.js')(p, RAPPORT);
      else if (SEUL === 'gouvernement') await require('./gouvernement30.js')(p, RAPPORT);
      else if (SEUL === 'cours') await require('./cours23.js')(p, RAPPORT);
      else if (SEUL === 'marches') await require('./marches1607.js')(p, RAPPORT);
      else if (SEUL === 'milan') await require('./milan.js')(p, RAPPORT);
      else if (SEUL === 'quebec') await require('./quebec.js')(p, RAPPORT);
      else if (SEUL === 'projection') await require('./projection.js')(p, RAPPORT);
      else if (SEUL === 'atlantique') await require('./atlantique-jeu.js')(p, RAPPORT);
      else if (SEUL === 'fin') await require('./fin1713.js')(p, RAPPORT);
      else if (SEUL === 'plaine') await require('./plaine.js')(p, base, DEPOT, RAPPORT);
      else await require('./passerelle-godot.js')(p, DEPOT);
      note(SEUL, true);
    } catch (e) { note(SEUL, false, e.stack); }
    finally { await p.close(); }
    await br.close(); srv.close();
    process.exit(resultats.some(r => !r.ok) ? 1 : 0);
  }

  // 4. bataille de campagne de 1607 : une armée de France contre une armée d'Espagne, en plaine, de la carte jusqu'à bataille.html
  if (veut('bataille')) {
    let p;
    try {
      p = await page(); await p.click('#chgNew'); await p.waitForTimeout(600);
      await p.evaluate(() => document.querySelector('#stPeo [data-peo="fra"]').click()); await p.waitForTimeout(200);
      await p.evaluate(() => document.getElementById('stGo').click());
      await p.waitForFunction(() => typeof window.__ev === 'function' && !(document.querySelector('#chgNew') || {}).offsetParent, null, { timeout: 90000 });
      await p.waitForTimeout(4000); await p.evaluate(() => { const b = document.getElementById('mGo'); if (b) b.click(); }); await p.waitForTimeout(800);
      await p.ev(`(()=>{const gros=s=>S.armies.filter(a=>a.side===s&&!a.g&&!a.dead&&!a.ship).sort((a,b)=>b.units.length-a.units.length)[0];const r=gros('esp'),H=gros(ME());try{setRel(ME(),'esp','war')}catch(e){}
        let best=null;for(let dx=-200;dx<=200;dx+=10)for(let dy=-200;dy<=200;dy+=10){const x=r.x+dx,y=r.y+dy;if(terrainAt(x,y)==='plaine'&&terrainAt(x+3,y+3)==='plaine'&&isLand(x,y)){const nn=nearestNode(x,y,n=>true);if(Math.hypot(nn.x-x,nn.y-y)>15){const d=Math.hypot(dx,dy);if(!best||d<best.d)best={x,y,d}}}}
        r.x=best.x;r.y=best.y;r.at=null;H.inG=false;H.at=null;H.x=r.x+3;H.y=r.y+3;S.cur={att:[H.id],def:[r.id],x:r.x+1.5,y:r.y+1.5,node:nearestNode(r.x,r.y,n=>true).i};S.paused=true;openBattle()})()`);
      await p.waitForTimeout(800); await p.click('#b3d');
      await p.waitForFunction(() => { const R = document.getElementById('chgB'); return R && R.classList.contains('pret'); }, null, { timeout: 60000 });
      await p.click('#chgBGo'); await p.waitForTimeout(2500);
      const f = p.frames().find(f => /bataille\.html/.test(f.url()));
      if (!f) throw new Error('la page de bataille ne s\'est pas ouverte');
      await f.waitForFunction(() => { const b = document.getElementById('bDepGo'); return b && b.offsetParent; }, null, { timeout: 30000 }); // on arrive directement au déploiement
      await f.evaluate(() => { const b = document.getElementById('bDepGo'); if (b) b.click(); }); await p.waitForTimeout(2000);
      const r = await f.evaluate(() => window.__ev(`(()=>{const B=window.__bellum;const tot=()=>{const s=[0,0];for(const u of B.units)s[u.side]+=u.men||0;return s.map(Math.round)};const a=tot();let err=null;
        try{const pas=dt=>(window.__pilote?window.__pilote.step:B.step)(dt); /* le pas complet (sortie des camps, déroute générale), pas celui figé dans __bellum */
          for(let i=0;i<7200;i++){pas(1/15);if(i%150===0){/* le joueur « joue simplement » : ses carrés libres marchent sur l'ennemi le plus proche (l'ennemi en défense, moins nombreux, ne vient pas de lui-même) */
          const E=B.units.filter(u=>u.side===1&&!u.dead&&!u.fled&&!u.routing&&!u.pend);for(const u of B.units){if(u.side!==0||u.dead||u.fled||u.routing||u.pend||u.order||u._wait||u._ex||!E.length)continue;let t=null,d=1e9;for(const e of E){const q=Math.hypot(e.x-u.x,e.y-u.y);if(q<d){d=q;t=e}}u.order={type:'attack',target:t}}}}}catch(e){err=String(e&&e.message||e).slice(0,200)}return JSON.stringify({a,b:tot(),n:B.units.length,err})})()`)).then(JSON.parse);
      await p.screenshot({ path: path.join(RAPPORT, 'bataille.png') });
      const ok = !r.err && !p.errs.length && r.n > 0 && r.b[0] < r.a[0] && r.b[1] < r.a[1];
      note('Bataille : ouverture, déploiement direct, 8 minutes de combat', ok, `France ${r.a[0]} → ${r.b[0]}, Espagne ${r.a[1]} → ${r.b[1]}` + (r.err ? ' · ' + r.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
    } catch (e) { note('Bataille : ouverture, déploiement direct, 8 minutes de combat', false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-bataille.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  }

  // 4 bis. bataille Pike & Shot ouverte directement (sans la campagne), comme le banc d'essai : tous les types Pike & Shot
  {
    let p;
    const nom = 'Bataille Pike & Shot : ouverture directe, déploiement, 3 minutes de combat';
    try {
      const TER = JSON.parse(fs.readFileSync(path.join(DEPOT, 'outils', 'banc', 'terrains.json'), 'utf8'))['Pô'];
      // hommes de T (src/bataille/002) ×4, comme les effectifs réels de la campagne
      const H = { tercio: 750, mousquet: 600, arquebuse: 600, piquiers: 600, enfants: 300, cuirass: 250, reitres: 250, chevleg: 300, dragons: 300, canleg: 12, canlourd: 16, guerriers: 300, tireurs: 300 };
      const L = l => { const c = {}; return l.flatMap(([t, n]) => Array.from({ length: n }, () => { c[t] = (c[t] || 0) + 1; return { t, men: H[t] * 4, label: t + ' ' + c[t] }; })); };
      const charge = { v: 1, st: { day: 1 }, t: TER.t, b: { title: 'Contrôle Pike & Shot', desc: 'Contrôle automatique.', enemy: 'fra', terrain: TER.t.ter, pk: ['esp', 'fra'],
        p: L([['tercio', 2], ['mousquet', 1], ['arquebuse', 1], ['enfants', 1], ['cuirass', 1], ['reitres', 1], ['dragons', 1], ['canleg', 1], ['canlourd', 1]]),
        e: L([['mousquet', 2], ['piquiers', 2], ['chevleg', 1], ['cuirass', 1], ['dragons', 1], ['canleg', 1], ['guerriers', 1], ['tireurs', 1]]) } };
      p = await ctx.newPage(); p.errs = []; p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
      await p.goto(base + 'bataille.html?banc=1#c=' + encodeURIComponent(JSON.stringify(charge)));
      await p.waitForFunction(() => window.__bellum && window.__bellum.units && window.__bellum.units.length > 0 && typeof window.__ev === 'function', null, { timeout: 120000 });
      await p.waitForTimeout(1500);
      await p.evaluate(() => { const b = document.getElementById('bDepGo'); if (b && b.offsetParent) b.click(); else window.__ev('begin()'); window.__ev('paused=false'); });
      await p.waitForTimeout(1000);
      const r = await p.evaluate(() => window.__ev(`(()=>{const B=window.__bellum;const tot=()=>{const s=[0,0];for(const u of B.units)s[u.side]+=u.men||0;return s.map(Math.round)};const a=tot();let err=null;
        const types=[...new Set(B.units.map(u=>u.type))].length;
        try{const pas=dt=>(window.__pilote?window.__pilote.step:B.step)(dt);
          for(let i=0;i<2700;i++){pas(1/15);if(i%150===0){/* comme l'étape 4 : les carrés libres du joueur marchent sur l'ennemi le plus proche */
          const E=B.units.filter(u=>u.side===1&&!u.dead&&!u.fled&&!u.routing&&!u.pend);for(const u of B.units){if(u.side!==0||u.dead||u.fled||u.routing||u.pend||u.order||u._wait||u._ex||!E.length)continue;let t=null,d=1e9;for(const e of E){const q=Math.hypot(e.x-u.x,e.y-u.y);if(q<d){d=q;t=e}}u.order={type:'attack',target:t}}}}}catch(e){err=String(e&&e.message||e).slice(0,200)}return JSON.stringify({a,b:tot(),n:B.units.length,types,err})})()`)).then(JSON.parse);
      await p.screenshot({ path: path.join(RAPPORT, 'bataille-pike-shot.png') });
      const ok = !r.err && !p.errs.length && r.n > 0 && r.types >= 13 && r.b[0] < r.a[0] && r.b[1] < r.a[1];
      note(nom, ok, `Espagne ${r.a[0]} → ${r.b[0]}, France ${r.a[1]} → ${r.b[1]}, ${r.types} types` + (r.err ? ' · ' + r.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
    } catch (e) { note(nom, false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-bataille-pike-shot.png') }).catch(() => {}); }
    if (p) await p.close();
  }

  // 8. carte du monde (?carte=monde) : chargement, projection, saisons du sud, puis une armée marche au Nord-Est américain et une en Europe de l'Ouest
  if (veut('monde') && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    let p;
    try {
      p = await page('?carte=monde'); await commencer(p);
      const r = await p.evaluate(() => window.__ev(`(async()=>{const C=S.armies.find(a=>a.name==='Juan de Mendoza'),K=S.armies.find(a=>a.name==='Sully'),tr=N[NI.puebla],ro=N[NI.rouen];
        for(const [a,n] of [[C,tr],[K,ro]])await mdEnsure(Math.min(a.x,n.x)-200,Math.min(a.y,n.y)-200,Math.max(a.x,n.x)+200,Math.max(a.y,n.y)+200);
        const q=prj(-71.2,46.8),ll=unprj(q[0],q[1]),ba=prj(-58.4,-34.6);
        const geo={rt:Math.abs(ll[0]+71.2)+Math.abs(ll[1]-46.8)<1e-6,sud:seasonAt(ba[0],ba[1],'Hiver')==='Été',terre:[isLand(tr.x,tr.y),isLand(ro.x,ro.y)],mer:!isLand(...prj(-40,40))};
        const ok=[order(C,tr.x,tr.y,tr.i),order(K,ro.x,ro.y,ro.i)],d0=[Math.hypot(C.x-tr.x,C.y-tr.y),Math.hypot(K.x-ro.x,K.y-ro.y)],err=[];
        for(let i=0;i<30*4;i++){try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
          const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
          if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}
        const d1=[Math.hypot(C.x-tr.x,C.y-tr.y),Math.hypot(K.x-ro.x,K.y-ro.y)];
        return JSON.stringify({geo,ok,d0:d0.map(Math.round),d1:d1.map(Math.round),err:[...new Set(err)].slice(0,3)})})()`)).then(JSON.parse);
      const bon = r.geo.rt && r.geo.sud && r.geo.terre.every(Boolean) && r.geo.mer && r.ok.every(Boolean) && !r.err.length && !p.errs.length && r.d1.every((d, k) => d < Math.max(5, r.d0[k] * .3));
      note('Carte du monde : chargement, Mexico → Puebla et Paris → Rouen en 30 jours', bon, JSON.stringify({ ...r, page: p.errs.slice(0, 3) }));
      await p.screenshot({ path: path.join(RAPPORT, 'carte-monde.png') });
    } catch (e) { note('Carte du monde', false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-carte-monde.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  } else if (veut('monde')) note('Carte du monde : données absentes (carte/monde/), contrôle sauté', true);

  // 8 bis. colonisation (carte du monde) : une colonie de la puissance du joueur fonde 2 villages et 1 fort en un an ;
  //   un bourg de 2 000 habitants devient une ville du réseau ; tout revient pareil après une sauvegarde ; l'IA colonise aussi.
  if (veut('colonie') && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    let p;
    try {
      p = await page('?carte=monde'); await commencer(p);
      const r = await p.evaluate(() => window.__ev(`(async()=>{const me=ME(),err=[],Q=N.filter(n=>!n.col&&n.port&&ownerN(n.i)===me&&n.lon<-25).sort((a,b)=>b.size-a.size)[0];
        await mdEnsure(Q.x-400,Q.y-400,Q.x+400,Q.y+400);
        const jours=n=>{for(let i=0;i<n*4;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
          const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
          if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}};
        const out={port:Q.n,pool:recPool(me,Q).includes('colons'),fond:[],fort:null};S.gold[me]=(S.gold[me]||0)+1500;
        // deux groupes de colons levés au port (comme le bouton de recrutement), puis chacun marche vers un site et fonde
        S.q[Q.id]={t:'colons',d:TRAIN[UT.colons.k],side:me};jours(TRAIN[UT.colons.k]+1);
        S.q[Q.id]={t:'colons',d:TRAIN[UT.colons.k],side:me};jours(TRAIN[UT.colons.k]+1);
        const d0=Math.floor(S.day);
        for(let k=0;k<2;k++){const A=S.armies.find(a=>a.side===me&&!a.dead&&coColons(a).length);if(!A){out.fond.push('pas de colons');continue}
          const s=coAiSites(me,A.x,A.y,300,40).find(s=>coOrder(A,s.x,s.y));if(!s){out.fond.push('pas de site');continue}const go=true;A.coT=[s.x,s.y];
          for(let d=0;d<90&&A.legs.length&&!A.dead;d++)jours(1);const v=coFound(A);out.fond.push(v?v.n+' ('+v.k+', '+Math.round(Math.hypot(v.x-Q.x,v.y-Q.y))+' km)':'échec '+JSON.stringify({go,legs:A.legs.length,ck:coCheck(A.x,A.y,me).why}))}
        // un fort : une armée de campagne de la colonie bâtit un blockhaus près du port
        const C=S.armies.find(a=>a.side===me&&!a.dead&&!ncArmy(a)&&!a.g&&!a.ship&&Math.hypot(a.x-Q.x,a.y-Q.y)<60);
        if(C){C.inG=false;out.fort=ftStart(C,'blockhaus');for(let d=0;d<40&&C.fch;d++)jours(1)}
        const forts=coForts().filter(f=>f.side===me),vil=coState().v.filter(v=>v.side===me);
        // croissance puis promotion : un village porté à 2 100 habitants devient bourg puis ville
        const pr=vil[0];let ville=null;if(pr){pr.pop=2100;coGrowK(coVilOf(pr));ville=NI['co_'+pr.id]!=null?N[NI['co_'+pr.id]]:null}
        const vt=ville&&{n:ville.n,routes:ADJ[ville.i].length,terr:townAt(ville.x,ville.y)===ville,own:ownerN(ville.i)===me,cell:!!CELL[ville.i]};
        if(ville){const a=S.armies.filter(a=>a.side===me&&!a.dead&&!ncArmy(a)&&!a.ship).sort((p,q)=>Math.hypot(p.x-ville.x,p.y-ville.y)-Math.hypot(q.x-ville.x,q.y-ville.y))[0];vt.chemin=!!(a&&plan(a,0,0,ville.i));vt.depuis=a&&a.name}
        // le reste de l'année
        jours(Math.max(0,d0+360-Math.floor(S.day)));
        // sauvegarde et reprise : mêmes villages, mêmes villes, même grille explorée
        const nV=VIL.length,nN=N.length,ex0=exPack(exGet(me));save();S=load();fixOldSave();afterLoad();
        const rep={vil:VIL.length===nV,n:N.length===nN,ex:exPack(exGet(me))===ex0,ville:ville?NI[ville.id]===ville.i&&townAt(ville.x,ville.y).id===ville.id:true};
        jours(5);
        const ia={};for(const s of sidesList())if(s!==me)ia[s]={v:coState().v.filter(v=>v.side===s).length,f:coForts().filter(f=>f.side===s).length};
        const g=exGet(me);let vus=0;for(const b of g)vus+=b;
        return JSON.stringify({...out,jours:Math.floor(S.day)-d0,villages:vil.length,forts:forts.map(f=>f.n+' ('+f.k+')'),ville:vt,reprise:rep,ia,vus,decouvertes:Object.keys(coState().dc).length,err:[...new Set(err)].slice(0,3)})})()`)).then(JSON.parse);
      const ok = r.pool && r.villages >= 2 && r.forts.length >= 1 && r.jours >= 360 && r.ville && r.ville.routes > 0 && r.ville.terr && r.ville.own && r.ville.chemin
        && Object.values(r.reprise).every(Boolean) && !r.err.length && !p.errs.length;
      note('Colonisation : 2 villages et 1 fort en un an, une ville promue, reprise de la sauvegarde', ok, JSON.stringify({ ...r, page: p.errs.slice(0, 3) }));
      await p.screenshot({ path: path.join(RAPPORT, 'colonie.png') });
    } catch (e) { note('Colonisation', false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-colonie.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  } else if (veut('colonie')) note('Colonisation : données de la carte du monde absentes, contrôle sauté', true);


  // 8 bis. nations amérindiennes (carte du monde) : en un an, une nation signe un traité et une autre entre en guerre ;
  //        les clauses propres aux nations s'appliquent, et rompre un traité avec l'une fâche toutes les autres
  if (veut('nations') && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    let p;
    const nom = 'Nations amérindiennes : un traité signé et une nation qui entre en guerre en un an, clauses et réputation commune';
    try {
      p = await page('?carte=monde');
      await p.click('#chgNew'); await p.waitForTimeout(600);
      if (await p.evaluate(() => !!document.querySelector('#stPeo [data-peo="fra"]'))) {
        await p.evaluate(() => document.querySelector('#stPeo [data-peo="fra"]').click()); await p.waitForTimeout(200);
        await p.evaluate(() => document.getElementById('stGo').click());
        await p.waitForFunction(() => typeof window.__ev === 'function' && !(document.querySelector('#chgNew') || {}).offsetParent, null, { timeout: 90000 }).catch(() => {});
        await p.waitForTimeout(2500); await p.evaluate(() => { const b = document.getElementById('mGo'); if (b) b.click(); }); await p.waitForTimeout(1000);
      } else await commencer(p);
      // hasard reproductible pour cette étape : le même tirage à chaque contrôle
      await p.ev(`(()=>{let a=1607;Math.random=()=>{a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return ((t^t>>>14)>>>0)/4294967296};return 1})()`);
      const r = await jours(p, 360);
      const v = await p.ev(`(()=>{const L=indList(),jr=S.ind.jr,tr=jr.filter(e=>e.k==='traite'),gu=jr.filter(e=>e.k==='guerre'&&e.d>0);
        const f=L.find(g=>contact(ME(),g)&&!(S.fac[g].st||'').startsWith('guerre_')&&!(S.fac[g].st||'').startsWith('allie_')&&!trOf(g).length&&!S.ind.mis[g])||L.find(g=>S.fac[g].st==='neutre');
        S.fac[f][ME()]=40;trApply(f,{tr:1,dur:720,cl:{cadeaux:30,frontiere:1,mission:1}});const T=S.tr.find(t=>t.f===f&&t.cl.cadeaux!=null&&t.cl.frontiere!=null);
        const mis=!!(S.ind.mis[f]&&S.ind.mis[f].p===ME()),autres=L.filter(g=>g!==f),av=autres.map(g=>S.fac[g][ME()]),rep0=indRep(ME());
        if(T)trBreak(T,'essai');const ap=autres.map(g=>S.fac[g][ME()]);
        let html='';try{openDip(f);html=(document.getElementById('modal')||{}).innerHTML||''}catch(e){html='ERR '+e.message}
        return JSON.stringify({n:L.length,traites:tr.length,guerres:gu.length,ex:[...tr.slice(0,2),...gu.slice(0,2)].map(e=>e.t),f,signe:!!T,mis,
          tous:autres.length>0&&autres.every((g,k)=>ap[k]<av[k]),rep:[Math.round(rep0),Math.round(indRep(ME()))],fiche:html.includes('Nation amérindienne'),
          pop:L.map(g=>g+':'+S.ind.pop[g]).join(' '),chron:jr.length})})()`).then(JSON.parse);
      await p.waitForTimeout(500); await p.screenshot({ path: path.join(RAPPORT, 'nations.png') });
      const ok = !r.err.length && !p.errs.length && r.day >= 360 && v.n >= 4 && v.traites >= 1 && v.guerres >= 1 && v.signe && v.mis && v.tous && v.rep[1] < v.rep[0] && v.fiche;
      note(nom, ok, JSON.stringify({ jour: r.day, tick: r.err, page: p.errs.slice(0, 3), ...v }));
    } catch (e) { note(nom, false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-nations.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  } else if (veut('nations')) note('Nations amérindiennes : données de la carte absentes (carte/monde/), contrôle sauté', true);
  // 8 bis. scénario 1607 : chaque puissance jouable choisie à l'écran de départ, démarrage (titre, date, bandeau, puissances du registre,
  //        armées et flottes) puis 60 jours sans erreur ni défaite
  if (veut('1607') && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    for (const pk of ['fra', 'ang', 'esp', 'hol', 'por']) {
      let p;
      try {
        p = await page('?carte=monde');
        const titre = await p.evaluate(() => (document.querySelector('#chg h1') || {}).textContent + ' · ' + document.title);
        await p.click('#chgNew'); await p.waitForTimeout(600);
        await p.evaluate(k => document.querySelector(`#stPeo [data-peo="${k}"]`).click(), pk); await p.waitForTimeout(200);
        await p.evaluate(() => document.getElementById('stGo').click());
        await p.waitForFunction(() => typeof window.__ev === 'function' && !(document.querySelector('#chgNew') || {}).offsetParent && document.getElementById('mGo'), null, { timeout: 90000 }).catch(() => {});
        await p.waitForTimeout(2500);
        await p.evaluate(() => { const b = document.getElementById('mGo'); if (b) b.click(); });
        await p.waitForTimeout(1000);
        const d = await p.ev(`(()=>{renderAll();const vis=((document.getElementById('top')||{}).innerText||'')+' '+((document.getElementById('side')||{}).innerText||'');
          return JSON.stringify({me:ME(),bnw:S.bnw,sides:sidesList(),date:document.getElementById('date').textContent,fac:(document.querySelector('.ui-fac b')||{}).textContent,
          armees:S.armies.filter(a=>a.side===ME()&&!a.g).length,flottes:S.fleets.filter(f=>f.side===ME()).map(f=>Object.keys(f.ships).filter(k=>f.ships[k]).join('+')),
          antique:(vis.match(/Carthage|Sénat|av\. J\.-C\.|Hannibal|Rome\b/g)||[])})})()`).then(JSON.parse);
        const j = await jours(p, 60);
        const an = await p.ev(`cal(S.day).year`);
        const ok = /Brave New World/.test(titre) && d.me === pk && d.bnw === 1607 && d.sides.length === 7 && !d.sides.includes('car') && !d.sides.includes('rom') &&
          /1607/.test(d.date) && !/J\.-C/.test(d.date) && d.fac === sideName0(pk) && d.armees >= 2 && d.flottes.length >= 1 && !d.flottes.join().match(/quin|tri|trans/) &&
          !d.antique.length && !j.err.length && !p.errs.length && j.day >= 60 && !j.over && an === 1607;
        note(`1607 · ${sideName0(pk)} : départ et 60 jours`, ok, ok ? `${d.armees} armées, flottes ${d.flottes.join(' / ')}` : JSON.stringify({ titre, ...d, an, tick: j, page: p.errs.slice(0, 3) }));
      } catch (e) { note(`1607 · ${sideName0(pk)} : départ et 60 jours`, false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, `echec-1607-${pk}.png`) }).catch(() => {}); }
      if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
    }
  }

  // 8b. lieux de 1607 et nations amérindiennes (?carte=monde&lieux=1607) : données cohérentes, tous les lieux placés, 30 jours sans erreur
  if (veut('lieux') && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    let p;
    try {
      p = await page('?carte=monde&lieux=1607'); await commencer(p);
      const v = await p.ev(`JSON.stringify({...verifierLieux1607(),N:N.length,PL:PL.length,mer:N.filter(n=>!isLand(n.x,n.y)).map(n=>n.id),
        nom:vName('iroq','village',7)+' / '+vName('mapu','bourg',11),en:nationsEn(-76.1,42.9),site:(sitesProches(-71.2,46.8,30)[0]||{s:[]}).s[0]})`).then(JSON.parse);
      const j = await jours(p, 30);
      const bon = !v.err.length && v.N === v.PL && v.N > 250 && v.nations >= 25 && v.sites > 40 && v.mer.length <= v.N * .1 && v.en.includes('iro') && v.site === 'quebec' && !j.err.length && !p.errs.length && j.day >= 29;
      note(`Lieux de 1607 : ${v.n} lieux, ${v.nations} nations, ${v.sites} sites, 30 jours`, bon, JSON.stringify({ ...v, err: v.err.slice(0, 5), mer: v.mer.length + " (côtes, avant les tuiles fines) : " + v.mer.slice(0, 6).join(" "), jours: j, page: p.errs.slice(0, 3) }));
      await p.screenshot({ path: path.join(RAPPORT, 'lieux-1607.png') });
    } catch (e) { note('Lieux de 1607', false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-lieux-1607.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  }

  // 8 quater. commerce et comptoirs (carte du monde) : un an de commerce, recettes par marchandise cohérentes,
  // un comptoir du joueur, des navires arrivés en Europe, la flotte de l'argent, un marché qui baisse quand on l'inonde
  if (veut('commerce') && !RAPIDE && fs.existsSync(path.join(DEPOT, 'carte', 'monde', 'monde.json'))) {
    let p;
    const nom = 'Commerce : un an de commerce et de traite sur la carte du monde';
    try {
      p = await page('?carte=monde'); await commencer(p);
      const r0 = await p.ev(`(()=>{const me=ME();if(!comFlotaSide()&&FAC.esp)addPower('esp',{});comInit();S.gold[me]=Math.max(S.gold[me]||0,600);
        const own=N.filter(n=>!n.col&&comAmer(n)&&ownerN(n.i)===me&&comNeighbours(n,me).length).sort((a,b)=>b.size-a.size);
        return JSON.stringify({me,esp:comFlotaSide(),cpt:own.length?comFound(own[0].id,me):false,col:N.filter(n=>!n.col&&comAmer(n)&&ownerN(n.i)===me).length})})()`).then(JSON.parse);
      const r = await jours(p, 365);
      const c = await p.ev(`(()=>{const me=ME(),C=S.com,Y=comYear(me),k=Object.keys(Y),sum=k.reduce((a,g)=>a+Y[g],0);
        const all=sidesList().every(s=>Object.values(comYear(s)).every(v=>isFinite(v)&&v>=0)),tot=C.tot[me]||0;
        const p0=comPrice('four');comSell(me,'four',600);const p1=comPrice('four');
        try{openTrade()}catch(e){return JSON.stringify({ui:String(e.message)})}const ui=/Recettes de/.test(document.getElementById('mcard').innerText);closeModal();
        return JSON.stringify({rev:Object.fromEntries(k.map(g=>[g,Math.round(Y[g])])),sum:Math.round(sum),tot:Math.round(tot),all,arr:C.arr[me]||0,lost:C.lost[me]||0,
          fl:C.fl.n+C.fl.lost+(C.cv.some(x=>x.k==='flota')?1:0),cpt:Object.values(C.cpt).filter(x=>x.side===me).length,prix:[+p0.toFixed(2),+p1.toFixed(2)],ui,ko:JSON.stringify(C).length})})()`).then(JSON.parse);
      const ok = !r.err.length && !p.errs.length && r.day >= 365 && r0.cpt && c.all && Math.abs(c.sum - c.tot) <= 2 && c.rev.four > 0 && c.arr >= 2
        && c.fl >= 1 && c.prix[1] < c.prix[0] * .75 && c.ui && c.ko < 300000;
      note(nom, ok, JSON.stringify({ depart: r0, jour: r.day, ...c, tick: r.err, page: p.errs.slice(0, 3) }));
      await p.screenshot({ path: path.join(RAPPORT, 'commerce.png') });
    } catch (e) { note(nom, false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-commerce.png') }).catch(() => {}); }
    if (p) { await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }); await p.close(); }
  }

  // 9. bataille navale à bordées : les deux camps à l'IA, jusqu'à la victoire (au plus 40 minutes de jeu)
  if (veut('naval')) {
    let p;
    try {
      p = await ctx.newPage(); p.errs = []; p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
      const joue = async (hash) => {
        await p.goto(base + 'naval.html?' + Date.now() + hash); // une nouvelle adresse : sinon le seul changement de # ne recharge pas la page
        await p.waitForFunction(() => window.__naval && window.__naval.S, null, { timeout: 60000 });
        return p.evaluate(() => { const N = window.__naval; N.aiBoth(true); N.begin(); let err = null;
          try { for (let i = 0; i < 48000 && !N.S.ended; i++) N.step(1); } catch (e) { err = String(e && e.message || e).slice(0, 200); }
          const c = N.S.cnt; return { t: Math.round(N.S.time), fin: N.S.ended, w: N.S.winner, bordees: c.fire, coups: c.hit, enfilades: c.rake, res: N.results(), err }; });
      };
      const r = await joue('');
      await p.evaluate(() => window.__naval.render()); await p.screenshot({ path: path.join(RAPPORT, 'naval.png') });
      const pertes = s => ['sunk', 'capt', 'fled', 'ground'].reduce((a, k) => a + Object.values(s[k]).reduce((x, y) => x + y, 0), 0);
      const ok = !r.err && !p.errs.length && r.fin && r.bordees > 20 && r.coups > 0 && pertes(r.res.sides[0]) + pertes(r.res.sides[1]) > 0;
      note('Bataille navale : bordées jusqu\'à la victoire', ok, `${r.t} s, vainqueur ${r.w}, ${r.bordees} bordées, ${r.coups} coups au but, ${r.enfilades} enfilades` + (r.err ? ' · ' + r.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
      const cfg = { place: 'Essai', year: '1650', sides: [{ nat: 'car', name: 'A', sq: [{ n: 'Q', t: 'quin', k: 5 }, { n: 'T', t: 'tri', k: 4 }, { n: 'C', t: 'trans', k: 3, troops: 100 }] },
        { nat: 'pir', name: 'Pirates', natDef: { name: 'Pirates', css: '#4a4038', light: '#e6dccb' }, sq: [{ n: 'L', t: 'tri', k: 6 }] }], land: null };
      const r2 = await joue('#n=' + Buffer.from(JSON.stringify(cfg)).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''));
      const cles = new Set(r2.res.sides.flatMap(s => ['start', 'sunk', 'capt', 'prize', 'ground'].flatMap(k => Object.keys(s[k]))));
      const ok2 = !r2.err && !p.errs.length && r2.fin && [...cles].every(k => ['quin', 'tri', 'trans'].includes(k)) && r2.res.sides[0].start.quin === 5;
      note('Bataille navale venue de la campagne : mêmes clés de navires', ok2, `${r2.t} s, clés ${[...cles].join(',')}` + (r2.err ? ' · ' + r2.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
      // carte du monde : la campagne envoie directement les types de l'époque (vaisseau, galion, fregate, flute, sloop) ; les pertes reviennent sous ces clés
      const NK = ['vaisseau', 'galion', 'fregate', 'flute', 'sloop'];
      const cfg3 = { place: 'Essai', year: 'été 1650', sides: [{ nat: 'fra', name: 'Escadre du Ponant', sq: [{ n: 'Vaisseaux de ligne', t: 'vaisseau', k: 3 }, { n: 'Galions', t: 'galion', k: 2 }, { n: 'Frégates', t: 'fregate', k: 3 }, { n: 'Flûtes', t: 'flute', k: 3, troops: 120 }] },
        { nat: 'esp', name: 'Flotte des Indes', sq: [{ n: 'Galions', t: 'galion', k: 4 }, { n: 'Frégates', t: 'fregate', k: 2 }, { n: 'Sloops', t: 'sloop', k: 3 }] }], land: null };
      const r3 = await joue('#n=' + Buffer.from(JSON.stringify(cfg3)).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''));
      const cles3 = new Set(r3.res.sides.flatMap(s => ['start', 'sunk', 'capt', 'prize', 'ground'].flatMap(k => Object.keys(s[k]))));
      const pertes3 = r3.res.sides.reduce((a, s) => a + pertes(s), 0);
      const ok3 = !r3.err && !p.errs.length && r3.fin && [...cles3].every(k => NK.includes(k)) && r3.res.sides[0].start.vaisseau === 3 && r3.res.sides[1].start.sloop === 3 && pertes3 > 0;
      note('Bataille navale venue de la carte du monde : clés vaisseau/galion/fregate/flute/sloop', ok3, `${r3.t} s, clés ${[...cles3].join(',')}, ${pertes3} navires perdus` + (r3.err ? ' · ' + r3.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
      // nouveaux types de la campagne (vague 1) : mêmes clés en retour
      const b64 = c => '#n=' + Buffer.from(JSON.stringify(c)).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
      const NOUV = ['galion', 'fregate', 'flute', 'sloop', 'vaisseau', 'brigantin'];
      const cfgT = { place: 'Essai', year: '1650', sides: [{ nat: 'ang', name: 'A', sq: [{ n: 'V', t: 'vaisseau', k: 2 }, { n: 'G', t: 'galion', k: 2 }, { n: 'F', t: 'fregate', k: 3 }, { n: 'S', t: 'sloop', k: 2 }, { n: 'Fl', t: 'flute', k: 3, troops: 60 }] },
        { nat: 'esp', name: 'B', sq: [{ n: 'G', t: 'galion', k: 4 }, { n: 'F', t: 'fregate', k: 3 }, { n: 'Br', t: 'brigantin', k: 2 }, { n: 'Fl', t: 'flute', k: 4, troops: 40 }] }], land: null };
      const rT = await joue(b64(cfgT));
      const clesT = new Set(rT.res.sides.flatMap(s => ['start', 'sunk', 'capt', 'prize', 'ground'].flatMap(k => Object.keys(s[k]))));
      const okT = !rT.err && !p.errs.length && rT.fin && [...clesT].every(k => NOUV.includes(k)) && rT.res.sides[0].start.vaisseau === 2 && rT.res.sides[0].start.flute === 3 && rT.res.sides[1].start.brigantin === 2;
      note('Bataille navale, nouveaux types (galion, fregate, flute, sloop, vaisseau) : mêmes clés', okT, `${rT.t} s, clés ${[...clesT].join(',')}` + (rT.err ? ' · ' + rT.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
      // vraies côtes (polygones en mètres, comme les envoie la campagne sur la carte du monde) : se livre, aucun navire à terre au départ
      const fCote = path.join(DEPOT, 'outils', 'naval', 'cotes', 'carthagene.json');
      const land = fs.existsSync(fCote) ? JSON.parse(fs.readFileSync(fCote, 'utf8')).land : [[[-4600, -4600], [1800, -4600], [1500, 1500], [2400, 4200], [1200, 8600], [-4600, 8600]]];
      const r4 = await joue(b64({ ...cfgT, place: 'Essai côte', land }));
      const t4 = await p.evaluate(() => { const N = window.__naval; N.setup(); return { terre: N.LAND.length, min: Math.round(Math.min(...N.ships.map(s => N.sdist(s.x, s.y)))) }; });
      // une terre en croix en plein sur la zone de déploiement : les escadres doivent être repoussées en mer
      await p.goto(base + 'naval.html?' + Date.now() + b64({ ...cfgT, place: 'Essai croix', land: [[[2700, -4600], [3300, -4600], [3300, 8600], [2700, 8600]], [[-4600, 2400], [10600, 2400], [10600, 2600], [-4600, 2600]]] }));
      await p.waitForFunction(() => window.__naval && window.__naval.S, null, { timeout: 60000 });
      const t5 = await p.evaluate(() => { const N = window.__naval; return Math.round(Math.min(...N.ships.map(s => N.sdist(s.x, s.y)))); });
      const ok4 = !r4.err && !p.errs.length && r4.fin && t4.terre > 0 && t4.min > 0 && t5 > 0;
      note('Bataille navale près d\'une vraie côte', ok4, `${r4.t} s, ${t4.terre} terre(s), navire le plus près de la côte au départ à ${t4.min} m (terre en croix sur le déploiement : ${t5} m)` + (r4.err ? ' · ' + r4.err : '') + (p.errs.length ? ' · ' + p.errs.slice(0, 3).join(' | ') : ''));
    } catch (e) { note('Bataille navale', false, String(e.message || e).slice(0, 300)); if (p) await p.screenshot({ path: path.join(RAPPORT, 'echec-naval.png') }).catch(() => {}); }
    if (p) await p.close();
  }

  await br.close(); srv.close();
  fs.writeFileSync(path.join(RAPPORT, 'rapport.json'), JSON.stringify({ date: new Date().toISOString(), version: fs.readFileSync(path.join(DEPOT, 'VERSION.txt'), 'utf8').trim(), resultats }, null, 1));
  const ko = resultats.filter(r => !r.ok).length;
  console.log(ko ? `\n${ko} contrôle(s) en échec sur ${resultats.length}.` : `\nTout est vert : ${resultats.length} contrôles.`);
  process.exit(ko ? 1 : 0);
}
main().catch(e => { console.error(e); process.exit(2); });
