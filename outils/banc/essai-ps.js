// Essais de la mécanique Pike & Shot (bloc src/bataille/031-pike-shot-mecanique.part) : petites batailles placées à la main,
// jouées en accéléré, avec des vérifications chiffrées (salves, fumée, hérisson, boulet, mitraille, forêt, caracole, dragons,
// retranchement, et une bataille antique pour vérifier qu'elle n'a pas changé).
//
//   CONTROLE_LIB=/home/claude/lib node outils/banc/essai-ps.js            tous les essais
//   CONTROLE_LIB=/home/claude/lib node outils/banc/essai-ps.js herisson   seulement ceux dont le nom contient « herisson »
//
// Chaque essai ouvre bataille.html avec deux petites armées (#c=…), coupe l'IA, pose les régiments, donne les ordres
// puis avance la simulation par pas de 0,1 s via window.__ev (injecté avant le bloc BOUCLE, comme outils/banc/banc.js).
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), BOUCLE = '/* ================= BOUCLE';
const TER = JSON.parse(fs.readFileSync(path.join(__dirname, 'terrains.json'), 'utf8'));
const FILTRE = process.argv.slice(2).map(s => s.toLowerCase());
const LIB = process.env.CONTROLE_LIB;
function libFile(u) { if (!LIB) return null; const dirs = fs.readdirSync(LIB), find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg)); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f; return null; }
function serveur() { const srv = http.createServer((q, r) => { let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f); if (p === '/bataille.html') { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); corps = Buffer.from(t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }); r.end(corps); });
  return new Promise(ok => srv.listen(0, () => ok(srv))); }
const liste = l => l.map((t, i) => ({ t, men: 1e6, label: t + ' ' + (i + 1) }));
const charge = (p, e) => ({ v: 1, st: { day: 1 }, b: { title: 'Essai Pike & Shot', desc: 'Essai.', enemy: 'x', terrain: TER['Pô'].t.ter, p: liste(p), e: liste(e), pk: ['car', 'rom'] }, t: TER['Pô'].t });

// ---- outils dans la page : H.reg(side,i) = carrés du régiment i ; H.place(reg,x,y,ang) ; H.run(s) ; H.men(reg) ; H.mor(reg)
const OUTILS = `(()=>{const ev=window.__ev,U=()=>ev('units'),R=ev('window.__carres');
  const regs=s=>{const m=new Map();for(const u of U()){if(u.side!==s)continue;const id=u.reg!=null?u.reg:u.id;if(!m.has(id))m.set(id,R.regOf(u))}return [...m.values()]};
  const H={ev,U,regs,reg:(s,i)=>regs(s)[i],G:ev('G'),T:ev('T'),ps:window.__ps,step:ev('(dt)=>step(dt)'),
    place(g,x,y,a){const h=g[0],c=Math.cos(a),s=Math.sin(a);const ox=h.x,oy=h.y,ha=h.ang;
      for(const v of g){const rx=v.x-ox,ry=v.y-oy,ca=Math.cos(a-ha),sa=Math.sin(a-ha);v.x=x+rx*ca-ry*sa;v.y=y+rx*sa+ry*ca;v.ang=a;v.order=null;v.res=false;v._st='hold';v.dirty=true;v.v=0}},
    run(sec,f){for(let t=0;t<sec;t+=.1){H.step(.1);if(f)f(t)}},
    men:g=>g.reduce((a,v)=>a+(v.dead&&!v.fled?0:v.men),0),men0:g=>g.reduce((a,v)=>a+v.T.men,0),
    mor:g=>{const L=g.filter(v=>!v.dead);return L.length?L.reduce((a,v)=>a+Math.max(0,v.morale)/v.T.morale,0)/L.length:0},
    rout:g=>g.filter(v=>v.routing||v.fled).length,
    attack(g,t,run){for(let i=0;i<g.length;i++){const v=g[i];v._st=null;v.order={type:'attack',target:t[i%t.length],run:!!run}}}};
  // IA coupée : les deux camps n'obéissent qu'aux ordres de l'essai
  if(!window.__iaB._t0)window.__iaB._t0=window.__iaB.tick;window.__iaB.tick=()=>true;ev('window.__ai0=window.__ai0||ai;ai=()=>{}'); /* doctrines Pike & Shot (033) coupées aussi */H.iaOn=()=>{window.__iaB.tick=window.__iaB._t0;ev('ai=window.__ai0')};ev('begin()');ev('paused=true');
  const c=ev('({x:1700*G,y:1000*G})');H.cx=c.x;H.cy=c.y;return H})()`;

