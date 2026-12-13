'use strict';
// Reprise d'une partie sauvegardée AVANT l'ajout de lieux de départ (ticket #20, bloc 163).
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/lieux-reprise.js
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js)
//
// Deux sauvegardes figées, écrites quand LIEUX_1607 comptait 312 lieux :
//   fixtures/milan-1607.json               Espagne, jour 0 (sauvegarde de référence du lot Milan) ;
//   fixtures/lieux-312-ville-fondee.json   France, jour 68 : deux villages fondés en Acadie, l'un promu en ville
//                                          (numéro 312, Champlain dedans), Sully en marche de Paris vers Lyon,
//                                          une armée espagnole en marche de Madrid vers Séville.
// La page est rechargée avec la sauvegarde en place, comme chez un joueur. On vérifie, lieu par lieu et armée par armée
// (par identifiant de lieu, pas par numéro) : mêmes maîtres, mêmes armées au même endroit, mêmes destinations, mêmes flottes ;
// les lieux ajoutés ont leur maître de 1607 et une garnison ; puis 30 jours passent sans erreur, une seconde reprise ne
// change plus rien, et la ville fondée garde ses routes.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), vm = require('node:vm'), assert = require('node:assert/strict');
const DEPOT = path.resolve(__dirname, '..', '..'), BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB, BASE0 = 312;
const LIEUX = vm.runInNewContext(fs.readFileSync(path.join(DEPOT, 'src', 'campagne', '110-lieux-1607.part'), 'utf8') + '\nLIEUX_1607');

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

// résumé d'une partie, les lieux désignés par leur identifiant ; nom(i) traduit un numéro de lieu
function resume(S, nom) {
  const fin = a => { const L = a.legs && a.legs[a.legs.length - 1]; return L ? [Math.round(L.x), Math.round(L.y), nom(L.n)] : null; };
  return {
    armees: S.armies.filter(a => !a.dead).map(a => ({ id: a.id, side: a.side, name: a.name, at: nom(a.at), gate: nom(a.gate), target: nom(a.target), x: Math.round(a.x), y: Math.round(a.y),
      etapes: a.legs.length, fin: fin(a), regiments: a.units.length })),
    flottes: (S.fleets || []).map(f => ({ id: f.id, side: f.side, at: nom(f.at), dest: nom(f.dest), x: Math.round(f.x), y: Math.round(f.y), etapes: f.legs.length })),
    patrouilles: (S.tpat || []).map(t => [t.id, nom(t.n)]),
  };
}

