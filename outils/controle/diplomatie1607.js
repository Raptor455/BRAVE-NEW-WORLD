'use strict';
// Diplomatie européenne de 1607 (bloc 166) : motifs de guerre, trêve de Douze Ans, union ibérique, alliés, paix négociée, fenêtre.
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/diplomatie1607.js [dossier de captures]
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js)
//
// Une partie de France est lancée, puis l'état est manipulé pas à pas par la page elle-même (window.__ev).
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), assert = require('node:assert/strict');
const DEPOT = path.resolve(__dirname, '..', '..'), BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB, VUES = process.argv[2];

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
  p.on('pageerror', e => pageErr.push(String(e.message).slice(0, 300)));
  await p.goto(`http://localhost:${srv.address().port}/index.html`);
  const ev = c => p.evaluate(c => window.__ev(c), c), J = async c => JSON.parse(await ev(`JSON.stringify(${c})`));
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 180000 });
  await p.click('#chgNew'); await p.click('#stPeo [data-peo="fra"]'); await p.click('#stGo');
  await p.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo'); await ev('S.paused=true;dvInit();true');
  const vue = async nom => { if (VUES) { fs.mkdirSync(VUES, { recursive: true }); await p.screenshot({ path: path.join(VUES, nom + '.jpg'), type: 'jpeg', quality: 85 }); } };
  let n = 0; const ok = t => console.log(`  ✔ ${++n}. ${t}`);

  // 1. départ : trêve de Douze Ans et union ibérique
  assert.equal(await J(`__de.deTreve('esp','hol')`), 5040); assert.equal(await J(`__de.deUnion('esp','por')`), true);
  assert.equal(await J(`iaPaixPossible('esp','hol')`), false);
  ok('trêve Espagne–Provinces-Unies jusqu\'au printemps 1621, union Espagne–Portugal');

  // 2. motifs et coût d'une guerre pour le joueur
  let c = await J(`__de.deCout('fra','esp')`); assert.equal(c.rep, 5, 'litige de frontière seulement en 1607');
  c = await J(`__de.deCout('fra','sue')`); assert.equal(c.rep, 15, 'aucun motif contre la Suède');
  c = await J(`(S.day+=1100,__de.deCout('fra','esp'))`); assert.equal(c.rep, 0, 'revendication ouverte en 1610'); assert.match(c.t, /Franche-Comté/);
  await ev('S.day-=1100;true');
  ok('motifs : litige −5, sans motif −15, revendication de 1610 reconnue');
  await ev(`DVS.tab='pw';openDip();true`); await vue('diplomatie-puissances-depart');
  let txt = await p.innerText('#mcard'); assert.match(txt, /Trêve de Douze Ans/i); assert.match(txt, /Même roi que/); assert.match(txt, /Vos revendications/); assert.match(txt, /réputation −15/);
  ok('fenêtre : trêve, union, revendications et coût affichés');

  // 3. union : pas de guerre entre les deux couronnes ; une guerre contre l'une vaut pour l'autre, la paix aussi
  await ev(`closeModal();pwSet('esp','por','guerre');true`); assert.equal(await J(`relOf('esp','por')`), 'allie');
  await ev(`pwSet('ang','esp','guerre');true`);
  assert.equal(await J(`relOf('ang','por')`), 'guerre'); assert.match((await J(`S.de.m[relKey('ang','por')]`)).t, /couronne/);
  await ev(`pwSet('ang','esp','paix');true`);
  assert.equal(await J(`relOf('ang','por')`), 'paix'); assert.equal(await J(`__de.deTreve('ang','por')>0&&__de.deTreve('ang','esp')>0`), true);
  ok('union ibérique : guerre et paix communes, trêve de cinq ans ensuite');

  // 4. alliés : la France est alliée des Provinces-Unies ; l'Espagne rompt la trêve
  await ev(`delete S.ia.tr[relKey('esp','hol')];pwSet('esp','hol','guerre');true`);
  let off = await J(`S.pwOff`); assert.equal(off.length, 1); assert.equal(off[0].k, 'appel'); assert.equal(off[0].vs, 'esp');
  await ev(`DVS.tab='pw';openDip();true`); await vue('diplomatie-appel-allie'); txt = await p.innerText('#mcard'); assert.match(txt, /appelle à l'aide contre l'Espagne/);
  const rep0 = await J('S.dv.rep');
  await p.click('[data-pwy="0"]');
  assert.equal(await J(`relOf('fra','esp')`), 'guerre'); assert.equal(await J(`relOf('fra','por')`), 'guerre'); assert.equal(await J('S.dv.rep'), rep0, 'secourir un allié ne coûte rien');
  assert.match((await J(`S.de.m[relKey('fra','esp')]`)).t, /secourir/);
  ok('appel d\'un allié accepté : guerre contre l\'Espagne et le Portugal, réputation intacte');
  // un allié de l'ordinateur entre en guerre de lui-même
  await ev(`setRel('dan','sue','paix');setRel('ang','sue','allie');S.relD[relKey('ang','sue')]=0;delete S.ia.tr[relKey('ang','por')];delete S.ia.tr[relKey('ang','esp')];pwSet('dan','sue','guerre');true`);
  assert.equal(await J(`relOf('ang','dan')`), 'guerre'); assert.equal(await J(`S.de.lie[relKey('ang','dan')]`), 'dan|sue');
  await ev(`pwSet('dan','sue','paix');true`); assert.equal(await J(`relOf('ang','dan')`), 'paix');
  ok('allié de l\'ordinateur : entre en guerre, puis paix générale');

  // 5. paix négociée : la France a pris Besançon, l'Espagne a pris Calais
  await ev(`iaSuivi();S.own.besancon='fra';S.own.calais='esp';S.day+=5;iaSuivi();S.day+=400;true`);
  let V = await J(`__de.deVilles('fra','esp').map(x=>x.id+':'+x.h+':'+x.why)`); assert.ok(V.includes('besancon:fra:prise') && V.includes('calais:esp:prise'), V.join(' '));
  const dur = await J(`__de.deJuge('esp','fra',{c:{calais:'fra',besancon:'fra',lille:'fra'},or:-500})`); assert.equal(dur.ok, false, 'termes léonins refusés');
  await ev(`__de.DES.o='esp';__de.DES.T={c:{calais:'fra',besancon:'esp'},or:0};__de.dePwNeg();true`); await vue('diplomatie-termes-de-paix');
  txt = await p.innerText('#mcard'); assert.match(txt, /Calais passe à la France/); assert.match(txt, /Ils (accepteraient|refuseraient) ces termes/);
  const or0 = await J(`[S.gold.fra,S.gold.esp]`);
  await ev(`S.gold.fra=Math.max(S.gold.fra,900);true`); const or1 = await J(`[S.gold.fra,S.gold.esp]`);
  const juge = await J(`__de.deJuge('esp','fra',{c:{calais:'fra',besancon:'esp'},or:600})`); assert.equal(juge.ok, true, JSON.stringify(juge.L));
  assert.equal(await J(`__de.deProposer('esp',{c:{calais:'fra',besancon:'esp'},or:600})`), true);
  assert.equal(await J(`relOf('fra','esp')`), 'paix'); assert.equal(await J(`relOf('fra','por')`), 'paix', 'le Portugal suit la paix de son roi');
  assert.deepEqual(await J(`[S.own.calais,S.own.besancon]`), ['fra', 'esp']); assert.deepEqual(await J(`[S.gold.fra,S.gold.esp]`), [or1[0] - 600, or1[1] + 600]);
  assert.match((await J('S.de.h[0]'))[1], /Calais passe à la France/); assert.ok(await J(`__de.deTreve('fra','esp')`) > 0);
  ok('paix négociée : échange de villes, indemnité, trêve, traité noté' + (or0 ? '' : ''));

  // 6. rompre la trêve coûte 25 de réputation et la confiance des cours
  const rep1 = await J('S.dv.rep'); await ev(`pwAct('esp','guerre');true`);
  assert.equal(await J(`relOf('fra','esp')`), 'guerre'); assert.equal(await J('S.dv.rep'), Math.max(0, rep1 - 25)); assert.ok(await J(`S.de.mef.fra`) > await J('Math.floor(S.day)'));
  assert.equal(await J(`pwAccepts('dan','fra','allie')`), false);
  ok('trêve rompue : réputation −25, plus d\'alliance possible');
  await ev(`DVS.tab='pw';openDip();true`); await vue('diplomatie-guerre-en-cours'); txt = await p.innerText('#mcard'); assert.match(txt, /Guerre déclarée par la France/); assert.match(txt, /Négocier la paix/);
  await ev(`closeModal();__de.deSigner('fra','esp',{});true`);

  // 7. la Restauration de 1640
  await ev(`S.day=${12150};__de.deMois();true`);
  assert.equal(await J(`__de.deUnion('esp','por')`), false); assert.equal(await J(`relOf('esp','por')`), 'paix');
  assert.ok((await J(`__de.deMotifs('esp','por')`)).some(m => m.k === 'cb')); const obj = await J(`S.ia.obj.esp`); assert.equal(obj && obj.f, 'por', JSON.stringify(obj));
  await ev(`pwSet('ang','esp','guerre');true`); assert.notEqual(await J(`relOf('ang','por')`), 'guerre');
  ok('Restauration : union rompue, l\'Espagne réclame des places portugaises, guerres séparées');

  // 8. l'état se sauvegarde et la simulation continue
  await ev(`JSON.parse(JSON.stringify(S.de));for(let i=0;i<240;i++){S.paused=false;tick(.25);if(S.cur){applyResult(S.cur,autoResolve(S.cur));S.cur=null}}true`);
  assert.deepEqual(pageErr, []);
  ok('60 jours de simulation sans erreur');
  console.log(`Diplomatie 1607 : ${n} contrôles verts`);
  await br.close(); srv.close();
})().catch(e => { console.error(e); process.exit(1); });