const ESSAIS = [
  { nom: 'salve-contre-piquiers', p: ['mousquet'], e: ['piquiers'], run: `
    const m=H.reg(0,0),p=H.reg(1,0);H.place(m,H.cx,H.cy+50,-Math.PI/2);H.place(p,H.cx,H.cy-50,Math.PI/2);
    H.ps.setFire(m,'salve');const n0=H.men(p);let tirs=0,maxS=0,minM=1;H.run(30,()=>{tirs=Math.max(tirs,m.filter(v=>v._psT!=null).length);maxS=Math.max(maxS,H.ps.SMOKE.length);for(const v of p)minM=Math.min(minM,v.morale/v.T.morale)});
    return {pertesCible:1-H.men(p)/n0,moralCible:H.mor(p),moralMinCarre:minM,deroute:H.rout(p),carresTireurs:tirs,nuages:maxS,fumeeSurCible:Math.max(...p.map(v=>v.smokeK||0)),vent:Math.hypot(H.ps.WIND.x,H.ps.WIND.y)}`,
    ok: r => r.pertesCible > .04 && r.nuages > 0 && r.carresTireurs >= 3 && r.carresTireurs <= 6 },
  { nom: 'roul-contre-piquiers', p: ['mousquet'], e: ['piquiers'], run: `
    const m=H.reg(0,0),p=H.reg(1,0);H.place(m,H.cx,H.cy+50,-Math.PI/2);H.place(p,H.cx,H.cy-50,Math.PI/2);
    H.ps.setFire(m,'roul');const n0=H.men(p);let minM=1;H.run(30,()=>{for(const v of p)minM=Math.min(minM,v.morale/v.T.morale)});return {pertesCible:1-H.men(p)/n0,moralCible:H.mor(p),moralMinCarre:minM,deroute:H.rout(p)}`,
    ok: r => r.pertesCible > .04 },
  // effectifs historiques : une compagnie de garnison = 240 hommes en dix carrés, milice 120, compagnie franche 120 en trois carrés ;
  // sous le même feu, la compagnie de garnison perd la même part de ses hommes qu'un régiment (à un tiers près)
  { nom: 'compagnies-de-garnison', p: ['mousquet', 'mousquet'], e: ['cgarn', 'mousquet', 'milice', 'cfranche'], run: `
    const a=H.reg(0,0),b=H.reg(0,1),g=H.reg(1,0),t=H.reg(1,1),mi=H.reg(1,2),cf=H.reg(1,3);
    const tailles=[g,mi,cf,t].map(r=>[r.length,Math.round(H.men0(r))]);
    H.place(a,H.cx-300,H.cy+50,-Math.PI/2);H.place(g,H.cx-300,H.cy-50,Math.PI/2);H.place(b,H.cx+300,H.cy+50,-Math.PI/2);H.place(t,H.cx+300,H.cy-50,Math.PI/2);
    H.place(mi,H.cx-900,H.cy-400,Math.PI/2);H.place(cf,H.cx+900,H.cy-400,Math.PI/2);
    for(const r of [g,t])H.ps.setFire(r,'hold');H.ps.setFire(a,'roul');H.ps.setFire(b,'roul');
    const ng=H.men(g),nt=H.men(t);H.run(30);
    return {tailles,pertesCompagnie:1-H.men(g)/ng,pertesRegiment:1-H.men(t)/nt,debout:g.filter(v=>!v.dead).length}`,
    ok: r => JSON.stringify(r.tailles) === '[[10,240],[10,120],[3,120],[10,1200]]' && r.pertesCompagnie > r.pertesRegiment * .67 && r.pertesCompagnie < r.pertesRegiment * 1.5 },
  { nom: 'hold-ne-tire-pas', p: ['mousquet'], e: ['piquiers'], run: `
    const m=H.reg(0,0),p=H.reg(1,0);H.place(m,H.cx,H.cy+50,-Math.PI/2);H.place(p,H.cx,H.cy-50,Math.PI/2);
    H.ps.setFire(m,'hold');const n0=H.men(p);H.run(15);return {pertesCible:1-H.men(p)/n0,charge:m[0].load}`,
    ok: r => r.pertesCible === 0 && r.charge === 1 },
  { nom: 'herisson-contre-cuirassiers', p: ['piquiers', 'piquiers'], e: ['cuirass', 'cuirass'], run: `
    const a=H.reg(0,0),b=H.reg(0,1),ca=H.reg(1,0),cb=H.reg(1,1);
    H.place(a,H.cx-400,H.cy+60,-Math.PI/2);H.place(b,H.cx+400,H.cy+60,-Math.PI/2);H.place(ca,H.cx-400,H.cy-260,Math.PI/2);H.place(cb,H.cx+400,H.cy-260,Math.PI/2);
    H.ps.setHerisson(a,true);H.run(6);const h=a[0].herisson;
    const na=H.men(a),nb=H.men(b),nca=H.men(ca),ncb=H.men(cb);for(const c of ca)c.ps=1;H.ps.setCaracole(ca,false);H.ps.setCaracole(cb,false);
    H.attack(ca,a,true);H.attack(cb,b,true);H.run(45);
    return {herisson:h,pertesHerisson:1-H.men(a)/na,pertesCavContreHerisson:1-H.men(ca)/nca,moralCavH:H.mor(ca),deroutesCavH:H.rout(ca),
      pertesPiquesSans:1-H.men(b)/nb,pertesCavContrePiques:1-H.men(cb)/ncb,moralCavP:H.mor(cb),deroutesCavP:H.rout(cb)}`,
    ok: r => r.herisson === 1 && r.pertesCavContreHerisson > r.pertesHerisson && r.pertesCavContrePiques > r.pertesPiquesSans * .8 },
  { nom: 'cuirassiers-contre-mousquetaires-temoin', p: ['mousquet'], e: ['cuirass'], run: `
    const a=H.reg(0,0),c=H.reg(1,0);H.place(a,H.cx,H.cy+60,-Math.PI/2);H.place(c,H.cx,H.cy-260,Math.PI/2);H.ps.setCaracole(c,false);
    const na=H.men(a),nc=H.men(c);H.attack(c,a,true);H.run(45);return {pertesMousquet:1-H.men(a)/na,pertesCav:1-H.men(c)/nc,deroutesMousquet:H.rout(a)}`,
    ok: r => r.pertesMousquet > 0 },
  { nom: 'boulet-contre-tercio', p: ['canlourd'], e: ['tercio'], run: `
    const k=H.reg(0,0),t=H.reg(1,0);H.place(k,H.cx,H.cy+300,-Math.PI/2);
    // le tercio de profil : ses carrés sont alignés sur la ligne de tir
    H.place(t,H.cx,H.cy-200,0);const n0=H.men(t);let maxHits=0,boulets=0;const seen=new Set();
    H.run(60,()=>{for(const p of H.ev('projs'))if(p.ball&&!seen.has(p)){seen.add(p);boulets++}for(const p of seen)maxHits=Math.max(maxHits,p.hits.length)});
    const types=[...new Set(t.map(v=>v.T.mixRole+':'+(v.T.pike?'piques':v.T.ranged?'mousquet':'?')))];
    return {pieces:k.length,carresTercio:t.length,types,boulets,maxCarresTouches:maxHits,pertesTercio:1-H.men(t)/n0}`,
    ok: r => r.pieces === 3 && r.carresTercio === 10 && r.maxCarresTouches >= 2 && r.boulets >= 3 },
  { nom: 'mitraille-et-herisson', p: ['canleg'], e: ['tercio'], run: `
    const k=H.reg(0,0),t=H.reg(1,0);H.place(k,H.cx,H.cy+80,-Math.PI/2);H.place(t,H.cx,H.cy-60,Math.PI/2);H.ps.setHerisson(t,true);
    const n0=H.men(t);let can=0;const seen=new Set();H.run(30,()=>{for(const p of H.ev('projs'))if(p.can&&!seen.has(p)){seen.add(p);can++}});
    return {pieces:k.length,mitrailles:can,carresTouchesMax:Math.max(0,...[...seen].map(p=>p.hits.length)),pertesTercio:1-H.men(t)/n0,herisson:t[0].herisson}`,
    ok: r => r.pieces === 4 && r.mitrailles >= 3 && r.pertesTercio > .03 },
  { nom: 'foret-guerriers', p: ['mousquet', 'mousquet'], e: ['guerriers', 'guerriers'], run: `
    const F=H.ev('FORESTSg').filter(f=>f.r>45*H.G).sort((a,b)=>Math.hypot(a.x-H.cx,a.y-H.cy)-Math.hypot(b.x-H.cx,b.y-H.cy))[0];
    const m1=H.reg(0,0),m2=H.reg(0,1),g1=H.reg(1,0),g2=H.reg(1,1);
    // g1 dans le bois, g2 en plaine, chacun à 80 m de mousquetaires
    H.place(g1,F.x,F.y,Math.PI/2);H.place(m1,F.x,F.y+80,-Math.PI/2);
    let ox=F.x+700,oy=F.y;const inF=H.ev('inForest');while(g2.some(v=>inF({x:ox,y:oy})))ox+=200;H.place(g2,ox,oy,Math.PI/2);H.place(m2,ox,oy+80,-Math.PI/2);
    const dans=g1.filter(v=>inF(v)).length,n1=H.men(g1),n2=H.men(g2);H.run(30);
    return {carresEnForet:dans,pertesForet:1-H.men(g1)/n1,pertesPlaine:1-H.men(g2)/n2}`,
    ok: r => r.carresEnForet >= 6 && r.pertesForet < r.pertesPlaine },
  { nom: 'caracole-reitres', p: ['mousquet'], e: ['reitres'], run: `
    const a=H.reg(0,0),c=H.reg(1,0);H.place(a,H.cx,H.cy+60,-Math.PI/2);H.place(c,H.cx,H.cy-200,Math.PI/2);H.ps.setFire(a,'hold');
    const etats=new Set(),na=H.men(a);let tirs=0,last=new Map();H.attack(c,a,false);
    H.run(60,()=>{for(const v of c){etats.add(v.carac);if(v._psT!=null&&last.get(v)!==v._psT){last.set(v,v._psT);tirs++}}});
    return {etats:[...etats],tirsPistolet:tirs,pertesMousquet:1-H.men(a)/na,contacts:c.some(v=>v.contacts.length)}`,
    ok: r => ['approche', 'tir', 'retour'].every(s => r.etats.includes(s)) && r.tirsPistolet > 5 && r.pertesMousquet > 0 },
  { nom: 'dragons-pied-a-terre', p: ['dragons'], e: ['piquiers'], run: `
    const d=H.reg(0,0),p=H.reg(1,0);H.place(d,H.cx,H.cy+400,-Math.PI/2);H.place(p,H.cx,H.cy-60,Math.PI/2);
    const n0=H.men(p);H.attack(d,p,false);let montesTir=0,pied=0,tirs=0;const last=new Map();
    H.run(40,()=>{for(const v of d){if(v.mounted===false)pied++;if(v._psT!=null&&last.get(v)!==v._psT){last.set(v,v._psT);tirs++;if(v.mounted)montesTir++}}});
    return {montes:d.filter(v=>v.mounted).length,piedATerre:pied>0,tirs,tirsACheval:montesTir,pertesPiques:1-H.men(p)/n0}`,
    ok: r => r.piedATerre && r.tirs > 0 && r.tirsACheval === 0 },
  { nom: 'retranchement', p: ['mousquet', 'mousquet'], e: ['mousquet', 'mousquet'], run: `
    const a=H.reg(0,0),b=H.reg(0,1),ea=H.reg(1,0),eb=H.reg(1,1);
    H.place(a,H.cx-400,H.cy+60,-Math.PI/2);H.place(b,H.cx+400,H.cy+60,-Math.PI/2);H.place(ea,H.cx-400,H.cy-500,Math.PI/2);H.place(eb,H.cx+400,H.cy-500,Math.PI/2);
    H.ps.entrench(a);H.run(45);const forts=H.ps.FORTS.length,b0=Math.min(...H.ps.FORTS.map(f=>f.b)),abri=a.filter(v=>v.fort).length;
    // les ennemis s'approchent à 90 m et tirent sur chacun
    for(const [g,y] of [[ea,H.cy-30],[eb,H.cy-30]]){const x=g===ea?H.cx-400:H.cx+400;H.place(g,x,y,Math.PI/2)}
    H.ps.setFire(a,'hold');H.ps.setFire(b,'hold');const na=H.men(a),nb=H.men(b);H.run(30);
    return {forts,avancement:b0,carresAbrites:abri,pertesAbrite:1-H.men(a)/na,pertesDecouvert:1-H.men(b)/nb}`,
    ok: r => r.forts >= 5 && r.avancement === 1 && r.carresAbrites >= 5 && r.pertesAbrite < r.pertesDecouvert * .8 },
  { nom: 'antique-frondeurs-inchanges', p: ['sling'], e: ['legion'], run: `
    const s=H.reg(0,0),l=H.reg(1,0);H.place(s,H.cx,H.cy+80,-Math.PI/2);H.place(l,H.cx,H.cy-60,Math.PI/2);const n0=H.men(l);let gun=0,pr=0;
    H.run(20,()=>{for(const p of H.ev('projs')){pr++;if(p.gun)gun++}});return {pertesLegion:1-H.men(l)/n0,projectiles:pr,armesAFeu:gun,fumee:H.ps.SMOKE.length}`,
    ok: r => r.pertesLegion > 0 && r.armesAFeu === 0 && r.fumee === 0 },
  { nom: 'deploiement-campagne', p: ['mousquet', 'piquiers', 'tercio', 'canleg', 'canlourd', 'cuirass', 'reitres', 'dragons', 'enfants', 'guerriers'], e: ['tercio', 'mousquet', 'canleg', 'chevleg', 'tireurs'], run: `
    const L=H.regs(0),inf=L.filter(g=>g[0].T.kind==='inf'),art=L.filter(g=>g[0].T.kind==='art'),cav=L.filter(g=>g[0].T.kind==='cav');
    const cx=g=>g.reduce((a,v)=>a+v.x,0)/g.length,cy=g=>g.reduce((a,v)=>a+v.y,0)/g.length,ix=inf.reduce((a,g)=>a+cx(g),0)/inf.length,iy=inf.reduce((a,g)=>a+cy(g),0)/inf.length;
    H.ev('paused=false');H.run(20);
    return {pieces:art.map(g=>g.length),artDevant:art.every(g=>cy(g)<iy),artAuCentre:art.every(g=>Math.abs(cx(g)-ix)<300*H.G),cavAuxAiles:cav.every(g=>Math.abs(cx(g)-ix)>200*H.G),fire:L[0][0].fire,cartes:document.querySelectorAll('.ui-uc').length}`,
    ok: r => r.artDevant && r.artAuCentre && r.cavAuxAiles && r.fire === 'roul' && r.pieces.join() === '4,3' },
  { nom: 'bataille-ia-complete', p: ['tercio', 'tercio', 'mousquet', 'mousquet', 'piquiers', 'canleg', 'canlourd', 'cuirass', 'reitres', 'dragons', 'enfants'],
    e: ['tercio', 'mousquet', 'mousquet', 'piquiers', 'arquebuse', 'canleg', 'chevleg', 'cuirass', 'guerriers', 'tireurs'], run: `
    H.iaOn();for(const u of H.U())u._st=null;const t0=performance.now(),m0=[0,1].map(s=>H.U().filter(u=>u.side===s).reduce((a,u)=>a+u.men,0));let T=0,bc=0;
    const kinds=new Set();for(const u of H.U())if(u.side===0)kinds.add(u.T.kind);
    while(T<300&&!H.ev('ended')){H.step(.1);T+=.1;bc-=.1;if(bc<=0){bc=.8;window.__iaB.tick(0)}}
    const m1=[0,1].map(s=>H.U().filter(u=>u.side===s&&!u.dead).reduce((a,u)=>a+u.men,0));
    return {duree:Math.round(T),fini:H.ev('ended'),pertes:[1-m1[0]/m0[0],1-m1[1]/m0[1]],ms:Math.round(performance.now()-t0),nuagesFin:H.ps.SMOKE.length}`,
    ok: r => r.pertes[0] > 0 && r.pertes[1] > 0 },
];