async function essai(ctx, base, fichier) {
  const texte = fs.readFileSync(path.join(__dirname, 'fixtures', fichier), 'utf8'), S0 = JSON.parse(texte);
  const nd = (S0.colo && S0.colo.nd || []).map(d => d.id);
  assert.equal(S0.lieux, undefined, 'la sauvegarde figée date d\'avant S.lieux');
  const nom0 = i => i == null ? null : i < BASE0 ? LIEUX[i][0] : nd[i - BASE0] || '?' + i;
  const R0 = resume(S0, nom0);
  const p = await ctx.newPage(), errs = [];
  p.on('pageerror', e => errs.push(String(e.message).slice(0, 300)));
  // erreurs de console : seulement celles de la reprise et de la colonisation (les autres blocs ont leurs propres contrôles)
  p.on('console', m => { if (m.type() === 'error' && /\[REPRISE\]|\[COLONIES\]/.test(m.text())) errs.push(m.text().slice(0, 300)); });
  await p.addInitScript(v => { if (!sessionStorage.getItem('__mis')) { sessionStorage.setItem('__mis', '1'); localStorage.setItem('bnw.monde.v1', v); } }, texte);
  await p.goto(base + 'index.html?carte=monde');
  await p.waitForFunction(() => { try { return window.__ev('!!(S&&S.lieux&&N.length&&CELL.length)'); } catch (e) { return false; } }, null, { timeout: 180000, polling: 1000 });
  await p.waitForTimeout(1500);
  const ev = c => p.evaluate(c => window.__ev(c), c);
  const lire = async () => JSON.parse(await ev(`JSON.stringify({S,ids:N.map(n=>n.id),base:LIEUX_1607.length,o0:N.map(n=>n.o0),taille:N.map(n=>n.size),
    cell:N.map(n=>!!CELL[n.i]),routes:N.map(n=>ADJ[n.i].length)})`));
  const comparer = (E, quand) => {
    const nom1 = i => i == null ? null : E.ids[i] || '?' + i, R1 = resume(E.S, nom1), S1 = E.S;
    assert.equal(S1.day, S0.day, quand + ' : même jour');
    for (const id in S0.own) assert.equal(S1.own[id], S0.own[id], quand + ' : maître de ' + id);
    const A1 = new Map(R1.armees.map(a => [a.id, a]));
    for (const a of R0.armees) assert.deepEqual(A1.get(a.id), a, quand + ' : armée ' + a.name);
    assert.deepEqual(R1.flottes, R0.flottes, quand + ' : flottes');
    assert.deepEqual(R1.patrouilles, R0.patrouilles, quand + ' : patrouilles');
    assert.equal(S1.lieux, E.base, quand + ' : S.lieux');
    // les lieux ajoutés : maître de 1607, garnison comme en début de partie, province et routes
    const ajout = E.ids.slice(BASE0, E.base), gar = R1.armees.filter(a => !R0.armees.some(b => b.id === a.id));
    for (const [k, id] of ajout.entries()) {
      const i = BASE0 + k;
      assert.equal(S1.own[id], E.o0[i], quand + ' : maître du nouveau lieu ' + id);
      assert.ok(E.cell[i], quand + ' : province de ' + id); // les routes : une île à une seule ville (Cagliari, Bastia) n'en a pas
      if (S0.bnw && E.taille[i] >= 1) assert.equal(gar.filter(a => a.at === id && a.side === E.o0[i]).length, 1, quand + ' : une garnison à ' + id);
    }
    assert.equal(gar.length, S0.bnw ? ajout.filter((id, k) => E.taille[BASE0 + k] >= 1).length : 0, quand + ' : pas d\'autre armée créée');
    // les villes fondées en cours de partie viennent après les lieux de départ, dans le même ordre
    assert.deepEqual(E.ids.slice(E.base), nd, quand + ' : villes fondées');
    for (const [k, id] of nd.entries()) assert.ok(E.routes[E.base + k] > 0 && S1.own[id] === S0.own[id], quand + ' : ville fondée ' + id);
    return { ajout: ajout.length, garnisons: gar.length };
  };
  const r = comparer(await lire(), 'reprise');
  // seconde reprise sans recharger : plus rien à migrer
  await ev('(()=>{save();S=load();fixOldSave();afterLoad();return 1})()');
  const E2 = await lire(); comparer(E2, 'seconde reprise');
  // 30 jours de jeu
  const j = JSON.parse(await ev(`(()=>{const err=[],marche=S.armies.filter(a=>!a.dead&&a.legs.length).length;
    for(let i=0;i<120;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
      const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}
    S.paused=true;return JSON.stringify({err:[...new Set(err)],jour:Math.round(S.day),marche})})()`));
  assert.deepEqual(j.err, [], fichier + ' : 30 jours sans erreur');
  assert.ok(j.jour >= Math.round(S0.day) + 29, fichier + ' : la partie avance');
  assert.deepEqual(errs, [], fichier + ' : aucune erreur de page');
  await p.evaluate(() => { try { localStorage.clear(); sessionStorage.clear(); } catch (e) {} });
  await p.close();
  console.log(`OK · ${fichier} : ${Object.keys(S0.own).length} lieux et ${R0.armees.length} armées retrouvés, ${R0.armees.filter(a => a.etapes).length} marches reprises, ` +
    `${nd.length} ville(s) fondée(s) décalée(s), ${r.ajout} lieux ajoutés, ${r.garnisons} garnisons, jour ${j.jour}`);
}

(async () => {
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch(), ctx = await br.newContext({ viewport: { width: 1280, height: 720 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  let code = 0;
  try { for (const f of ['milan-1607.json', 'lieux-312-ville-fondee.json']) await essai(ctx, base, f); }
  catch (e) { code = 1; console.error('ÉCHEC · ' + (e.message || e)); }
  await br.close(); srv.close(); process.exit(code);
})();
