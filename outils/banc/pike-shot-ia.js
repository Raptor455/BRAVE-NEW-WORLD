// Essai de l'IA et des commandes Pike & Shot (bloc src/bataille/033) : quelques batailles courtes jouées en accéléré.
//
//   CONTROLE_LIB=/home/claude/lib node outils/banc/pike-shot-ia.js          tous les essais
//   PS_STUB=0 …                                                             sans le petit faux window.__ps (mécanique 031 seule)
//
// Vérifie : aucune erreur JS ; boutons de commande selon la sélection ; raccourcis ; l'IA forme le hérisson quand la cavalerie
// arrive et le lève quand elle s'en va ; tireurs près des piques ; canons en ligne et protégés ; salve gardée pour la courte portée ;
// amérindiens au bois ; une armée antique n'est pas touchée. Capture de l'interface : outils/banc/rapport/pike-shot-ui.png.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), RAPPORT = path.join(__dirname, 'rapport'), LIB = process.env.CONTROLE_LIB, BOUCLE = '/* ================= BOUCLE';
const STUB = process.env.PS_STUB !== '0';
fs.mkdirSync(RAPPORT, { recursive: true });
const TER = JSON.parse(fs.readFileSync(path.join(__dirname, 'terrains.json'), 'utf8'));
function libFile(u) { if (!LIB) return null; const dirs = fs.readdirSync(LIB), find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f; return null; }
function serveur() { const srv = http.createServer((q, r) => { const p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (p === '/bataille.html') { let t = corps.toString('utf8'); const i = t.lastIndexOf(BOUCLE);
      // tant que le dessin (032) n'a pas d'allure pour les nouveaux types, on prête celle des Libyens (essai seulement)
      t = t.slice(0, i).replace('const L=LOOK[u.type],', 'const L=LOOK[u.type]||LOOK.lib,').replace('tunic=TUNIC[u.type],', 'tunic=TUNIC[u.type]||0x777777,') + 'window.__ev=c=>eval(c);\n' + t.slice(i);
      corps = Buffer.from(t, 'utf8'); }
    r.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); r.end(corps); });
  return new Promise(ok => srv.listen(0, () => ok(srv))); }
const liste = l => { const out = [], c = {}; for (const [t, n] of l) for (let i = 0; i < n; i++) { c[t] = (c[t] || 0) + 1; out.push({ t, men: 600, label: t + ' ' + c[t] }); } return out; };
const charge = (p, e, ter, pk) => ({ v: 1, st: { day: 1 }, b: { title: 'Essai Pike & Shot, ' + ter, desc: 'Essai.', enemy: 'rom', terrain: TER[ter].t.ter, p: liste(p), e: liste(e), pk: pk || ['car', 'rom'] }, t: TER[ter].t });

// petit faux window.__ps : pose les champs du contrat (la vraie mécanique, si elle est là, le remplace)
function stub() { if (window.__ps) return; const n = window.__psN = { fire: 0, h: 0, dig: 0, carac: 0 };
  window.__ps = { SMOKE: [], FORTS: [], WIND: { x: 0, y: 0 }, smokeAt: () => 0, los: () => ({ ok: true, smoke: 0, friend: false }),
    setFire(u, m) { n.fire++; u.fire = m; }, setHerisson(u, on) { n.h++; u.wantH = on; u.herisson = on ? 1 : 0; }, entrench(u) { n.dig++; u.dig = .05; }, setCaracole(u, on) { n.carac++; u.wantCarac = on; } }; }

const SEUL = process.argv[2] || '';  // un seul essai : ui, herisson, ligne, salve, retranche, indiens, antique
const ESSAIS = [
  { nom: 'hérisson contre une charge de cuirassiers', ter: 'Pô', p: [['cuirass', 3], ['piquiers', 1]], e: [['piquiers', 2], ['mousquet', 2], ['canleg', 1]], f: 'herisson' },
  { nom: 'ligne : tireurs aux piques, canons en batterie, salves', ter: 'Pô', p: [['piquiers', 2], ['mousquet', 3], ['cuirass', 1]], e: [['piquiers', 3], ['mousquet', 4], ['canleg', 2], ['canlourd', 1], ['cuirass', 2], ['reitres', 1], ['dragons', 1]], f: 'ligne' },
  { nom: 'ancienne IA (repli) : hérisson sans erreur', ter: 'Pô', p: [['cuirass', 3], ['piquiers', 1]], e: [['piquiers', 2], ['mousquet', 2], ['canleg', 1], ['reitres', 1]], f: 'herisson', ancienne: true },
  { nom: 'salve générale contre une charge', ter: 'Pô', p: [['cuirass', 2], ['piquiers', 2]], e: [['mousquet', 3], ['arquebuse', 1]], f: 'salve' },
  { nom: 'défenseur moins nombreux : retranchement', ter: 'Pô', p: [['tercio', 3], ['piquiers', 3], ['mousquet', 5], ['cuirass', 3]], e: [['piquiers', 2], ['mousquet', 2], ['canleg', 1]], f: 'retranche' },
  { nom: 'amérindiens au bois', ter: 'Trébie', p: [['mousquet', 3], ['piquiers', 2], ['cuirass', 1]], e: [['guerriers', 3], ['tireurs', 2]], f: 'indiens' },
  { nom: 'armée antique : IA inchangée', ter: 'Pô', p: [['lib', 4], ['hcav', 2], ['sling', 1]], e: [['hastati', 3], ['principes', 2], ['rcav', 1], ['velites', 1]], f: 'antique' },
];

