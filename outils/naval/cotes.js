// Côtes réelles pour la bataille navale : fabrique des configurations d'essai près de côtes américaines.
//
//   node outils/naval/cotes.js                 (écrit outils/naval/cotes/<lieu>.json)
//   node outils/naval/cotes.js captures=<dossier>   (et fait deux captures par lieu dans ce dossier)
//
// Le calcul est celui de la campagne : la page index.html?carte=monde est ouverte, puis nv3Land (bloc 094)
// découpe les polygones de carte/monde/cotes.json autour du lieu. Ensuite : naval.html?cote=<lieu>.
// Hors ligne : CONTROLE_LIB=<dossier> comme pour outils/controle/controle.js.

const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');

const DEPOT = path.resolve(__dirname, '..', '..');
const SORTIE = path.join(__dirname, 'cotes');
const CAPT = (process.argv.find(a => a.startsWith('captures=')) || '').slice(9);
const LIB = process.env.CONTROLE_LIB;
const BOUCLE = '/* ================= BOUCLE'; // le code de la campagne est dans une fonction : accès de test injecté en mémoire, comme controle.js

// lieux d'essai : point du combat (lon, lat) et deux escadres plausibles
const LIEUX = {
  havane: { lon: -82.36, lat: 23.17, place: 'Devant La Havane', year: 'été 1628',
    sides: [{ nat: 'hol', name: 'Escadre de Piet Heyn', sq: [{ n: 'Vaisseaux de Heyn', t: 'vaisseau', k: 3 }, { n: 'Frégates de Loncq', t: 'fregate', k: 5 }, { n: 'Brigantins', t: 'brigantin', k: 3 }] },
      { nat: 'esp', name: 'Flotte de Benavides', sq: [{ n: 'Galions de Benavides', t: 'galion', k: 4 }, { n: 'Frégates', t: 'fregate', k: 3 }, { n: 'Flotte de l\'argent', t: 'flute', k: 6, troops: 40 }] }] },
  carthagene: { lon: -75.60, lat: 10.38, place: 'Devant Carthagène des Indes', year: 'juin 1708',
    sides: [{ nat: 'ang', name: 'Escadre de Wager', sq: [{ n: 'Vaisseaux de Wager', t: 'vaisseau', k: 4 }, { n: 'Sloops de Windsor', t: 'sloop', k: 3 }] },
      { nat: 'esp', name: 'Flotte de Casa Alegre', sq: [{ n: 'Galions de Casa Alegre', t: 'galion', k: 3 }, { n: 'Frégates', t: 'fregate', k: 2 }, { n: 'Flûtes', t: 'flute', k: 5, troops: 30 }] }] },
  chesapeake: { lon: -76.30, lat: 37.25, place: 'Baie de Chesapeake, devant la York', year: 'juin 1667',
    sides: [{ nat: 'ang', name: 'Garde de Virginie', sq: [{ n: 'Frégate Elizabeth', t: 'fregate', k: 2 }, { n: 'Navires du tabac', t: 'flute', k: 8, troops: 10 }] },
      { nat: 'hol', name: 'Escadre de Krijnssen', sq: [{ n: 'Vaisseaux de Krijnssen', t: 'vaisseau', k: 2 }, { n: 'Frégates', t: 'fregate', k: 3 }] }] },
};

function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB), find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  for (const [r, f] of [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')],
    [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')], [/FBXLoader/, find('three', 'examples/js/loaders/FBXLoader.js')], [/NURBSCurve/, find('three', 'examples/js/curves/NURBSCurve.js')],
    [/NURBSUtils/, find('three', 'examples/js/curves/NURBSUtils.js')], [/fflate/, find('three', 'examples/js/libs/fflate.min.js')]])
    if (r.test(u) && f && fs.existsSync(f)) return f;
  return null;
}

(async () => {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (p === '/index.html') { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); if (i > 0) corps = Buffer.from(t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : p.endsWith('.json') ? 'application/json' : 'application/octet-stream' }); r.end(corps);
  });
  await new Promise(ok => srv.listen(0, ok));
  const base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 }, deviceScaleFactor: 1 });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const f = libFile(rt.request().url()); if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' }); return rt.fulfill({ body: '', contentType: 'text/css' }); });

  // 1. la campagne sur la carte du monde : polygones de côte autour de chaque lieu
  const p = await ctx.newPage();
  await p.goto(base + 'index.html?carte=monde');
  await p.waitForFunction(() => typeof window.__ev === 'function' && window.__ev('MD.ok&&LAND.length>0'), null, { timeout: 180000 });
  fs.mkdirSync(SORTIE, { recursive: true });
  for (const [nom, L] of Object.entries(LIEUX)) {
    const land = await p.evaluate(c => window.__ev(c), `(()=>{const [x,y]=prj(${L.lon},${L.lat});return nv3Land(x,y)})()`);
    const cfg = { place: L.place, year: L.year, sides: L.sides, wind: null, land };
    fs.writeFileSync(path.join(SORTIE, nom + '.json'), JSON.stringify(cfg));
    const b64 = Buffer.from(JSON.stringify(cfg)).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    console.log(`${nom} : ${land.length} polygone(s), ${land.reduce((a, q) => a + q.length, 0)} points, #n= de ${(b64.length / 1024).toFixed(1)} Ko`);
  }
  await p.close();

  // 2. captures : la vue de départ et la vue d'ensemble, et aucun navire à terre au départ
  if (CAPT) {
    fs.mkdirSync(CAPT, { recursive: true });
    for (const nom of Object.keys(LIEUX)) {
      const q = await ctx.newPage(), errs = []; q.on('pageerror', e => errs.push(e.message));
      await q.goto(base + 'naval.html?cote=' + nom);
      await q.waitForFunction(() => window.__naval && window.__naval.S, null, { timeout: 60000 });
      const r = await q.evaluate(() => { document.getElementById('start').hidden = true; const N = window.__naval;
        return { terre: N.LAND.length, min: Math.round(Math.min(...N.ships.map(s => N.sdist(s.x, s.y)))) }; });
      await q.waitForTimeout(1200);
      await q.screenshot({ path: path.join(CAPT, `naval-${nom}-depart.png`) });
      await q.evaluate(() => { const c = window.__naval.cam; c.tx = 3000; c.ty = 2000; c.dist = 6000; c.pitch = 1.0; });
      await q.waitForTimeout(800);
      await q.screenshot({ path: path.join(CAPT, `naval-${nom}-ensemble.png`) });
      console.log(`${nom} : ${r.terre} terre(s) dans naval.html, navire le plus près de la côte à ${r.min} m` + (errs.length ? ' · erreurs : ' + errs.join(' | ') : ''));
      await q.close();
    }
  }
  await br.close(); srv.close();
})().catch(e => { console.error(e); process.exit(1); });
