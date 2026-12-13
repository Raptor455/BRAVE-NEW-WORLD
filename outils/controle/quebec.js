// Partie témoin américaine « Québec 1608 » (bloc 167), pendant de milan.js. Le profil Playwright est jetable.
//   node outils/controle/controle.js seul=quebec
// 1. la partie se crée depuis l'écran de départ et donne la même mise en place que la sauvegarde figée ;
// 2. la sauvegarde figée repasse par le chargeur du jeu ;
// 3. depuis elle, les cinq pas se jouent jusqu'au printemps 1609 : village fondé, convoi livré avant les glaces,
//    traité avec les Innus, hiver passé sans disette.
// QUEBEC_FIGER=1 réécrit la sauvegarde figée (à ne faire que si la mise en place change exprès).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const FIXTURE = path.join(__dirname, 'fixtures', 'quebec-1608.json');
const GRAINE = 16080703;
module.exports = async function quebec(p, dir) {
  await p.click('#chgNew');
  await p.waitForSelector('#qcGo');
  await p.screenshot({ path: path.join(dir, 'quebec-menu.jpg'), quality: 90 });
  // Même tirage pour la création seulement. Rétablir Math.random même en cas d'erreur.
  await p.ev(`(()=>{
    const original=Math.random;let seed=${GRAINE};
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try { $('qcGo').click(); } finally { Math.random=original; }
  })()`);
  await p.waitForSelector('#mGo');
  await p.click('#mGo');
  const depart = await p.ev(`(()=>{
    const n=N[NI.quebec],a=qcChamplain(),L=nvTodoList();
    return {day:S.day,date:cal(Math.floor(S.day)),owner:ownerN(n.i),port:n.port,routes:ADJ[n.i].map(k=>{const e=EDGES[k];return N[e.a===n.i?e.b:e.a].id}),
      hommes:qcHommes(a),ici:a.at===n.i,navire:S.fleets.some(f=>f.side==='fra'&&f.at===n.i),connu:exKnown('fra',n.x,n.y),
      aval:exKnown('fra',...prj(-70.85,47.05)),todo:L[0]&&L[0].t,simple:S.simple,glaces:comIce(n),
      honfleur:atlDevis(N[NI.honfleur],n,'secours',false)}
  })()`);
  console.log(JSON.stringify(depart));
  assert.equal(depart.day, 482);
  assert.deepEqual([depart.date.dm, depart.date.mo, depart.date.year], [3, 6, 1608]);
  assert.equal(depart.owner, 'fra'); assert.ok(depart.port && depart.ici && depart.navire && depart.connu && depart.aval);
  assert.equal(depart.hommes, 28);
  assert.ok(depart.routes.includes('tadoussac'));
  assert.equal(depart.todo, 'Québec 1608 · 1/5 · Choisissez Champlain');
  assert.equal(depart.honfleur.erreur, '');
  await p.waitForTimeout(4000);
  await p.screenshot({ path: path.join(dir, 'quebec-depart.jpg'), quality: 90 });

  const save = await p.evaluate(() => localStorage.getItem('bnw.monde.v1'));
  if (process.env.QUEBEC_FIGER) fs.writeFileSync(FIXTURE, save);
  const reference = JSON.parse(fs.readFileSync(FIXTURE, 'utf8'));
  const summary = s => [s.bnw, s.peo, s.day, s.gold.fra, s.armies.length, s.temoin, s.colo.nd, s.colo.v.length,
    s.armies.filter(a => a.side === 'fra').map(a => [a.at, a.food, a.units.map(u => [u.t, u.men])])];
  assert.deepEqual(summary(JSON.parse(save)), summary(reference));
  // Repasser par le chargeur de campagne et la migration des anciennes sauvegardes.
  await p.evaluate(json => localStorage.setItem('bnw.monde.v1', json), JSON.stringify(reference));
  const restored = await p.ev('(()=>{S=load();fixOldSave();afterLoad();return JSON.stringify(S)})()');
  assert.deepEqual(summary(JSON.parse(restored)), summary(reference));
  assert.equal(await p.ev('ownerN(NI.quebec)'), 'fra');

  // ---- la partie, depuis la sauvegarde figée ; tirages fixés pour tout l'essai ----
  await p.ev(`(()=>{let seed=${GRAINE};Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    window.__qcJours=(n,stop)=>{const err=[];for(let i=0;i<n*4;i++){if(S.over||stop&&stop())break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.stack||e).slice(0,300))}
      if($('qcDon')&&!$('modal').hidden)$('qcDon').click();
      const m=$('modal');if(m&&!m.hidden){try{closeModal()}catch(e){m.hidden=true}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}
      return {err:[...new Set(err)].slice(0,3),day:Math.round(S.day),over:!!S.over}};
    window.__qcPas=()=>{const L=nvTodoList();return S.temoin.fin?'fin':L[0].t};true})()`);
  const pas = () => p.ev('__qcPas()');
  const jours = async (n, stop) => { const r = JSON.parse(await p.ev(`JSON.stringify(__qcJours(${n},${stop || 'null'}))`)); assert.deepEqual(r.err, []); assert.ok(!r.over); return r; };

  // 1. Champlain
  await p.ev('nvSelArmy(qcChamplain());true');
  assert.equal(await pas(), 'Québec 1608 · 2/5 · Fondez le premier village');
  // 2. premier village, côte de Beaupré
  await p.ev('(()=>{const a=qcChamplain(),[x,y]=prj(...QC_BEAUPRE);order(a,x,y,null);return a.legs.length})()');
  await jours(8, '()=>!qcChamplain().legs.length');
  const village = await p.ev(`(()=>{const a=qcChamplain(),or=S.gold.fra,why=etFoundWhy(a),r=etFound(a);
    return r&&{why,n:r.n,pop:r.pop,k:r.k,paye:or-S.gold.fra,km:Math.hypot(r.x-N[NI.quebec].x,r.y-N[NI.quebec].y),ville:N[coVilOf(r).t].id,b:etBudget(r),contact:contact('fra','inn'),day:S.day}})()`);
  console.log(JSON.stringify(village));
  assert.ok(village && village.pop === 60 && village.paye === 120 && village.ville === 'quebec' && village.contact);
  assert.equal(await pas(), 'Québec 1608 · 3/5 · Affrétez le premier convoi');
  await p.ev('etOpen(qcVillages()[0]);true');
  await p.waitForTimeout(3000);
  await p.screenshot({ path: path.join(dir, 'quebec-village.jpg'), quality: 90 });
  // 3. premier convoi, par la fenêtre de la Compagnie
  await p.ev('S.paused=true;atlConseil();true');
  await p.selectOption('#atlA', { label: 'Honfleur' });
  await p.selectOption('#atlB', { label: 'Québec' });
  await p.click('[data-atl=secours]');
  await p.screenshot({ path: path.join(dir, 'quebec-convoi.jpg'), quality: 90 });
  await p.click('#atlGo');
  await p.ev('closeModal();true');
  assert.equal(await pas(), 'Québec 1608 · 4/5 · Scellez l’alliance avec les Innus');
  // 4. alliance : des cadeaux chaque printemps, par l'envoi d'une ambassade
  const offre = await p.ev(`(()=>{trInit();DVS.f='inn';DVS.offer=trNewOffer();DVS.offer.cl.cadeaux=30;const e=trEval('inn',DVS.offer);trSend('inn');
    return {score:e.score,env:(S.env||[]).filter(x=>x.f==='inn').length,att:S.fac.inn.fra}})()`);
  console.log(JSON.stringify(offre));
  assert.equal(offre.env, 1);
  await jours(60, '()=>!!qcTraite()||!!S.trc');
  if (await p.ev('!!S.trc')) await p.ev('trAcceptC();true');
  assert.equal(await p.ev('qcTraite()'), 'inn');
  assert.equal(await pas(), 'Québec 1608 · 5/5 · Passez l’hiver');
  // 5. l'hiver : le convoi avant les glaces, puis jusqu'au printemps
  await jours(630 - 482, '()=>S.day>=630');
  const glaces = await p.ev(`(()=>{const T=S.temoin,r=qcVillages()[0];return {day:S.day,liv:T.liv,gl:T.gl,grain:r.grain,pop:r.pop,ice:comIce(N[NI.quebec])}})()`);
  console.log(JSON.stringify(glaces));
  assert.ok(glaces.liv && glaces.liv < 630 && glaces.gl && glaces.ice);
  await p.ev('(()=>{const n=N[NI.quebec];centerOn(n.x,n.y,3);return true})()');
  await p.waitForTimeout(3000);
  await p.screenshot({ path: path.join(dir, 'quebec-hiver.jpg'), quality: 90 });
  await jours(100, '()=>!!S.temoin.fin');
  const fin = await p.ev(`(()=>{const T=S.temoin,r=qcVillages()[0],a=qcChamplain();qcBilan();
    return {T,day:S.day,pop:r.pop,grain:r.grain,famine:!!r.famine,hommes:qcHommes(a),innus:S.fac.inn.fra,or:S.gold.fra,bilan:$('mcard').innerText,
      journal:S.log.slice(0,40).map(l=>String(l&&(l.t||l.m)||l)).filter(t=>/Québec|Innus|glaces|mal de terre|Habitation|convoi|Greniers|Printemps 1609/i.test(t))}})()`);
  console.log(JSON.stringify(fin, null, 1));
  assert.ok(fin.T.fin >= 720 && fin.T.fin < 725 && fin.T.sc && fin.T.inn === 2 && !fin.famine);
  assert.equal(fin.hommes, 18);
  assert.ok(fin.grain >= 3, 'le grenier tient l\'hiver');
  assert.ok(fin.pop >= 60 && fin.innus > offre.att);
  await p.screenshot({ path: path.join(dir, 'quebec-printemps.jpg'), quality: 90 });
  // la partie finie se reprend
  const repris = await p.ev('(()=>{closeModal();save();S=load();fixOldSave();afterLoad();return {fin:S.temoin.fin,v:qcVillages().length,q:ownerN(NI.quebec),todo:nvTodoList().some(x=>/Québec 1608/.test(x.t))}})()');
  assert.deepEqual(repris, { fin: fin.T.fin, v: 1, q: 'fra', todo: false });
  fs.writeFileSync(path.join(dir, 'quebec-depart.json'), save);
  fs.writeFileSync(path.join(dir, 'quebec-partie.json'), JSON.stringify({ depart, village, offre, glaces, fin }, null, 2));
  assert.deepEqual(p.errs, []);
};