// joué dans la page
function jouer(f) {
  const ev = window.__ev, U = () => ev('units'), step = ev('(dt)=>step(dt)'), regOf = u => window.__carres.regOf(u), ok = u => !u.dead && !u.routing && !u.pend;
  const cen = a => ({ x: a.reduce((s, u) => s + u.x, 0) / a.length, y: a.reduce((s, u) => s + u.y, 0) / a.length });
  const regs = s => [...window.__carres.regs.values()].filter(g => g[0].side === s).map(g => ({ g, sq: g.filter(ok), type: g[0].type })).filter(R => R.sq.length).map(R => Object.assign(R, { c: cen(R.sq) }));
  if (!window.__psGo) { window.__psGo = 1; ev('begin()'); } ev('paused=false');
  const out = { ok: true, notes: [] }, faux = (m) => { out.ok = false; out.notes.push('ÉCHEC : ' + m); }, note = m => out.notes.push(m);
  const run = (sec, each) => { for (let i = 0; i < sec * 10; i++) { step(.1); if (each && i % 10 === 0) each(i / 10); if (ev('ended')) break; } };
  if (f === 'herisson') {
    let maxH = 0, tH = null, dH = null;
    run(75, t => { const pk = regs(1).filter(R => R.type === 'piquiers'), cav = U().filter(u => u.side === 0 && u.type === 'cuirass' && ok(u));
      if (t < 28) for (const u of cav) { const tg = pk.flatMap(R => R.sq).sort((a, b) => Math.hypot(a.x - u.x, a.y - u.y) - Math.hypot(b.x - u.x, b.y - u.y))[0]; if (tg && !(u.order && u.order.target === tg)) u.order = { type: 'attack', target: tg, run: true }; }
      else for (const u of cav) u.order = { type: 'move', x: u.x, y: Math.min(ev('H') - 30, u.y + 600), face: Math.PI / 2, run: true };
      const h = pk.flatMap(R => R.sq).filter(v => v.wantH).length; if (h > maxH) maxH = h;
      if (h && tH == null) { tH = t; const d = Math.min(...cav.map(u => Math.min(...pk.flatMap(R => R.sq).map(v => Math.hypot(v.x - u.x, v.y - u.y))))); dH = Math.round(d); } });
    const still = regs(1).filter(R => R.type === 'piquiers').flatMap(R => R.sq).filter(v => v.wantH).length;
    if (ev('ended')) note('(bataille finie avant le départ de la cavalerie : levée du hérisson non mesurée)');
    note(`hérisson formé à ${tH} s (cavalerie à ${dH} m), carrés en hérisson au plus : ${maxH} ; encore levé après le départ de la cavalerie : ${still}`);
    if (!maxH) faux('les piquiers n\'ont pas formé le hérisson'); if (still && !ev('ended')) faux('le hérisson n\'est pas levé quand la cavalerie s\'éloigne');
  }
  if (f === 'ligne' || f === 'ligne2') {
    // deux temps : jusqu'à 35 s (mesure du dispositif, puis capture), puis la suite de la bataille
    const W = window.__psLigne || (window.__psLigne = { modes: {}, expo: 0, t: 0 }), modes = W.modes;
    run(f === 'ligne' ? 35 : 115, t0 => { const t = W.t++; for (const u of U()) if (u.side === 1 && ok(u) && u.fire) modes[u.fire] = (modes[u.fire] || 0) + 1;
      const R1 = regs(1), P = R1.filter(R => R.type === 'piquiers'), S = R1.filter(R => R.type === 'mousquet'), A = R1.filter(R => R.type === 'canleg' || R.type === 'canlourd'), I = R1.filter(R => P.includes(R) || S.includes(R));
      // pièces exposées : un ennemi de mêlée à moins de 120 m et pas d'infanterie amie à moins de 150 m
      const foes = U().filter(u => u.side === 0 && ok(u) && u.T.kind !== 'skirm');
      if (A.flatMap(R => R.sq).some(v => foes.some(e => Math.hypot(e.x - v.x, e.y - v.y) < 120) && !I.flatMap(R => R.sq).some(w => Math.hypot(w.x - v.x, w.y - v.y) < 150))) W.expo++;
      // le joueur attaque à partir de 40 s : toute son armée sur l'ennemi le plus proche
      if (t >= 40 && t % 5 === 0) { const en = U().filter(u => u.side === 1 && ok(u)); for (const u of U().filter(u => u.side === 0 && ok(u))) { if (u.contacts.length) continue; const n = en.sort((a, b) => Math.hypot(a.x - u.x, a.y - u.y) - Math.hypot(b.x - u.x, b.y - u.y))[0]; if (n) u.order = { type: 'attack', target: n, run: Math.hypot(n.x - u.x, n.y - u.y) < 150 }; } } });
    if (f === 'ligne') { const R1 = regs(1), P = R1.filter(R => R.type === 'piquiers'), S = R1.filter(R => R.type === 'mousquet'), A = R1.filter(R => R.type === 'canleg' || R.type === 'canlourd'), I = R1.filter(R => P.includes(R) || S.includes(R));
      const shotPike = S.map(R => Math.round(Math.min(...P.map(Q => Math.hypot(Q.c.x - R.c.x, Q.c.y - R.c.y)))));
      const ic = cen(I.flatMap(R => R.sq)), ec = cen(regs(0).flatMap(R => R.sq)), l = Math.hypot(ec.x - ic.x, ec.y - ic.y), fx = (ec.x - ic.x) / l, fy = (ec.y - ic.y) / l, fw = v => (v.x - ic.x) * fx + (v.y - ic.y) * fy;
      const art = { regs: A.map(R => ({ type: R.type, avant: Math.round(R.sq.reduce((a, v) => a + fw(v), 0) / R.sq.length), ecart: Math.round(Math.max(...R.sq.map(fw)) - Math.min(...R.sq.map(fw))) })), st: [...window.__psIA.ST.values()].map(s => s.st).filter(Boolean) };
      note('distance tireurs → piques à 35 s : ' + shotPike.join(', ') + ' m');
      note('canons à 35 s (avant = en avant du centre de l\'infanterie, écart = profondeur de la ligne de pièces) : ' + JSON.stringify(art));
      if (!shotPike.length || Math.max(...shotPike) > 200) faux('tireurs loin des piques');
      if (!art.regs.length || art.regs.some(r => r.ecart > 45)) faux('canons pas en ligne');
      const c = window.__bellum.cam, au = cen(R1.flatMap(R => R.sq)); c.tx = au.x; c.ty = au.y; c.dist = 2000; }
    else { note('pièces exposées seules : ' + W.expo + ' s'); note('modes de feu vus (carrés × relevés) : ' + JSON.stringify(modes));
      if (W.expo > 15) faux('canons laissés seuls'); if (!modes.roul) faux('pas de feu roulant');
      const R = regs(1).filter(R => R.type === 'reitres').flatMap(R => R.sq); note('reîtres en caracole : ' + R.filter(v => v.wantCarac).length + '/' + R.length); }
  }
  if (f === 'salve') {
    // le joueur lance piquiers et cuirassiers sur des mousquetaires sans piques
    const seq = []; let last = '';
    run(90, t => { const en = U().filter(u => u.side === 1 && ok(u)); for (const u of U().filter(u => u.side === 0 && ok(u))) { if (u.contacts.length || u.order && u.order.type === 'attack' && ok(u.order.target)) continue; const n = en.sort((a, b) => Math.hypot(a.x - u.x, a.y - u.y) - Math.hypot(b.x - u.x, b.y - u.y))[0]; if (n) u.order = { type: 'attack', target: n, run: true }; }
      const c = {}; for (const u of en) if (u.fire) c[u.fire] = (c[u.fire] || 0) + 1; const k = JSON.stringify(c); if (k !== last) { last = k; seq.push(t + ' s ' + k); } });
    note('modes de feu des mousquetaires : ' + seq.join(' ; '));
    if (!seq.some(x => /salve/.test(x))) faux('jamais de salve générale'); if (!seq.some(x => /hold/.test(x))) faux('feu jamais retenu devant la charge');
  }
  if (f === 'retranche') {
    let dig = 0, post = '';
    run(70, t => { dig = Math.max(dig, U().filter(u => u.side === 1 && ok(u) && (u.dig > 0 || u.wantDig)).length); post = window.__iaB.post + ' (' + window.__iaB.why + ')'; });
    note('posture de l\'IA : ' + post + ' ; carrés retranchés : ' + dig);
    if (!dig) faux('le défenseur moins nombreux ne se retranche pas');
  }
  if (f === 'indiens') {
    const inF = ev('inForest'); let best = 0, st = {};
    run(120, t => { const N = U().filter(u => u.side === 1 && ok(u)); const k = N.filter(inF).length / Math.max(1, N.length); if (k > best) best = k; for (const s of window.__psIA.ST.values()) if (s.st) st[s.st] = (st[s.st] || 0) + 1; });
    note(`part des amérindiens au bois (au mieux) : ${Math.round(best * 100)} % ; états : ${JSON.stringify(st)}`);
    if (best < .5) faux('les amérindiens ne gagnent pas les bois');
  }
  if (f === 'antique') {
    run(80);
    const touched = U().filter(u => u.fire || u.wantH || u.wantCarac || u.wantDig || u._psTgt).length;
    note('carrés touchés par la doctrine : ' + touched + ' ; états : ' + window.__psIA.ST.size);
    if (touched || window.__psIA.ST.size) faux('la doctrine Pike & Shot touche une armée antique');
  }
  const P = window.__psIA.PERF; if (P.n) note(`doctrine : ${P.n} passes, ${(P.ms / P.n).toFixed(2)} ms en moyenne`);
  out.temps = Math.round(ev('time')); out.fini = !!ev('ended'); out.appels = window.__psN || null;
  return out;
}

