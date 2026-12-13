// Mesure des guerres entre puissances dans le scénario 1607 : le joueur ne fait rien, les IA jouent.
//
//   node outils/mesure/guerres-ia-1607.js [puissance=fra] [annees=5] [difficulte=normal]
//
// Mêmes prérequis que outils/controle/controle.js (Playwright, Chromium ; hors ligne : CONTROLE_LIB=<dossier>
// où sont décompressés three@0.128.0, d3-delaunay@6.0.4 et peerjs@1.5.4). Batailles résolues automatiquement.
// Ne dépend pas du bloc 161 : les prises sont relevées en comparant S.own tous les cinq jours, ce qui permet
// de mesurer aussi une version antérieure. Sortie : chaque ville qui change de main entre puissances, chaque
// changement de relation, le nombre de villes par puissance chaque année, puis le bilan :
//   - villes changées de main entre IA (objectif : au moins 3 en 4 ans) ;
//   - part de ses villes gardée par le joueur passif et par chaque IA (objectif : plus de la moitié à 5 ans).
// Code de sortie 1 si une erreur de simulation est levée.
'use strict';
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), LIB = process.env.CONTROLE_LIB;
const PW = process.argv[2] || 'fra', ANNEES = +(process.argv[3] || 5), DIF = process.argv[4] || 'normal';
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
  await p.click('#chgNew'); await p.click(`#stPeo [data-peo="${PW}"]`);
  if (DIF !== 'normal') await p.click(`#stDif [data-dif="${DIF}"]`);
  await p.click('#stGo');
  await p.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo'); await ev('S.paused=true;true');
  // dans la page : avance de n jours, relève les prises entre puissances et les changements de relation
  await ev(`window.__gi={own:null,rel:null,ev:[],err:[]};window.__giPas=function(nj){const G=window.__gi;
    const vu=()=>{const o={};for(const n of N){if(n.col)continue;const w=ownerN(n.i);if(w)o[n.id]=w}
      if(G.own)for(const id in o){const x=G.own[id],y=o[id];if(x&&x!==y&&isMajor(x)&&isMajor(y))G.ev.push({j:Math.floor(S.day),t:'prise',id,nom:N[NI[id]].n,de:x,a:y,ia:!isHuman(x)&&!isHuman(y)})}
      G.own=o;const r=Object.assign({},S.rel);if(G.rel)for(const k in r)if(r[k]!==G.rel[k])G.ev.push({j:Math.floor(S.day),t:'rel',k,v:r[k]});G.rel=r};
    if(!G.own)vu();
    for(let i=0;i<nj*4;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){G.err.push(String(e&&e.message||e).slice(0,200))}
      const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){G.err.push('résolution : '+e.message)}S.cur=null}
      if(i%20===19)vu()}
    vu();const v={};for(const k of sidesList())v[k]=N.filter(n=>!n.col&&ownerN(n.i)===k).length;
    const e=G.ev;G.ev=[];return JSON.stringify({jour:Math.floor(S.day),fin:S.over||'',v,e,diff:S.diff,obj:S.ia&&S.ia.obj||null})};true`);
  const an = j => 1607 + Math.floor(j / 360);
  const v0 = JSON.parse(await ev('__giPas(0)')).v, prises = [];
  console.log(`Joueur passif : ${PW}, difficulté ${DIF}, ${ANNEES} ans. Villes au départ : ${Object.entries(v0).map(([k, n]) => k + ' ' + n).join(' · ')}`);
  let dernier = v0, t0 = Date.now();
  for (let a = 1; a <= ANNEES; a++) {
    let r;
    for (let q = 0; q < 4; q++) {
      r = JSON.parse(await ev('__giPas(90)'));
      for (const e of r.e) {
        if (e.t === 'prise') { prises.push(e); console.log(`  ${an(e.j)} (jour ${e.j}) · ${e.nom} : ${e.de} → ${e.a}${e.ia ? '' : ' (joueur)'}`); }
        else console.log(`  ${an(e.j)} (jour ${e.j}) · ${e.k.replace('|', ' et ')} : ${e.v}`);
      }
    }
    dernier = r.v;
    console.log(`Fin de l'an ${a} (jour ${r.jour})${r.fin ? ' [' + r.fin + ']' : ''} · ${Object.entries(r.v).map(([k, n]) => k + ' ' + n).join(' · ')}`);
    if (a === ANNEES && r.obj) console.log('Objectifs en cours :', Object.entries(r.obj).map(([k, o]) => `${k} → ${o.f} (${o.c.join(', ')})`).join(' ; ') || 'aucun');
  }
  const ia4 = prises.filter(e => e.ia && e.j <= 1440).length, ia = prises.filter(e => e.ia).length;
  console.log(`Villes changées de main entre IA : ${ia4} en 4 ans, ${ia} sur ${ANNEES} ans`);
  console.log('Part des villes gardée : ' + Object.keys(v0).map(k => `${k} ${Math.round(100 * Math.min(1, (dernier[k] || 0) / Math.max(1, v0[k])))} %${k === PW ? ' (joueur)' : ''}`).join(' · '));
  const err = [...new Set(JSON.parse(await ev('JSON.stringify(__gi.err)'))), ...pageErr];
  console.log('Durée :', Math.round((Date.now() - t0) / 1000), 's · Erreurs :', err.length ? err : 'aucune');
  await br.close(); srv.close();
  process.exit(err.length ? 1 : 0);
})();
