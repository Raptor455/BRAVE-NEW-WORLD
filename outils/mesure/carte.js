// Banc de la carte du monde : temps de chargement, octets téléchargés, images par seconde et temps d'affichage
// d'une vue nette, sur quelques vues types (monde entier, Atlantique, Europe, Québec, Mexique, glissement).
//
//   node outils/mesure/carte.js [sortie.json] [--captures]      (depuis la racine du dépôt ; CONTROLE_LIB comme outils/controle)
//
// Les chiffres d'un navigateur sans écran (rendu logiciel) ne valent que comparés entre eux, sur la même machine.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), zlib = require('zlib');
const DEPOT = path.resolve(__dirname, '..', '..');
const BOUCLE = '/* ================= BOUCLE';
const LIB = process.env.CONTROLE_LIB;
const SORTIE = process.argv.slice(2).find(a => !a.startsWith('--'));
const CAPTURES = process.argv.includes('--captures');
const DIR = path.join(DEPOT, 'outils', 'mesure', 'captures');
function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')],
    [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f;
  return null;
}
// serveur qui compresse comme GitHub Pages (gzip pour le texte) et compte les octets envoyés
const STATS = { n: 0, o: 0, oz: 0, f: {} };
function serveur() {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (/^\/(index|bataille)\.html$/.test(p)) { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); if (i > 0) corps = Buffer.from(t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    const texte = /\.(html|json|js|txt|bin)$/.test(p), z = texte ? zlib.gzipSync(corps, { level: 6 }) : corps;
    STATS.n++; STATS.o += corps.length; STATS.oz += z.length; const k = p.startsWith('/carte/monde/t/') ? 'tuiles' : p; STATS.f[k] = (STATS.f[k] || 0) + z.length;
    const ct = p.endsWith('.html') ? 'text/html; charset=utf-8' : p.endsWith('.json') ? 'application/json' : p.endsWith('.png') ? 'image/png' : p.endsWith('.webp') ? 'image/webp' : 'application/octet-stream';
    r.writeHead(200, { 'content-type': ct, ...(texte ? { 'content-encoding': 'gzip' } : {}) }); r.end(z);
  });
  return new Promise(ok => srv.listen(0, () => ok(srv)));
}
const raz = () => { STATS.n = 0; STATS.o = 0; STATS.oz = 0; STATS.f = {}; };
const mo = o => Math.round(o / 1e4) / 100;