// interface : boutons selon la sélection, raccourcis
async function ui(p) {
  const r = await p.evaluate(() => {
    const ev = window.__ev, U = ev('units'), sel = ev('selected');
    const pick = ty => { sel.clear(); const u = U.find(v => v.side === 0 && v.type === ty && !v.dead); if (u) for (const v of window.__carres.regOf(u)) sel.add(v); ev('renderSel()'); return !!u; };
    const vis = () => [...document.querySelectorAll('#psBtns button[data-ps]')].filter(b => !b.hidden && b.offsetParent).map(b => b.dataset.ps + (b.classList.contains('act') ? '*' : ''));
    const o = {};
    for (const ty of ['tercio', 'mousquet', 'piquiers', 'cuirass', 'reitres', 'canleg', 'chevleg']) o[ty] = pick(ty) ? vis().join(' ') : '(absent)';
    return o; });
  const attendu = { tercio: ['roul', 'salve', 'hold', 'h', 'dig'], mousquet: ['roul', 'salve', 'hold', 'dig'], piquiers: ['h', 'dig'], cuirass: ['carac'], reitres: ['carac'], canleg: ['roul', 'salve', 'hold'], chevleg: [] };
  const err = [];
  for (const k in attendu) { if (r[k] === '(absent)') continue; const got = r[k].replace(/\*/g, '').split(' ').filter(Boolean).sort().join(' '), want = [...attendu[k]].sort().join(' '); if (got !== want) err.push(`${k} : ${got} (attendu ${want})`); }
  // raccourcis sur les piquiers : H met le hérisson ; sur les mousquetaires, G fait tourner le mode de feu
  await p.evaluate(() => { const ev = window.__ev, U = ev('units'), sel = ev('selected'); sel.clear(); const u = U.find(v => v.side === 0 && v.type === 'piquiers'); for (const v of window.__carres.regOf(u)) sel.add(v); ev('renderSel()'); });
  await p.keyboard.press('h');
  const h = await p.evaluate(() => { const u = window.__ev('units').find(v => v.side === 0 && v.type === 'piquiers'); return window.__carres.regOf(u).every(v => v.wantH); });
  if (!h) err.push('la touche H ne forme pas le hérisson');
  await p.evaluate(() => { const ev = window.__ev, U = ev('units'), sel = ev('selected'); sel.clear(); const u = U.find(v => v.side === 0 && v.type === 'mousquet'); for (const v of window.__carres.regOf(u)) sel.add(v); ev('renderSel()'); });
  await p.keyboard.press('g'); const f1 = await p.evaluate(() => window.__ev('units').find(v => v.side === 0 && v.type === 'mousquet').fire);
  await p.keyboard.press('g'); const f2 = await p.evaluate(() => window.__ev('units').find(v => v.side === 0 && v.type === 'mousquet').fire);
  if (!f1 || f1 === f2) err.push(`la touche G ne change pas le mode de feu (${f1} → ${f2})`);
  // capture : un tercio choisi
  await p.evaluate(() => { const ev = window.__ev, U = ev('units'), sel = ev('selected'); sel.clear(); const u = U.find(v => v.side === 0 && v.type === 'tercio'); for (const v of window.__carres.regOf(u)) sel.add(v); ev('renderSel()');
    const c = window.__bellum.cam, g = window.__carres.regOf(u); c.tx = g.reduce((a, v) => a + v.x, 0) / g.length; c.ty = g.reduce((a, v) => a + v.y, 0) / g.length - 150; c.dist = 1400; });
  await p.evaluate(() => { const s = document.getElementById('start'); if (s) s.hidden = true; }); await p.waitForTimeout(800);
  return { boutons: r, err };
}

