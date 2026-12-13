// Contrôle de l'équilibre de l'empire (bloc 165 et flotte de l'argent du bloc 131, chantier 1.3).
//
//   node outils/controle/equilibre-empire.js
//
// Mêmes prérequis que outils/controle/controle.js (Playwright, Chromium ; hors ligne : CONTROLE_LIB=<dossier>).
// Lance une partie d'Espagne en 1607 et vérifie : l'entretien de l'empire, la solde des garnisons lointaines,
// le déficit ordinaire de l'Espagne, la flotte du printemps 1607, le blocus qui la retient, la prise selon le rapport des forces.
'use strict';
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), LIB = process.env.CONTROLE_LIB;
const PW = 'esp';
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


  const R = JSON.parse(await ev(`(()=>{const o={};const E=window.__equilibre,I=s=>income(s);
    o.esp=I('esp');o.fra=I('fra');o.hol=I('hol');o.villes=E.eqeVilles('esp');o.taux=E.eqeTaux('esp');o.tauxFra=E.eqeTaux('fra');o.tauxHol=E.eqeTaux('hol');
    o.loin=E.eqgLoin('esp');o.loinFra=E.eqgLoin('fra');
    // l'IA compte son commerce dans ses moyens
    S.com=S.com||null;comInit();S.com.rev.esp={argent:1200};EQE_IA++;o.ia=income('esp').inc;EQE_IA--;S.com.rev.esp={};
    // flotte du printemps 1607 : en mer dès le premier mois
    S.day=30;comFlota();const c=S.com.cv.find(x=>x.k==='flota');o.prem=c?{t:c.t,km:c.km,argent:c.cargo.argent}:null;
    // prise : escadre anglaise en guerre, sur la route, hasard forcé
    o.p=[comFlotaP(12,8),comFlotaP(8,8),comFlotaP(4,8),comFlotaP(2,8)];
    const f=S.fleets.find(x=>x.side==='ang');setRel('ang','esp','guerre');for(const k in f.ships)f.ships[k]=0;f.ships.vaisseau=12;f.at=null;f.x=c.x+20;f.y=c.y;
    const rnd=Math.random,g0=S.gold.ang;Math.random=()=>.59;comSea(c);Math.random=rnd;
    o.prise={perdue:S.com.fl.lost,enMer:S.com.cv.some(x=>x.k==='flota'),gain:Math.round(S.gold.ang-g0)};
    // blocus du port d'arrivée : la flotte reste au port, la cargaison attend
    f.x=-9e4;S.day=360;const sv=prj(FL_SEV[0],FL_SEV[1]);let B=null,bd=1e9;for(const n of N)if(n.port&&!comAmer(n)&&ownerN(n.i)==='esp'){const d=Math.hypot(n.x-sv[0],n.y-sv[1]);if(d<bd){bd=d;B=n}}
    comSt(N.find(n=>!n.col&&comAmer(n)&&ownerN(n.i)==='esp').id).argent=100;S.block=S.block||{};const b0=S.block[B.id];S.block[B.id]={side:'ang'};comFlota();
    o.blocus={port:B.n,ret:S.com.fl.ret?S.com.fl.ret.argent:0,enMer:S.com.cv.some(x=>x.k==='flota')};
    if(b0)S.block[B.id]=b0;else delete S.block[B.id];comFlota();const c2=S.com.cv.find(x=>x.k==='flota');
    o.apres={argent:c2?c2.cargo.argent:0,ret:S.com.fl.ret};
    // la fenêtre Économie détaille les charges
    S.day=0;openEco();o.eco=document.getElementById('mcard').textContent;closeModal();
    return JSON.stringify(o)})()`));
  const echecs = [], ok = (c, t) => { console.log((c ? 'OK   ' : 'ÉCHEC ') + t); if (!c) echecs.push(t); };
  ok(R.villes > 60 && Math.abs(R.taux - Math.min(.3, (R.villes - 15) * .0025)) < 1e-9, `entretien de l'empire : ${R.villes} villes, ${(R.taux * 100).toFixed(1)} % des recettes`);
  ok(R.esp.adm === Math.round((R.esp.inc) * R.taux) && R.esp.adm > 200, `administration de l'Espagne : ${R.esp.adm} or par mois`);
  ok(R.tauxHol === 0 && !R.hol.adm && R.tauxFra < .05, `petits royaumes épargnés : Provinces-Unies ${R.hol.adm || 0}, France ${R.fra.adm || 0}`);
  ok(R.loin.x > 100 && R.esp.gar === R.loin.x && R.loinFra.x === 0, `garnisons lointaines : Espagne ${R.loin.x} or pour ${R.loin.k} places, France ${R.loinFra.x}`);
  ok(R.esp.up > R.esp.inc, `budget ordinaire de l'Espagne en déficit : ${R.esp.inc} de recettes, ${R.esp.up} de charges`);
  ok(R.fra.up < R.fra.inc, `budget de la France en excédent : ${R.fra.inc} contre ${R.fra.up}`);
  ok(R.ia === R.esp.inc + 1200, `l'IA compte son commerce : ${R.ia} contre ${R.esp.inc}`);
  ok(R.prem && R.prem.t > R.prem.km * .5 && R.prem.argent >= 220, `flotte du printemps 1607 en mer : ${R.prem && Math.round(R.prem.argent)} barres, ${R.prem && Math.round(R.prem.t / R.prem.km * 100)} % du trajet`);
  ok(R.p.join() === '0.6,0.35,0.12,0.03', `chances de prise selon le rapport des forces : ${R.p.join(' / ')}`);
  ok(R.prise.perdue === 1 && !R.prise.enMer && R.prise.gain > 300, `douze vaisseaux contre huit galions enlèvent la flotte : ${R.prise.gain} or de prises`);
  ok(R.blocus.ret > 0 && !R.blocus.enMer, `blocus de ${R.blocus.port} : la flotte reste au port, ${Math.round(R.blocus.ret)} barres attendent`);
  ok(R.apres.argent >= R.blocus.ret && !R.apres.ret, `blocus levé : la flotte part avec ${Math.round(R.apres.argent)} barres`);
  ok(/administration de l'empire/.test(R.eco) && /garnisons lointaines/.test(R.eco), 'la fenêtre Économie détaille les charges d\'empire');
  if (pageErr.length) echecs.push(...pageErr);
  console.log(echecs.length ? `\n${echecs.length} échec(s)` : '\nTout est vert : équilibre de l\'empire.');
  await br.close(); srv.close(); process.exit(echecs.length ? 1 : 0);
})();