(async () => {
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' }); if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' }); return rt.abort(); });
  const p = await ctx.newPage(), errs = []; p.on('pageerror', e => errs.push(String(e.message).slice(0, 300)));
  const R = { date: new Date().toISOString(), charge: {}, vues: [] };
  raz(); const t0 = Date.now();
  await p.goto(base + 'index.html?carte=monde'); await p.waitForSelector('#chgNew', { state: 'visible', timeout: 180000 });
  R.charge.ecran_titre_s = (Date.now() - t0) / 1000;
  R.charge.octets_titre_mo = mo(STATS.oz); R.charge.requetes_titre = STATS.n;
  const ev = c => p.evaluate(c => window.__ev(c), c);
  await p.click('#chgNew'); await p.waitForTimeout(300);
  const t1 = Date.now();
  await p.evaluate(() => { const b = [...document.querySelectorAll('button')].filter(b => b.offsetParent).find(b => b.innerText.trim() === 'Commencer'); if (b) b.click(); });
  await p.waitForFunction(() => typeof window.__ev === 'function' && window.__ev('typeof S!=="undefined"&&!!S&&!!S.armies'), null, { timeout: 120000, polling: 100 });
  R.charge.partie_s = (Date.now() - t1) / 1000;
  await p.waitForTimeout(1500);
  await p.evaluate(() => { const b = [...document.querySelectorAll('button')].filter(b => b.offsetParent).find(b => b.innerText.trim() === 'Commencer'); if (b) b.click(); });
  await ev("try{closeM()}catch(e){};S.paused=true;1");
  R.charge.octets_total_mo = mo(STATS.oz); R.charge.requetes_total = STATS.n; R.charge.detail = Object.fromEntries(Object.entries(STATS.f).sort((a, b) => b[1] - a[1]).slice(0, 8).map(([k, v]) => [k, mo(v)]));
  R.charge.memoire_mo = await p.evaluate(() => performance.memory ? Math.round(performance.memory.usedJSHeapSize / 1e6) : null);

  // compteur d'images
  await p.evaluate(() => { window.__fr = { n: 0, max: 0, last: performance.now() }; const f = t => { const d = t - window.__fr.last; window.__fr.last = t; window.__fr.n++; if (d > window.__fr.max) window.__fr.max = d; requestAnimationFrame(f); }; requestAnimationFrame(f); });
  const VUES = [
    ['monde', 'centerOn(MW/2,MH/2,minS())'],
    ['atlantique', 'centerOn(...prj(-35,40),.12)'],
    ['europe', 'centerOn(...prj(2,47),.5)'],
    ['quebec_proche', 'centerOn(...prj(-71.2,46.8),3)'],
    ['mexique_proche', 'centerOn(...prj(-99.1,19.4),3)'],
    ['andes_tres_proche', 'centerOn(...prj(-70,-33),8)'],
    ['paris_tres_proche', 'centerOn(...prj(2.35,48.85),10)'],
  ];
  // une vue est « nette » quand toutes ses tuiles de fond sont à jour et qu'aucune tuile de relief n'est en attente
  const net = `(()=>{const w=cv.clientWidth,h=cv.clientHeight,L=lvlOf(view.s),[i0,i1,j0,j1]=tileRange(L,w,h,0);for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++)if(!tileOK(TILES.get(L+'/'+i+'/'+j)))return false;return !MD.load.size&&!MD.want.size&&!MD_DIRTY.length})()`;
  if (CAPTURES) fs.mkdirSync(DIR, { recursive: true });
  for (const [nom, js] of VUES) {
    raz(); await ev(js + ';1');
    const a = Date.now(); let ok = false;
    while (Date.now() - a < 30000) { await p.waitForTimeout(100); if (await ev(net)) { ok = true; break; } }
    const nette = (Date.now() - a) / 1000;
    await p.evaluate(() => { window.__fr.n = 0; window.__fr.max = 0; });
    await p.waitForTimeout(2000);
    const fr = await p.evaluate(() => ({ n: window.__fr.n, max: window.__fr.max }));
    R.vues.push({ nom, nette_s: ok ? nette : '>30', ips: Math.round(fr.n / 2), pire_image_ms: Math.round(fr.max), octets_mo: mo(STATS.oz), tuiles: await ev('MD.T.filter(Boolean).length') });
    if (CAPTURES) await p.screenshot({ path: path.join(DIR, nom + '.png') });
  }
  // glissement continu (comme un joueur qui fait défiler la côte américaine au zoom 1)
  {
    await ev('centerOn(...prj(-75,40),1);1'); await p.waitForTimeout(3000);
    await p.evaluate(() => { window.__fr.n = 0; window.__fr.max = 0; });
    const a = Date.now();
    for (let k = 0; k < 60; k++) { await ev('view.oy+=12;view.ox-=6;clampView();1'); await p.waitForTimeout(50); }
    const d = (Date.now() - a) / 1000, fr = await p.evaluate(() => ({ n: window.__fr.n, max: window.__fr.max }));
    R.vues.push({ nom: 'glissement_cote_us', ips: Math.round(fr.n / d), pire_image_ms: Math.round(fr.max) });
  }
  // zoom continu de l'Europe vers Paris
  {
    await ev('centerOn(...prj(2,47),.3);1'); await p.waitForTimeout(3000);
    await p.evaluate(() => { window.__fr.n = 0; window.__fr.max = 0; });
    const a = Date.now();
    for (let k = 0; k < 40; k++) { await ev('{const [x,y]=prj(2.35,48.85);centerOn(x,y,view.s*1.08)};1'); await p.waitForTimeout(50); }
    const d = (Date.now() - a) / 1000, fr = await p.evaluate(() => ({ n: window.__fr.n, max: window.__fr.max }));
    R.vues.push({ nom: 'zoom_paris', ips: Math.round(fr.n / d), pire_image_ms: Math.round(fr.max) });
  }
  // simulation : 30 jours de jeu (temps par jour)
  {
    const a = Date.now(); await ev('for(let i=0;i<120;i++){S.paused=false;tick(.25)};S.paused=true;1'); R.sim_ms_par_jour = Math.round((Date.now() - a) / 30);
  }
  R.erreurs = errs.slice(0, 5);
  console.log(JSON.stringify(R, null, 1));
  if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(R, null, 1));
  await br.close(); srv.close();
})().catch(e => { console.error(e); process.exit(1); });
