'use strict';
// Buts et fin de partie (bloc 162) : node outils/controle/controle.js seul=fin
// Une partie 1607 peut être gagnée, perdue ou terminée en 1713. Le test avance la date au lieu de jouer cent six ans
// (un jour de campagne coûte environ 45 ms : la partie entière prendrait une demi-heure).
const assert=require('node:assert/strict'),path=require('node:path');
module.exports=async function fin1713(p,rapport){
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=fra]');
  await p.click('#stGo');
  await p.waitForFunction(()=>window.__ev&&document.getElementById('mGo'),null,{timeout:120000});
  await p.click('#mGo');
  const ev=c=>p.ev(c),vue=n=>p.screenshot({path:path.join(rapport,n),quality:92});
  // n jours de campagne, fenêtres fermées et batailles résolues d'office ; s'arrête à la fin de partie
  const jours=n=>ev(`(()=>{const err=[];for(let i=0;i<${n}*4&&!S.over;i++){try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e))}
    if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}if(!S.over&&!$('modal').hidden&&!$('bFin'))closeModal()}return err})()`);
  await ev('S.paused=true;closeModal();true');
  const depart=await ev('JSON.stringify(S)');
  const reprendre=()=>ev(`S=JSON.parse(${JSON.stringify(depart)});fixOldSave();afterLoad();closeModal();S.paused=true;true`);

  // 1. score visible dès le premier jour
  const s0=await ev(`({tag:$('butsTag').textContent,score:__buts.butsScore('fra'),rang:__buts.butsRang().map(r=>r.k+':'+r.score).join(' ')})`);
  assert.equal(s0.tag,`Buts ${s0.score} / 100`);assert.ok(s0.score>0&&s0.score<20,'la France part avec Port-Royal seulement');
  await p.click('#butsTag');
  assert.equal(await p.locator('#mcard h2').first().innerText(),'Buts de la France');
  assert.equal(await p.locator('#mcard .buts-t').first().locator('tbody tr').count(),5);
  await vue('fin-buts-depart.jpg');
  await ev('closeModal();true');

  // 2. un but atteint se compte et s'annonce
  assert.deepEqual(await jours(1),[]);
  const but=await ev(`(()=>{for(const id of ['lille','dunkerque','besancon'])S.own[id]='fra';S.day=Math.floor(S.day/30)*30+29.75;return 1})()`);
  assert.deepEqual(await jours(1),[]);
  const s1=await ev(`({score:__buts.butsScore('fra'),ok:S.buts.ok.fra.precarre,log:S.log.some(l=>/But atteint : Le pré carré/.test(l.t))})`);
  assert.equal(s1.score,s0.score+20);assert.ok(s1.ok>0&&s1.log);

  // 3. capitale prise : un an pour la reprendre, puis la défaite
  await ev(`setRel('fra','esp','guerre');capture(capOf('fra'),'esp');closeModal();true`);
  assert.equal(await ev('S.over'),null,'la chute de la capitale ne finit plus la partie sur-le-champ');
  assert.ok(await ev('S.buts.cap.fra')>=0);
  await ev(`capture(capOf('fra'),'fra');true`);
  assert.equal(await ev('S.buts.cap.fra'),undefined,'capitale reprise : le délai est levé');
  await ev(`capture(capOf('fra'),'esp');closeModal();S.buts.cap.fra-=300;S.day=Math.floor(S.day/30)*30+29.75;true`);
  assert.deepEqual(await jours(1),[]);
  assert.equal(await ev('S.over'),null,'onze mois : pas encore');
  await ev(`S.buts.cap.fra-=30;S.day=Math.floor(S.day/30)*30+29.75;true`);
  assert.deepEqual(await jours(1),[]);
  assert.equal(await ev('S.over'),'lose');assert.equal(await ev('S.buts.fin.raison'),'capitale');
  assert.equal(await p.locator('#mcard h2').first().innerText(),'La paix du vainqueur');
  assert.ok(!/Roma|Carthage/.test(await p.locator('#mcard').innerText()),'plus de texte antique à la fin');
  await vue('fin-defaite-capitale.jpg');

  // 4. la date avance jusqu'au 11 avril 1713 : la partie se termine d'elle-même, bilan à l'écran
  await reprendre();
  await ev(`S.day=__buts.BUTS_FIN-3;true`);
  assert.deepEqual(await jours(10),[]);
  const f=await ev(`({over:S.over,day:Math.floor(S.day),cal:cal(Math.floor(S.day)),fin:S.buts.fin,titre:$('mcard').querySelector('h2').textContent})`);
  assert.equal(f.day,38200);assert.equal(f.cal.year,1713);assert.equal(f.cal.dm,11);assert.equal(f.cal.mo,3);
  assert.equal(f.fin.raison,'1713');assert.equal(f.over,'lose');assert.equal(f.fin.s.fra.v,'defaite');
  assert.equal(f.titre,'Paix d’Utrecht · Défaite');
  assert.equal(Object.keys(f.fin.s).length,5,'les cinq puissances jouables sont classées');
  await vue('fin-1713-defaite.jpg');
  // la fin tient après sauvegarde et reprise
  await ev('save();S=load();fixOldSave();afterLoad();true');
  assert.equal(await ev('S.over'),'lose');assert.equal(await ev('S.buts.fin.raison'),'1713');
  assert.equal(await p.locator('#mcard h2').first().innerText(),'Paix d’Utrecht · Défaite');
  assert.equal(await ev('const d=S.day;S.paused=false;tick(.25);S.day===d'),true,'la partie finie ne tourne plus');

  // 5. partie gagnée : les cinq buts de la France tenus, triomphe proposé, puis accepté
  await reprendre();
  const gagne=await ev(`(()=>{const prend=L=>L.filter(id=>NI[id]!=null).map(id=>S.own[id]='fra').length;
    prend(['lille','dunkerque','besancon']);prend(['tadoussac','pessamit','piekouagami','membertou','listuguj','potlotek']);
    prend(['waitukubuli','hairouna','karukera','madinina']);prend(['grandvillage','peoria','cahokiavil']);
    indList().slice(0,5).forEach(f=>S.ind.ptr.push({id:S.ind.uid++,f,p:'fra',k:'commerce',d0:0,until:1e9}));
    S.day=Math.floor(S.day/30)*30+29.75;return __buts.butsEtat('fra')})()`);
  assert.deepEqual(await jours(1),[]);
  assert.equal(await ev(`__buts.butsScore('fra')`),100);
  assert.ok(await p.locator('#bFin').isVisible(),'les cinq buts atteints : conclure est proposé');
  await vue('fin-triomphe-propose.jpg');
  await p.click('#bFin');
  assert.equal(await ev('S.over'),'win');assert.equal(await ev('S.buts.fin.raison'),'triomphe');
  assert.equal(await p.locator('#mcard h2').first().innerText(),'Triomphe avant l’heure');
  await vue('fin-victoire.jpg');
  // continuer sans limite de date : la partie reprend, 1713 ne l'arrête plus
  await p.click('#bLibre');
  assert.equal(await ev('S.over'),null);
  await ev(`S.day=__buts.BUTS_FIN-2;true`);
  assert.deepEqual(await jours(6),[]);
  assert.equal(await ev('S.over'),null);assert.ok(await ev('S.day')>38200);

  // 6. victoire jugée en 1713 (sans conclure avant)
  await reprendre();
  await ev(`(()=>{for(const id of ['lille','dunkerque','besancon','tadoussac','pessamit','piekouagami','membertou','listuguj','potlotek','waitukubuli','hairouna','karukera','madinina'])if(NI[id]!=null)S.own[id]='fra';
    indList().slice(0,5).forEach(f=>S.ind.ptr.push({id:S.ind.uid++,f,p:'fra',k:'commerce',d0:0,until:1e9}));S.day=__buts.BUTS_FIN-2;return 1})()`);
  assert.deepEqual(await jours(6),[]);
  assert.equal(await ev('S.over'),'win');assert.equal(await ev('S.buts.fin.s.fra.score'),80);
  assert.equal(await p.locator('#mcard h2').first().innerText(),'Paix d’Utrecht · Victoire');
  await vue('fin-1713-victoire.jpg');

  // 7. ancienne sauvegarde (sans S.buts) : l'état se crée au premier mois joué, sans erreur
  await reprendre();
  await ev(`delete S.buts;S.day=389.75;true`);
  assert.deepEqual(await jours(2),[]);
  assert.ok(await ev('S.buts&&S.buts.v===1&&!S.over'));
  assert.deepEqual(p.errs,[]);
  console.log({depart:s0,but:s1,fin1713:f.fin.s});
};
