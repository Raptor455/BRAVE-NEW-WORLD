'use strict';
// Un seul système d'établissements (ticket #15, bloc 160) : contrôle en jeu, dans un navigateur.
//
//   NODE_PATH=outils/controle/node_modules node outils/controle/etablissements.js
//   (hors ligne : CONTROLE_LIB=<dossier>, comme pour controle.js)
//
// Complète communautes.js (règles du bloc 160 isolées dans un contexte node).
//   1. Reprise d'une ancienne sauvegarde : fixtures/sauvegarde-communautes-v233.json a été enregistrée par la version de main
//      du 12 décembre 2026 (7f5170f), France 1607, jour 120, quatre communautés du bloc 148 autour de Port-Royal (une fortifiée,
//      une en disette). Elle est reprise par « Continuer la campagne » : les quatre deviennent des villages, avec leurs habitants,
//      leur grenier et leur fort ; une seconde sauvegarde puis reprise ne crée aucun doublon.
//   2. Une seule liste dans Outre-mer (registre des établissements) et fiche du village avec son grenier.
//   3. Règles en jeu : secours payé, guerre et refuge près d'un fort, palissade, poste fondé par une armée,
//      convoi de secours de la Compagnie de l'Atlantique servi aux greniers des villages.
//   4. Quatre-vingt-dix jours de campagne sans erreur, villages de l'ordinateur compris.
//   5. Partie à deux : l'invité voit les villages repris, fonde un poste et le ravitaille ; l'hôte reçoit tout.
// Captures : outils/controle/rapport/etablissements-*.png