(async () => {
  const srv = await serveur(), base = `http://localhost:${srv.address().port}/`, br = await chromium.launch();
  const ctx = await br.newContext({ viewport: { width: 1100, height: 700 } });
  await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const u = rt.request().url(), f = libFile(u); if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' }); if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' }); return LIB ? rt.abort() : rt.continue(); });
  let bons = 0, n = 0;
  for (const E of ESSAIS) { if (FILTRE.length && !FILTRE.some(f => E.nom.includes(f))) continue; n++;
    const p = await ctx.newPage(), errs = []; p.on('pageerror', e => errs.push(String(e.message).slice(0, 200)));
    p.on('console', m => { if (m.type() === 'warning' && /Pike|Shot/.test(m.text())) errs.push(m.text().slice(0, 200)); });
    let r;
    try { await p.addInitScript(() => { let x = 12345; Math.random = () => { x = (x * 9301 + 49297) % 233280; return x / 233280; }; });
      await p.goto(base + 'bataille.html?banc=1#c=' + encodeURIComponent(JSON.stringify(charge(E.p, E.e))), { waitUntil: 'load' });
      await p.waitForFunction(() => window.__bellum && window.__bellum.units && window.__bellum.units.length > 0 && typeof window.__ev === 'function', null, { timeout: 120000 });
      await p.waitForTimeout(800);
      r = await p.evaluate(`(()=>{const H=${OUTILS};${E.run}})()`);
      await p.waitForTimeout(300);
    } catch (e) { r = { echec: String(e.message || e).slice(0, 300) }; }
    const ok = !r.echec && !errs.length && E.ok(r); if (ok) bons++;
    console.log(`${ok ? 'OK  ' : 'ÉCHEC'} ${E.nom}  ${JSON.stringify(r, (k, v) => typeof v === 'number' ? Math.round(v * 1000) / 1000 : v)}${errs.length ? '\n      erreurs : ' + [...new Set(errs)].join(' | ') : ''}`);
    await p.close().catch(() => {}); }
  console.log(`\n${bons}/${n} essais réussis.`);
  await br.close(); srv.close(); process.exit(bons === n ? 0 : 1);
})().catch(e => { console.error(e); process.exit(1); });
