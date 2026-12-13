'use strict';
// Effectifs historiques de 1607 (bloc 168, src/bataille/024).
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/effectifs1607.js
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js ; EFF_ANS=0 saute les deux années jouées)
//
//   1. Les régiments : ligne 1 200 hommes, tercio 1 500, cavalerie 500 à 600, compagnies de 240 et de 120,
//      et la même table dans bataille.html.
//   2. Le départ : effectifs totaux de chaque puissance dans l'ordre de grandeur de l'époque, armées de
//      campagne de 30 000 hommes au plus, garnisons en compagnies, détachements d'outre-mer en compagnies franches.
//   3. Une compagnie de garnison ne passe pas dans une armée de campagne.
//   4. Une ancienne partie (régiments de 2 400, garnisons en régiments) est convertie une seule fois.
//   5. Deux ans sans joueur : l'ordinateur ne lève que des régiments de 1607, les garnisons restent des compagnies,
//      aucune puissance ne dépasse deux fois et demie ses effectifs de départ
//      (plafond des armées de l'ordinateur, EFF_PLAFOND).
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), assert = require('node:assert/strict');
const DEPOT = path.resolve(__dirname, '..', '..'), BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB;
const ANS = process.env.EFF_ANS == null ? 2 : +process.env.EFF_ANS;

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
    if (/^\/(index|bataille)\.html$/.test(p)) { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); corps = Buffer.from(i < 0 ? t : t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(corps);
  });
  return new Promise(ok => srv.listen(0, () => ok(srv)));
}
// fourchettes d'effectifs totaux au printemps 1607 (hommes, garnisons comprises)
const TOTAUX = { esp: [80000, 160000], fra: [15000, 50000], hol: [20000, 60000], ang: [10000, 35000], por: [8000, 30000], sue: [8000, 25000], dan: [8000, 25000] };
const TAILLES = { mousquet: 1200, piquiers: 1200, arquebuse: 1200, tercio: 1500, enfants: 600, cuirass: 500, reitres: 500, chevleg: 600, dragons: 600,
  canleg: 48, canlourd: 64, guerriers: 600, tireurs: 600, cgarn: 240, cpresidio: 240, milice: 120, cfranche: 120 };
// types hors 1607 présents dans les armées, garnisons faites d'autre chose que des compagnies, plus grosse armée de campagne
const ETAT = `JSON.stringify((()=>{const anti={},garMal=[],bil=__eff.effBilan();let gros=0,grosN='';
  for(const a of S.armies){if(a.dead)continue;for(const u of a.units)if(!psIs(u.t))anti[a.side+':'+u.t]=(anti[a.side+':'+u.t]||0)+1;
    const m=a.units.reduce((s,u)=>s+u.men,0);
    if(a.g&&!__eff.effNat(a.side)){if(a.units.some(u=>!UT[u.t].gar)||m>1600)garMal.push(a.name+' '+a.units.map(u=>u.t).join(','))}
    if(a.g&&__eff.effNat(a.side)&&a.units.some(u=>UT[u.t].gar))garMal.push(a.name+' (nation) '+a.units.map(u=>u.t).join(','));
    if(!a.g&&m>gros){gros=m;grosN=a.side+' '+a.name+' '+a.units.length+' rég.'}}
  const P={};for(const k of sidesList()){const r=income(k);P[k]=Object.assign({or:Math.round(S.gold[k]),revenu:r.inc,solde:r.up},bil[k]||{})}
  return {jour:Math.floor(S.day),P,anti,garMal:garMal.slice(0,8),gros:Math.round(gros),grosN}})())`;

