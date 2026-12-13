// Banc d'équilibrage du scénario 1607 : le joueur ne fait rien, les IA jouent, relevé par trimestre.
//
//   node outils/mesure/equilibre-1607.js [puissance=fra] [annees=4]
//
// Mêmes prérequis que outils/controle/controle.js (Playwright, Chromium ; hors ligne : CONTROLE_LIB=<dossier>
// où sont décompressés three@0.128.0, d3-delaunay@6.0.4 et peerjs@1.5.4). Les batailles sont résolues
// automatiquement. Ne modifie rien : il sert les pages du dépôt et ajoute en mémoire l'accès de test.
// Sortie : une ligne par trimestre (or, villes, armées en campagne, hommes, flottes, villages, forts par
// puissance), puis les relations entre puissances, la taille de la sauvegarde et le temps moyen d'un pas.
'use strict';
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), LIB = process.env.CONTROLE_LIB;
const PW = process.argv[2] || 'fra', ANNEES = +(process.argv[3] || 4);
const BOUCLE = '/* ================= BOUCLE';

function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f;
  return null;
}

(async () => {
  const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let c = fs.readFileSync(f);
    if (p === '/index.html') { const t = c.toString('utf8'), i = t.lastIndexOf(BOUCLE); c = Buffer.from(i < 0 ? t : t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(c);
  });
  await new Promise(ok => srv.listen(0, ok));
  const br = await chromium.launch(), ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  const p = await ctx.newPage(), pageErr = [];
  p.on('pageerror', e => pageErr.push(String(e.message).slice(0, 200)));
  await p.goto(`http://localhost:${srv.address().port}/index.html`);
  const ev = c => p.evaluate(c => window.__ev(c), c);
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 180000 });
  await p.click('#chgNew'); await p.click(`#stPeo [data-peo="${PW}"]`); await p.click('#stGo');
  await p.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo'); await ev('S.paused=true;true');

  const releve = `(()=>{const o={};for(const k of Object.keys(S.gold)){const ar=S.armies.filter(a=>a.side===k&&!a.dead);
    o[k]=[Math.round(S.gold[k]),N.filter(n=>S.own[n.id]===k).length,ar.filter(a=>!a.inG&&!a.g).length,
      Math.round(ar.reduce((s,a)=>s+a.units.reduce((t,u)=>t+u.men,0),0)/1000),S.fleets.filter(f=>f.side===k).length,
      (S.colo.v||[]).filter(v=>v.side===k).length,(S.colo.f||[]).filter(v=>v.side===k).length]}
    return JSON.stringify({jour:Math.round(S.day),fin:S.over||'',P:o,communautes:(S.communautes||[]).length,guerresNations:(S.ind.war||[]).length})})()`;
  const ligne = r => `jour ${String(r.jour).padStart(4)} ${r.fin ? '(' + r.fin + ') ' : ''}· ` + Object.entries(r.P).map(([k, v]) => `${k} ${v.join('/')}`).join(' · ') + ` · communautés ${r.communautes} · guerres entre nations ${r.guerresNations}`;
  console.log(`Joueur passif : ${PW}. Par puissance : or / villes / armées en campagne / milliers d'hommes / flottes / villages / forts`);
  console.log(ligne(JSON.parse(await ev(releve))));
  const erreurs = new Set(); let ms = 0, pas = 0;
  for (let q = 0; q < ANNEES * 4; q++) {
    const t0 = Date.now();
    const r = JSON.parse(await ev(`(()=>{const err=[];let n=0;for(let i=0;i<364;i++){if(S.over)break;n++;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
      const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){err.push('résolution : '+e.message)}S.cur=null}}return JSON.stringify({err:[...new Set(err)],n})})()`));
    ms += Date.now() - t0; pas += r.n; r.err.forEach(e => erreurs.add(e));
    console.log(ligne(JSON.parse(await ev(releve))));
  }
  console.log('Relations :', await ev('Object.entries(S.rel).filter(([k,v])=>v!=="paix").map(([k,v])=>k+" "+v).join(", ")'));
  console.log('Sauvegarde (octets) :', await ev('(()=>{save();let n=0;for(const k of Object.keys(localStorage))n+=localStorage[k].length;return n})()'));
  console.log('Pas de simulation (quart de jour) :', (ms / Math.max(1, pas)).toFixed(1), 'ms en moyenne sur cette machine');
  console.log('Erreurs :', [...erreurs, ...pageErr].length ? [...erreurs, ...pageErr] : 'aucune');
  await br.close(); srv.close();
  process.exit(erreurs.size || pageErr.length ? 1 : 0);
})();