(async () => {
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`, br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1280, height: 760 }, deviceScaleFactor: 1 });
  await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const u = rt.request().url(), f = libFile(u); if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' }); if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' }); return LIB ? rt.abort() : rt.continue(); });
  let echec = 0;
  const ouvrir = async (c, graine, ancienne) => { const p = await ctx.newPage(), errs = []; p.on('pageerror', e => errs.push(String(e.message).slice(0, 200)));
    p.on('console', m => { if (m.type() === 'warning' && /pike&shot/.test(m.text())) errs.push(m.text().slice(0, 200)); });
    await p.addInitScript(s => { let x = s * 9301 + 49297; Math.random = () => { x = (x * 9301 + 49297) % 233280; return x / 233280; }; }, graine);
    if (STUB) await p.addInitScript(stub);
    await p.goto(base + 'bataille.html?banc=1#c=' + encodeURIComponent(JSON.stringify(c)), { waitUntil: 'load' });
    await p.waitForFunction(() => window.__bellum && window.__bellum.units && window.__bellum.units.length > 0 && typeof window.__ev === 'function' && window.__carres && window.__carres.regs.size > 0, null, { timeout: 120000 });
    await p.waitForTimeout(800); if (ancienne) await p.evaluate(() => { window.__iaB.on = false; }); return { p, errs }; };
  // l'interface
  if (!SEUL || SEUL === 'ui') { const { p, errs } = await ouvrir(charge([['tercio', 1], ['mousquet', 1], ['piquiers', 1], ['cuirass', 1], ['reitres', 1], ['canleg', 1], ['chevleg', 1]], [['piquiers', 2], ['mousquet', 2]], 'Pô'), 3);
    const r = await ui(p); await p.screenshot({ path: path.join(RAPPORT, 'pike-shot-ui.png') });
    console.log('Interface : boutons selon la sélection ' + JSON.stringify(r.boutons)); for (const e of r.err) console.log('  ÉCHEC : ' + e);
    if (errs.length) console.log('  erreurs JS : ' + errs.join(' | ')); if (r.err.length || errs.length) echec++; await p.close(); }
  for (const [i, E] of ESSAIS.entries()) { if (SEUL && E.f !== SEUL) continue;
    const { p, errs } = await ouvrir(charge(E.p, E.e, E.ter), i + 1, E.ancienne); let r;
    try { r = await p.evaluate(jouer, E.f); } catch (e) { r = { ok: false, notes: ['ÉCHEC : ' + String(e.message).slice(0, 300)] }; }
    if (E.f === 'ligne' && r.ok !== undefined) { await p.waitForTimeout(700); await p.screenshot({ path: path.join(RAPPORT, 'pike-shot-ligne.png') });
      try { const r2 = await p.evaluate(jouer, 'ligne2'); r.ok = r.ok && r2.ok; r.notes.push(...r2.notes); r.temps = r2.temps; r.fini = r2.fini; } catch (e) { r.ok = false; r.notes.push('ÉCHEC : ' + String(e.message).slice(0, 300)); } }
    console.log(`${r.ok && !errs.length ? 'ok   ' : 'ÉCHEC'} ${E.nom} (${r.temps} s${r.fini ? ', finie' : ''})`); for (const n of r.notes) console.log('      ' + n);
    if (r.appels) console.log('      appels à __ps : ' + JSON.stringify(r.appels));
    if (errs.length) console.log('      erreurs JS : ' + [...new Set(errs)].slice(0, 4).join(' | '));
    if (!r.ok || errs.length) echec++; await p.close(); }
  await br.close(); srv.close();
  console.log(echec ? `\n${echec} essai(s) en échec.` : '\nTout est vert.'); process.exit(echec ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
