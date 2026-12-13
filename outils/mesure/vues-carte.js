// Captures des vues de carte de l'audit du 12 décembre (ticket #14), toujours au même cadrage,
// et mesure de fluidité aux mêmes vues. Sert aux comparaisons avant et après.
//   CONTROLE_LIB=/tmp/lib node outils/mesure/vues-carte.js <dossier de sortie> [dépôt à servir]
//   VUES=monde,quebec pour ne refaire que certaines vues.
// France, 1er mars 1607, partie en pause, 1600 × 900, même tirage à chaque lancement.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const SORTIE = path.resolve(process.argv[2] || 'outils/mesure/vues');
const DEPOT = path.resolve(process.argv[3] || path.join(__dirname, '..', '..'));
const BOUCLE = '/* ================= BOUCLE';
const LIB = process.env.CONTROLE_LIB;
// nom, longitude, latitude, zoom
const SEULES = (process.env.VUES || '').split(',').filter(Boolean);
const VUES = [
  ['monde', -30, 30, 0],            // zoom minimal : bord est, Afrique, noms des nations
  ['atlantique-nord', -45, 42, .2],
  ['depart-france', 1, 48.3, 1.6],
  ['paris-zoom3', 2.35, 48.85, 3],
  ['alpes-italie', 9.5, 45.3, .9],
  ['caraibes', -73, 19.5, 1.6],
  ['quebec', -71.2, 46.8, 1.1],     // voile d'exploration
  ['nations-nord-est', -76, 41, .45],
];
function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')],
    [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f;
  return null;
}
function serveur() {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (p === '/index.html') { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); if (i > 0) corps = Buffer.from(t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(corps);
  });
  return new Promise(ok => srv.listen(0, () => ok(srv)));
}
(async () => {
  fs.mkdirSync(SORTIE, { recursive: true });
  const srv = await serveur(), br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' }); return rt.abort(); });
  const p = await ctx.newPage(), errs = []; p.on('pageerror', e => errs.push(String(e.message).slice(0, 300)));
  const ev = c => p.evaluate(c => window.__ev(c), c);
  await p.goto(`http://localhost:${srv.address().port}/index.html?carte=monde`);
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 });
  await p.click('#chgNew'); await p.click('#stPeo [data-peo="fra"]');
  await ev(`(()=>{const o=Math.random;let s=16070301;Math.random=()=>((s=(Math.imul(1664525,s)+1013904223)>>>0)/4294967296);try{$('stGo').click()}finally{Math.random=o}})()`);
  await p.waitForFunction(() => document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo');
  await ev('S.paused=true;true');
  const mesures = {};
  for (const [nom, lon, lat, z] of VUES.filter(v => !SEULES.length || SEULES.includes(v[0]))) {
    await ev(`centerOn(...prj(${lon},${lat}),${z || 'minS()'});true`);
    await p.waitForTimeout(z >= 3 ? 9000 : 6000);
    await p.screenshot({ path: path.join(SORTIE, nom + '.jpg'), quality: 90 });
    // intervalle entre images, carte fixe puis en panoramique : médiane et 95e centile
    mesures[nom] = await p.evaluate(async () => {
      const frame = () => new Promise(requestAnimationFrame), r = [];
      for (const mobile of [false, true]) {
        let t = await frame(); const a = [];
        for (let i = 0; i < 60; i++) { if (mobile) window.__ev('panCarte(' + (i < 30 ? 3 : -3) + ',0)'); const u = await frame(); a.push(u - t); t = u; }
        a.sort((x, y) => x - y); r.push([a[29], a[56]].map(x => +x.toFixed(1)));
      }
      return { fixe: r[0], panoramique: r[1] };
    });
    console.log(nom, JSON.stringify(mesures[nom]));
  }
  fs.writeFileSync(path.join(SORTIE, 'fluidite.json'), JSON.stringify(mesures, null, 1));
  if (errs.length) { console.log('ERREURS', errs); process.exitCode = 1; }
  await br.close(); srv.close();
})();