async function main() {
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`;
  const br = await chromium.launch(), ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => {
    const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' });
    if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' });
    return rt.abort();
  });
  const p = await ctx.newPage(), errs = [];
  p.on('pageerror', e => errs.push(String(e.message).slice(0, 300)));
  const ev = c => p.evaluate(c => window.__ev(c), c);

  // ---------- 1. tailles en bataille (page à part) puis en campagne
  await p.goto(base + 'bataille.html');
  await p.waitForFunction(() => typeof window.__ev === 'function', null, { timeout: 120000 });
  const TB = JSON.parse(await ev(`JSON.stringify(Object.fromEntries(${JSON.stringify(Object.keys(TAILLES))}.map(k=>[k,T[k]&&T[k].men])))`));
  assert.deepEqual(TB, TAILLES, 'bataille.html : effectifs des types de 1607');
  assert.equal(await ev('T.legion.men'), 2560, 'bataille.html : les types antiques gardent leur échelle');

  await p.goto(base + 'index.html');
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 180000 });
  await p.click('#chgNew'); await p.click('#stPeo [data-peo=fra]'); await p.click('#stGo');
  await p.waitForFunction(() => window.__ev && document.getElementById('mGo'), null, { timeout: 120000 });
  await p.click('#mGo'); await ev('S.paused=true;true');
  const TC = JSON.parse(await ev(`JSON.stringify(Object.fromEntries(${JSON.stringify(Object.keys(TAILLES))}.map(k=>[k,UT[k]&&UT[k].men])))`));
  assert.deepEqual(TC, TAILLES, 'campagne : effectifs des types de 1607');
  assert.equal(await ev('UT.legion.men'), 2560, 'campagne : les types antiques gardent leur échelle');

  // ---------- 2. le départ
  const d0 = JSON.parse(await ev(ETAT));
  for (const k in TOTAUX) { const t = d0.P[k].total; assert.ok(t >= TOTAUX[k][0] && t <= TOTAUX[k][1], `${k} : ${t} hommes au départ, attendu entre ${TOTAUX[k][0]} et ${TOTAUX[k][1]}`); }
  assert.ok(d0.gros >= 10000 && d0.gros <= 30000, `plus grosse armée de campagne : ${d0.gros} hommes (${d0.grosN})`);
  assert.deepEqual(d0.anti, {}, 'aucun régiment antique au départ');
  assert.deepEqual(d0.garMal, [], 'garnisons en compagnies (nations : guerriers)');
  const outre = JSON.parse(await ev(`JSON.stringify(['Champlain','John Smith','Pedro de Ibarra'].map(n=>{const a=S.armies.find(x=>x.name===n);return a&&[a.units.map(u=>u.t).join(','),a.units.reduce((s,u)=>s+u.men,0)]}))`));
  assert.deepEqual(outre, [['cfranche', 120], ['cfranche', 120], ['cfranche,cfranche', 240]], 'détachements d\'outre-mer en compagnies franches');

  // ---------- 3. une compagnie de garnison reste dans ses murs ; un régiment peut y entrer
  const mv = JSON.parse(await ev(`JSON.stringify((()=>{const c=S.armies.find(a=>a.side==='fra'&&!a.g&&a.name==='Sully'),g=S.armies.find(a=>a.g&&a.side==='fra'&&a.at===c.at);
    const n0=g.units.length,sorti=moveUnit(g,c,g.units[0]),u=c.units[0],entre=moveUnit(c,g,u),retour=moveUnit(g,c,u);return [sorti,entre,retour,g.units.length-n0]})())`));
  assert.deepEqual(mv, [false, true, true, 0], 'compagnie de garnison retenue, régiment libre d\'entrer et de sortir');
  // le bouton « Fusionner » verse la garnison dans l'armée sans passer par moveUnit : les compagnies rentrent dans leurs murs
  const fus = JSON.parse(await ev(`JSON.stringify((()=>{const c=S.armies.find(a=>a.name==='Sully'),g=S.armies.find(a=>a.g&&a.side==='fra'&&a.at===c.at),n=g.units.length,r=c.units.length;
    c.units.push(...g.units);S.armies=S.armies.filter(x=>x!==g);const k=__eff.effRentre(),g2=S.armies.find(a=>a.g&&a.side==='fra'&&a.at===c.at);
    return [k===n,g2&&g2.units.length===n,c.units.length===r]})())`));
  assert.deepEqual(fus, [true, true, true], 'garnison fusionnée par l\'interface : les compagnies rentrent en ville');

  // ---------- 4. une ancienne partie : régiments de 2 400, garnison en régiments et milice à demi-effectif
  const mig = JSON.parse(await ev(`JSON.stringify((()=>{const c=S.armies.find(a=>a.name==='Lesdiguières'),g=S.armies.find(a=>a.g&&a.side==='esp'&&N[a.at].id==='madrid'),h=S.armies.find(a=>a.g&&__eff.effNat(a.side));
    const avant=c.units.map(u=>u.men),ind=h.units.map(u=>u.men),pop0=popGet(N[NI.paris]);
    for(const u of c.units)u.men*=4/__eff.EFF_1607[u.t]||1;                       // 1 200 → 2 400, canons inchangés
    for(const u of h.units)u.men*=2;S.pop.paris=pop0*2;
    g.units=[{t:'tercio',men:3000},{t:'mousquet',men:1200},{t:'mousquet',men:1200,gm:1,_mil:1},{t:'tercio',men:750,gm:1,_mil:1}];
    S.eff17=0;const n=__eff.effMigre(),n2=__eff.effMigre();
    return {n:n>0,n2,camp:c.units.every((u,i)=>Math.abs(u.men-avant[i])<1),ind:h.units.every((u,i)=>Math.abs(u.men-ind[i])<1),
      gar:g.units.map(u=>u.t+' '+Math.round(u.men)),pop:Math.abs(popGet(N[NI.paris])-pop0)<1}})())`));
  assert.deepEqual(mig, { n: true, n2: 0, camp: true, ind: true, gar: ['cpresidio 240', 'cpresidio 120', 'milice 120', 'milice 60'], pop: true }, 'conversion d\'une ancienne partie, une seule fois');

  const ligne = E => Object.entries(E.P).map(([k, v]) => `${k} ${v.total} h (${v.campagne} en campagne, ${v.reg} rég., ${v.cie} cies), solde ${v.solde}/${v.revenu}, or ${v.or}`).join('\n  ');
  console.log(`Départ, jour ${d0.jour} :\n  ${ligne(d0)}\n  plus grosse armée : ${d0.gros} h (${d0.grosN})`);
  // ---------- 5. deux ans sans joueur
  let fin = null;
  if (ANS > 0) {
    for (let q = 0; q < ANS * 4; q++) await ev(`(()=>{for(let i=0;i<364;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){}
      const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}return true})()`);
    fin = JSON.parse(await ev(ETAT));
    console.log(`Après ${ANS} ans, jour ${fin.jour} :\n  ${ligne(fin)}\n  plus grosse armée : ${fin.gros} h (${fin.grosN})`);
    assert.deepEqual(fin.anti, {}, `aucun régiment antique après ${ANS} ans`);
    assert.deepEqual(fin.garMal, [], `garnisons toujours en compagnies après ${ANS} ans`);
    assert.ok(fin.gros <= 45000, `plus grosse armée de campagne après ${ANS} ans : ${fin.gros} hommes (${fin.grosN})`);
    for (const k in TOTAUX) if (fin.P[k] && fin.P[k].total) assert.ok(fin.P[k].total <= 2.5 * Math.max(d0.P[k].total, TOTAUX[k][0]), `${k} : ${fin.P[k].total} hommes après ${ANS} ans (départ ${d0.P[k].total})`);
  }
  assert.deepEqual(errs, [], 'aucune erreur JavaScript dans la page');
  console.log('OK · régiments de 1 200 hommes, compagnies de garnison, effectifs de départ historiques, ancienne partie convertie, régiments de 1607 seulement');
  await br.close(); srv.close();
}
main().catch(e => { console.error('ÉCHEC', e && e.message || e); process.exit(1); });
