// Partie à deux sur la carte du monde, scénario 1607 (les étapes « deux » et « trois » de controle.js
// tournent sur la Méditerranée de 218).
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/deux-monde.js
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js)
//
// L'hôte commence la campagne de 1607 avec la France et ouvre un salon (?mplocal : liaison locale,
// sans serveur). L'invité rejoint et tient l'Angleterre. Vérifie :
//   1. que l'invité est prêt, sur la carte du monde, à la date de l'hôte après 32 jours de jeu ;
//   2. qu'un ordre de marche donné par l'invité à une armée anglaise arrive chez l'hôte ;
//   3. que l'Angleterre n'est plus jouée par l'IA chez l'hôte ;
//   4. qu'aucune erreur JavaScript n'est levée dans l'une ou l'autre page.
'use strict';
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), assert = require('node:assert/strict');
const DEPOT = path.resolve(__dirname, '..', '..'), RAPPORT = path.join(__dirname, 'rapport');
const BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB;

function libFile(u) {
  if (!LIB) return null;
  const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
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

async function main() {
  fs.mkdirSync(RAPPORT, { recursive: true });
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  const ouvrir = async () => {
    const p = await ctx.newPage(); p.errs = [];
    p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
    await p.goto(base + 'index.html?mplocal');
    await p.waitForSelector('#chgNew', { state: 'visible', timeout: 180000 });
    p.ev = c => p.evaluate(c => window.__ev(c), c);
    return p;
  };
  let A, B;
  try {
    A = await ouvrir();
    await A.click('#chgNew'); await A.click('#stPeo [data-peo="fra"]'); await A.click('#stGo');
    await A.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
    await A.click('#mGo'); await A.ev('S.paused=true;true');
    assert.equal(await A.ev('ME()'), 'fra', 'l\'hôte tient la France');
    await A.ev('mpHost(false);true'); await A.waitForFunction(() => window.__ev('!!MP.code'), null, { timeout: 30000 });
    const code = await A.ev('MP.code');

    B = await ouvrir();
    await B.ev(`(MP.nick='Anglais',mpJoin('${code}','ang'),1)`);
    await B.waitForFunction(() => window.__ev('!!MP.ready'), null, { timeout: 120000 });

    // La décision invitée passe par l’hôte, qui déduit le pays de la
    // connexion. Le numéro de puissance envoyé par le client est ignoré.
    await B.ev("mpGuestDiff({k:'marches22',action:'edit',valeur:'reserve',side:'fra'});true");
    await A.waitForFunction(()=>window.__ev("S.marches22?.choix.ang?.edit==='reserve'"),null,{timeout:30000});
    assert.equal(await A.ev("S.marches22.choix.fra?.edit||'libre'"),'libre');
    await B.waitForFunction(()=>window.__ev("S.marches22?.choix.ang?.edit==='reserve'"),null,{timeout:30000});

    // Acte intérieur d'un invité. Le pays déclaré n'a aucune autorité.
    await B.ev("mpGuestDiff({k:'conseil30',m:conseil30.mois(),page:'etats',action:'loi0',id:'',side:'fra'});true");
    await A.waitForFunction(()=>window.__ev("!!S.conseil30?.pays.ang?.lois[0]"),null,{timeout:30000});
    assert.equal(await A.ev("!!S.conseil30?.pays.fra?.lois[0]"),false);
    await B.waitForFunction(()=>window.__ev("!!S.conseil30?.pays.ang?.lois[0]"),null,{timeout:30000});

    // L'invité propose un don. Seule la signature de l'hôte déplace l'or.
    const solde=await A.ev('S.gold.fra');
    await B.ev("mpGuestDiff({k:'cours23',action:'proposer',b:'fra',side:'esp',conditions:{...cours23.base(),don:7}});true");
    await A.waitForFunction(()=>window.__ev("S.cours23?.offres.some(x=>x.a==='ang'&&x.b==='fra')"),null,{timeout:30000});
    assert.equal(await A.ev('S.gold.fra'),solde);
    assert.ok(await A.ev("cours23.decision('fra',{action:'accepter',b:'ang',id:S.cours23.offres[0].id})"));
    assert.equal(await A.ev('S.gold.fra'),solde+7);
    await A.ev("mpKfSoon(0);true");
    await B.waitForFunction(()=>window.__ev("cours23.traite('fra','ang')?.don===7"),null,{timeout:30000});

    const d0 = await A.ev('try{closeM()}catch(e){};S.paused=false;S.speed=10;S.day'); await A.bringToFront();
    await A.waitForFunction(d => window.__ev('S.paused=false;S.day') >= d + 32, d0, { timeout: 240000, polling: 1000 });
    await A.ev('S.paused=true;true'); await A.waitForTimeout(3500);

    const conseil=P=>P.ev('JSON.stringify(S.conseil30)').then(JSON.parse);
    assert.deepEqual(await conseil(B),await conseil(A),'mêmes actes, provinces et clôture chez les deux joueurs');
    const cours=P=>P.ev('JSON.stringify(S.cours23)').then(JSON.parse);
    assert.deepEqual(await cours(B),await cours(A),'mêmes traités et politiques économiques');
    const marche=P=>P.ev('JSON.stringify(S.marches22)');
    const registre=await marche(A);
    assert.ok(JSON.parse(registre).jour>=30,'première clôture des marchés');
    assert.deepEqual(JSON.parse(await marche(B)),JSON.parse(registre),'mêmes stocks chez les deux joueurs');
    const ordre = JSON.parse(await B.ev(`(()=>{const a=S.armies.find(x=>x.side==='ang'&&!x.g&&!x.dead&&!x.ship);if(!a)return 'null';
      const n=N.filter(n=>!n.col&&n.i!==a.at).sort((p,q)=>Math.hypot(p.x-a.x,p.y-a.y)-Math.hypot(q.x-a.x,q.y-a.y))[0];
      order(a,n.x,n.y,n.i);return JSON.stringify({id:a.id,vers:n.n})})()`));
    await A.waitForTimeout(3000);
    const recu = ordre ? await A.ev(`(()=>{const a=S.armies.find(x=>x.id===${ordre.id});return !!a&&!!((a.legs&&a.legs.length)||a.wp)})()`) : false;
    const lire = P => P.ev(`JSON.stringify({jour:S.day,role:MP.role,pret:!!MP.ready,moi:ME(),camp:MP.side,miroir:!!S.mirror,villes:N.length,puissances:Object.keys(S.gold).length})`).then(JSON.parse);
    const ha = await lire(A), hb = await lire(B);
    const hum = JSON.parse(await A.ev('JSON.stringify({hum:humanSides(),ia:aiSides()})'));
    const bilan = { d0, ordre, recu, hote: ha, invite: hb, ...hum };
    console.log(JSON.stringify(bilan, null, 1));
    await B.screenshot({ path: path.join(RAPPORT, 'deux-monde-invite.jpg'), quality: 85 });

    assert.ok(ha.jour >= d0 + 32, 'trente-deux jours joués chez l\'hôte');
    assert.ok(hb.pret && hb.role === 'guest', 'invité prêt');
    assert.ok(Math.abs(ha.jour - hb.jour) < 0.5, `même date des deux côtés (${ha.jour} / ${hb.jour})`);
    assert.equal(hb.villes, ha.villes, 'même carte des deux côtés');
    assert.equal(hb.puissances, ha.puissances, 'mêmes puissances des deux côtés');
    assert.equal(hb.camp, 'ang', 'l\'invité tient l\'Angleterre');
    assert.ok(hum.hum.includes('ang') && !hum.ia.includes('ang'), 'l\'Angleterre n\'est plus jouée par l\'IA');
    assert.ok(ordre, 'une armée anglaise à terre à commander');
    assert.ok(recu, 'l\'ordre de l\'invité arrive chez l\'hôte');
    assert.deepEqual([...A.errs, ...B.errs], [], 'aucune erreur JavaScript');
    console.log('OK · partie à deux sur la carte du monde en 1607 : invité anglais prêt, 32 jours synchronisés, ordre reçu par l\'hôte');
  } finally {
    for (const p of [A, B]) if (p) await p.evaluate(() => { try { localStorage.clear(); } catch (e) {} }).catch(() => {});
    await br.close(); srv.close();
  }
}
main().catch(e => { console.error('ÉCHEC', e && e.message || e); process.exit(1); });