const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path'), assert = require('node:assert/strict');
const DEPOT = path.resolve(__dirname, '..', '..'), RAPPORT = path.join(__dirname, 'rapport');
const BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB;
const ANCIENNE = fs.readFileSync(path.join(__dirname, 'fixtures', 'sauvegarde-communautes-v233.json'), 'utf8');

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
// habitants, grenier, disette et fort des quatre anciennes communautés, dans l'ordre de leur numéro
const ETAT = `JSON.stringify({anciennes:S.communautes===undefined?null:S.communautes,or:Math.round(S.gold.fra),jour:Math.floor(S.day),forts:coForts().map(f=>({k:f.k,side:f.side})),
  villages:S.colo.v.filter(r=>/^Établissement /.test(r.n)).sort((a,b)=>a.n.localeCompare(b.n)).map(r=>({n:r.n,pop:Math.round(r.pop),grain:r.grain,famine:!!r.famine,k:r.k,
    nation:r.nation,anc:r.anc,jour:r.d,maitre:etOwner(r),carte:!!coVilOf(r)&&nearestVillage(r.x,r.y,1)===coVilOf(r),fort:!!etFort(r)})),total:S.colo.v.length})`;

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
  const p = await ctx.newPage(); p.errs = [];
  p.on('pageerror', e => p.errs.push(String(e.message).slice(0, 300)));
  p.ev = c => p.evaluate(c => window.__ev(c), c);
  const etat = async () => JSON.parse(await p.ev(ETAT));
  const reprendre = async () => {
    await p.reload();
    await p.waitForSelector('#chgCont', { state: 'visible', timeout: 120000 });
    await p.click('#chgCont');
    await p.waitForFunction(() => !document.getElementById('chg') && window.__ev, null, { timeout: 60000 });
    await p.ev('S.paused=true;true');
  };

  // ---------- 1. reprise de l'ancienne sauvegarde
  const avant = JSON.parse(ANCIENNE);
  assert.equal(avant.communautes.length, 4, 'la sauvegarde ancienne contient quatre communautés');
  assert.equal((avant.colo.v || []).length, 0);
  await p.goto(base + 'index.html');
  await p.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 });
  await p.evaluate(t => localStorage.setItem('bnw.monde.v1', t), ANCIENNE);
  await reprendre();
  const repris = await etat();
  assert.equal(repris.anciennes, null, 'S.communautes a disparu de la partie reprise');
  assert.deepEqual(repris.villages.map(v => [v.n, v.pop, v.grain, v.famine]), avant.communautes.map(c => [c.name, c.pop, c.grain, !!c.famine]), 'noms, habitants, greniers et disette conservés');
  assert.ok(repris.villages.every(v => v.maitre === 'fra' && v.carte && v.nation === 'mik' && v.anc === 1 && v.jour === 0), 'villages français, posés sur la carte, sur les terres mi\'kmaq');
  assert.deepEqual(repris.villages.map(v => v.fort), [true, false, false, false], 'le fort de la première communauté est devenu un fort à palissade');
  assert.deepEqual(repris.forts, [{ k: 'palissade', side: 'fra' }]);
  assert.equal(repris.or, Math.round(avant.gold.fra), 'trésor inchangé');
  assert.equal(repris.jour, 120);
  await p.ev('save();true');
  await reprendre();
  const relu = await etat();
  assert.deepEqual(relu, repris, 'seconde reprise : même état, aucun doublon');
  console.log('OK · Ancienne sauvegarde reprise : 4 communautés devenues villages (' + repris.villages.map(v => v.pop).join(', ') + ' habitants), fort conservé, aucun doublon à la seconde reprise');

  // ---------- 2. une seule liste et la fiche du village
  const liste = await p.ev(`(()=>{registreColonial();const t=document.getElementById('mcard').innerText;return JSON.stringify({n:(t.match(/Établissement \\d/g)||[]).length,gerer:document.querySelectorAll('#mcard [data-site]').length,communaute:/communaut/i.test(t),grenier:/Grenier|Disette|Hiver/.test(t)})})()`).then(JSON.parse);
  assert.deepEqual(liste, { n: 4, gerer: 4, communaute: false, grenier: true }, 'registre : quatre lignes, quatre boutons Gérer');
  await p.waitForTimeout(400); await p.screenshot({ path: path.join(RAPPORT, 'etablissements-registre.png') });
  const fiche = await p.ev(`(()=>{document.querySelector('#mcard [data-site]').click();const t=document.getElementById('side').innerText;
    return JSON.stringify({modal:document.getElementById('modal').hidden,nom:/Établissement/.test(t),grenier:/Grenier \\d+ \\/ \\d+/.test(t),boutons:['etGrain','etGrow','etTalk'].every(id=>!!document.getElementById(id))})})()`).then(JSON.parse);
  assert.deepEqual(fiche, { modal: true, nom: true, grenier: true, boutons: true }, 'Gérer ouvre la fiche du village avec son grenier');
  await p.waitForTimeout(1500); await p.screenshot({ path: path.join(RAPPORT, 'etablissements-fiche.png') });
  console.log('OK · Une seule liste dans Outre-mer et fiche du village avec grenier');

  // ---------- 3. règles en jeu
  const regles = await p.ev(`(async()=>{const me=ME(),V=n=>S.colo.v.find(r=>r.n==='Établissement '+n),v1=V(1),v2=V(2),v3=V(3),v4=V(4),out={};
    const Q=N[NI.portroyal];await mdEnsure(Q.x-400,Q.y-400,Q.x+400,Q.y+400);
    // secours : la disette cesse
    const or0=S.gold[me],b3=etBudget(v3);out.disette=[v3.famine,coRate(v3)<=0,etReliefCost(v3)];
    out.secours=etRelief(v3);out.apres=[S.gold[me]-or0,v3.grain,v3.famine,etBudget(v3).shortage];
    // guerre avec les Mi'kmaq : le village gardé tient, son voisin à 40 km s'y réfugie, les autres se vident
    const st=S.fac.mik.st,pop=[v1,v2,v3,v4].map(r=>r.pop);S.fac.mik.st='guerre_'+me;
    out.guerre=[etWar(v1),!!etFort(v1),etRefuge(v2)===v1,etRefuge(v3)===null,coRate(v1)<=0,coRate(v2)<=-.06];
    etMonth();out.exode=[v1,v2,v3,v4].map((r,k)=>r.pop-pop[k]);
    out.gestes=[etRelief(v2),etInvite(v2),etPalissade(v2)];S.fac.mik.st=st;
    // paix : accueil et palissade
    const or1=S.gold[me],p2=v2.pop;out.accueil=[etInvite(v2),v2.pop-p2];const f=etPalissade(v2);out.palissade=[!!f,f&&f.k,!!etFort(v2),S.gold[me]-or1,!!etPalissade(v2)];
    // poste fondé par une armée
    const a=S.armies.find(a=>a.side===me&&!a.dead&&!a.g&&!a.ship&&a.units.length&&!ncArmy(a));a.inG=false;a.legs=[];a.at=null;
    let pt=null;for(const R of [130,170,200])for(let q=0;q<24&&!pt;q++){const x=Q.x+Math.cos(q/24*6.2832)*R,y=Q.y+Math.sin(q/24*6.2832)*R;a.x=x;a.y=y;if(!etFoundWhy(a))pt=[x,y]}
    const or2=S.gold[me],n0=S.colo.v.length,nv=etFound(a);out.poste=[!!nv,nv&&nv.pop,nv&&nv.k,S.colo.v.length-n0,S.gold[me]-or2,!!nv&&!!coVilOf(nv),etFoundWhy(a)!==''];
    a.x=Q.x;a.y=Q.y;a.at=Q.i;
    // convoi de secours de la Compagnie : les greniers des villages sont servis
    v1.grain=0;v2.grain=0;const A=N[NI.brest],d=atlDevis(A,Q,'secours',true,null);const c=atlEnvoyer(A,Q,'secours',true,null,d.or);
    out.convoi=[d.erreur||'',!!c];if(c){c.t=c.km;atlLivrer(c)}out.livre=[v1.grain,v2.grain,S.com.cv.includes(c)];
    return JSON.stringify(out)})()`).then(JSON.parse);
  assert.deepEqual(regles.disette.slice(0, 2), [true, true], 'la troisième est en disette à la reprise : plus personne ne vient');
  assert.equal(regles.secours, true);
  assert.deepEqual([regles.apres[0], regles.apres[2], regles.apres[3]], [-regles.disette[2], false, 0], 'secours payé, disette levée');
  assert.ok(regles.apres[1] > 0);
  assert.deepEqual(regles.guerre, [true, true, true, true, true, true], 'guerre : fort, refuge à 40 km, pas de refuge plus loin, croissance arrêtée');
  assert.equal(regles.exode[0], -regles.exode[1], 'les habitants chassés du voisin rejoignent le village gardé');
  assert.ok(regles.exode[1] <= -12 && regles.exode[2] <= -12 && regles.exode[3] <= -12, 'les villages sans fort se vident : ' + regles.exode);
  assert.deepEqual(regles.gestes, [false, false, null], 'aucun geste en temps de guerre');
  assert.deepEqual(regles.accueil, [true, 40]);
  assert.deepEqual(regles.palissade, [true, 'palissade', true, -260, false], 'accueil (80 or) et palissade (180 or) payés une fois');
  assert.deepEqual(regles.poste, [true, 60, 'ferme', 1, -120, true, true], 'poste de 60 habitants fondé par une armée pour 120 or');
  assert.deepEqual(regles.convoi, ['', true], 'affrètement Brest → Port-Royal');
  assert.ok(regles.livre[0] + regles.livre[1] === 48 && regles.livre[2] === false, 'convoi de secours servi aux greniers : ' + regles.livre);
  console.log('OK · Secours, guerre et refuge (' + regles.exode.join(', ') + '), accueil, palissade, poste fondé par une armée, convoi de secours (' + regles.livre.slice(0, 2).join(' et ') + ' unités sur 48)');

  // ---------- 4. quatre-vingt-dix jours, ordinateur compris
  const suite = await p.ev(`(async()=>{const err=[],d0=Math.floor(S.day);
    for(let i=0;i<90*4;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,200))}
      const m=document.getElementById('modal');if(m&&!m.hidden){try{closeModal()}catch(e){}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}
    S.paused=true;const L=etList(),ia=L.filter(r=>etOwner(r)!==ME());
    return JSON.stringify({jours:Math.floor(S.day)-d0,err:[...new Set(err)].slice(0,3),villages:L.length,ia:ia.length,greniers:L.filter(r=>r.grain!=null).length,
      faux:L.filter(r=>!isFinite(r.pop)||r.pop<1||r.grain!=null&&!(r.grain>=0)).length,disettes:L.filter(r=>r.famine).length,
      miens:L.filter(r=>etOwner(r)===ME()).map(r=>r.n+' '+Math.round(r.pop)+' h, grenier '+r.grain)})})()`).then(JSON.parse);
  assert.ok(suite.jours >= 89 && !suite.err.length && !p.errs.length, 'campagne sans erreur : ' + JSON.stringify({ suite, page: p.errs.slice(0, 3) }));
  assert.equal(suite.faux, 0, 'aucune population ni grenier incohérent');
  assert.equal(suite.greniers, suite.villages, 'chaque village a son grenier après trois bilans mensuels');
  await p.ev('save();true'); await reprendre();
  const fin = await etat();
  assert.equal(fin.anciennes, null); assert.equal(fin.villages.length, 4);
  console.log('OK · 90 jours sans erreur : ' + suite.villages + ' villages dont ' + suite.ia + ' à l\'ordinateur, ' + suite.disettes + ' en disette · ' + suite.miens.join(' ; '));

  // ---------- 5. partie à deux (connexion locale ?mplocal) : l'hôte reprend la sauvegarde ancienne, un invité joue l'Angleterre
  await p.close();
  const ouvrir = async () => { const q = await ctx.newPage(); q.errs = []; q.on('pageerror', e => q.errs.push(String(e.message).slice(0, 300)));
    q.ev = c => q.evaluate(c => window.__ev(c), c); await q.goto(base + 'index.html?mplocal'); await q.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 }); return q; };
  const A = await ouvrir();
  await A.evaluate(t => localStorage.setItem('bnw.monde.v1', t), ANCIENNE);
  await A.reload(); await A.waitForSelector('#chgCont', { state: 'visible', timeout: 120000 }); await A.click('#chgCont');
  await A.waitForFunction(() => !document.getElementById('chg') && window.__ev, null, { timeout: 60000 });
  await A.ev('S.paused=true;mpHost(false);1'); await A.waitForTimeout(2500);
  const code = await A.ev('MP.code');
  const B = await ouvrir();
  await B.waitForFunction(() => window.__ev, null, { timeout: 60000 });
  await B.ev(`(MP.nick='Anglais',mpJoin('${code}','ang'),1)`);
  await B.waitForFunction(() => window.__ev('MP.ready'), null, { timeout: 60000 }); await B.waitForTimeout(2000);
  const VUE = `JSON.stringify({jour:Math.floor(S.day),v:S.colo.v.map(r=>[r.n,etOwner(r),Math.round(r.pop),r.grain==null?null:Math.round(r.grain),!!coVilOf(r)]),forts:S.colo.f.length,anciennes:S.communautes!==undefined})`;
  const vue = async q => JSON.parse(await q.ev(VUE));
  const invite0 = await vue(B);
  assert.equal(await B.ev('MP.role+" "+ME()'), 'guest ang');
  assert.deepEqual(invite0.v.map(v => [v[0], v[1], v[2], v[4]]), avant.communautes.map(c => [c.name, 'fra', c.pop, true]), 'l\'invité voit les quatre villages repris par l\'hôte, posés sur sa carte');
  assert.equal(invite0.forts, 1); assert.equal(invite0.anciennes, false);
  // l'invité fonde un poste avec une armée anglaise
  const fonde = await B.ev(`(async()=>{const me=ME(),Q=N.filter(n=>!n.col&&ownerN(n.i)===me&&n.lon<-25)[0];await mdEnsure(Q.x-300,Q.y-300,Q.x+300,Q.y+300);
    const a=S.armies.find(a=>a.side===me&&!a.dead&&!a.g&&!a.ship&&a.units.length&&!ncArmy(a));a.inG=false;a.legs=[];a.at=null;
    let ok=null;for(const R of [40,60,90,130])for(let q=0;q<24&&!ok;q++){a.x=Q.x+Math.cos(q/24*6.2832)*R;a.y=Q.y+Math.sin(q/24*6.2832)*R;if(!etFoundWhy(a))ok=1}
    const or=S.gold[me],r=etFound(a);return JSON.stringify({n:r&&r.n,or:or-S.gold[me]})})()`).then(JSON.parse);
  assert.equal(fonde.or, 120, 'poste fondé chez l\'invité');
  await A.waitForTimeout(4000);
  const hote1 = await vue(A), poste = hote1.v.find(v => v[0] === fonde.n);
  assert.deepEqual(poste && [poste[1], poste[2], poste[4]], ['ang', 60, true], 'l\'hôte reçoit le poste de l\'invité et le pose sur sa carte');
  // l'hôte secourt un village et joue 35 jours : le bilan du mois passe chez l'invité
  assert.equal(await A.ev(`etRelief(S.colo.v.find(r=>r.n==='Établissement 3'))`), true);
  const d0 = await A.ev('try{closeModal()}catch(e){};S.paused=false;S.speed=10;S.day'); await A.bringToFront();
  // La cadence réelle varie selon le rendu logiciel des deux fenêtres.
  // Conserver les 35 jours de simulation et contrôler séparément une immobilisation.
  const depart=Date.now();
  for (let cible=5; cible<=35; cible+=5) {
    try {
      await A.waitForFunction(d => window.__ev('S.paused=false;S.day') >= d, d0+cible, { timeout: 120000, polling: 1000 });
    } catch (e) {
      console.error('Étape non atteinte',cible,'jours',await vue(A),await vue(B),A.errs,B.errs);
      throw e
    }
    console.log('Établissements en réseau · jour',cible,'en',Math.round((Date.now()-depart)/1000),'s')
  }
  await A.ev('S.paused=true'); await A.waitForTimeout(4000);
  const hote2 = await vue(A), invite2 = await vue(B);
  assert.deepEqual(invite2, hote2, 'hôte et invité ont les mêmes villages, les mêmes maîtres, les mêmes habitants et les mêmes greniers');
  assert.ok(hote2.v.every(v => v[3] != null && v[4]), 'tous les greniers tenus, tous les villages sur la carte : ' + JSON.stringify(hote2.v));
  // l'invité livre des vivres à son poste : l'hôte reçoit le grenier et la dépense
  const orAng = await A.ev('S.gold.ang');
  const secours = await B.ev(`(()=>{const r=S.colo.v.find(r=>r.n===${JSON.stringify(fonde.n)});r.grain=0;return JSON.stringify([etRelief(r),r.grain])})()`).then(JSON.parse);
  await A.waitForTimeout(4000);
  const recu = await A.ev(`JSON.stringify([S.colo.v.find(r=>r.n===${JSON.stringify(fonde.n)}).grain,S.gold.ang])`).then(JSON.parse);
  assert.equal(secours[0], true); assert.deepEqual(recu, [secours[1], orAng - 35], 'secours de l\'invité reçu par l\'hôte');
  assert.deepEqual([A.errs, B.errs], [[], []]);
  console.log('OK · Partie à deux : villages repris vus par l\'invité, poste fondé et secouru par l\'invité reçus par l\'hôte, ' + hote2.v.length + ' villages identiques après 35 jours');

  await br.close(); srv.close();
}
main().catch(e => { console.error('ÉCHEC', e.message || e); process.exit(1); });
