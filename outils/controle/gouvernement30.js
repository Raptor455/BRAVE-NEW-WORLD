'use strict';
// Espagne, mars 1607. Les essais de rupture utilisent une copie de S.
module.exports=async function gouvernement(p,rapport){
  const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
  fs.mkdirSync(rapport,{recursive:true});
  const jouer=fn=>p.ev('('+fn.toString()+')()');
  const vue=async nom=>{
    await p.mouse.move(1,1);await p.waitForTimeout(300);
    await p.screenshot({path:path.join(rapport,nom+'.jpg'),quality:90});
    const ok=await p.evaluate(()=>{const h=document.querySelector('#interieur30');return !h||h.scrollWidth<=h.clientWidth+2});
    assert.ok(ok,'débordement horizontal · '+nom)
  };
  await p.click('#chgNew');await p.click('#stPeo [data-peo=esp]');await p.click('#stGo');await p.click('#mGo');
  await p.ev('S.paused=true;true');
  const tab=k=>p.click('#interieur30 nav [data-page30="'+k+'"]',{timeout:12000});
  const acte=k=>p.click('#interieur30 [data-acte30="'+k+'"]',{timeout:12000});
  const ouvrir=async()=>{
    await p.click('#nvBar [data-g="roy"]',{timeout:15000});
    await p.click('[data-nv="bConseil30"]',{timeout:15000})
  };
  await ouvrir();await vue('V30-Ouverture');
  await tab('etats');await vue('V24-Avant');
  assert.ok(await p.ev('!S.conseil30'));
  await acte('loi1');await vue('V24-Apres');
  await tab('province');await p.selectOption('#lieu30','madrid');await acte('accueil');
  await tab('colonie');await acte('assemblee');await vue('V26-Assemblee');
  await tab('armee');await acte('reserve');await vue('V27-Train');
  await tab('maison');await acte('direct');await vue('V28-Releve');
  await tab('agents');await acte('espion');await vue('V29-Enquete');
  await p.click('#interieur30 #mClose');
  const normal=await jouer(()=>{
    const initial=JSON.stringify(S.conseil30);save();
    if(initial!==JSON.stringify(load()?.conseil30))throw Error('reprise des registres');
    for(let i=0;i<120;i++){
      S.paused=false;tick(.25);
      if(S.cur){applyResult(S.cur,autoResolve(S.cur));S.cur=null}
      if(!$('modal').hidden)closeModal()
    }
    S.paused=true;
    const x=conseil30.lire('esp');
    return {jour:S.day,dernier:S.conseil30.dernier,or:S.gold.esp,stabilite:x.paix,autorite:x.pouvoir,actes:x.actes,etats:Object.keys(S.conseil30.pays)}
  });
  console.log('AVRIL30',JSON.stringify(normal));
  assert.equal(normal.dernier,30);assert.equal(normal.etats.length,7);
  await ouvrir();await vue('V30-Avril');
  await p.click('#interieur30 #mClose');
  console.log('REGLES30',JSON.stringify(await jouer(controles30)));
  console.log('DUREE30',JSON.stringify(await jouer(projections30)));
  const ids=await jouer(miseEnScene30);
  await ouvrir();await tab('province');await p.selectOption('#lieu30',ids[0]);await vue('V25-Secours');
  await tab('colonie');await p.selectOption('#lieu30',ids[1]);await vue('V26-Revolte');
  await tab('agents');await vue('V29-Guerre');
  await p.setViewportSize({width:720,height:900});await vue('V30-Etroit');
  await p.click('#interieur30 #mClose');
  assert.deepEqual(p.errs,[])
};
function miseEnScene30(){
  const C=conseil30,f='esp',x=C.lire(f);
  const communes=iaVilles(f),n=communes.find(n=>!comAmer(n)&&n.port&&n.id!=='madrid'),col=communes.find(n=>comAmer(n));
  const R=S.conseil30;
  R.villes[n.id]={...C.local(n,f),faim:3,fievre:2};
  R.villes[col.id]={...C.local(col,f),liberte:92,rupture:C.mois()+3};
  x.complot=91;x.ordres[2]=16;x.paix=32;x.crise=C.mois()+10;
  S.day+=30;C.clore(Math.floor(S.day/30)*30);
  return [n.id,col.id]
}
function controles30(){
  const C=conseil30, f='esp',origine=S;
  const assert=(v,t)=>{if(!v)throw Error(t)};
  function acte(page,action,id='',extra={}){return C.decider(f,{page,action,id,m:C.mois(),...extra})}
  function avance(){S.day+=30;C.clore(S.day)}
  try{
    S=JSON.parse(JSON.stringify(origine));
    S.day=0;S.gold.esp=900;delete S.conseil30;
    const europe=iaVilles(f).filter(n=>!comAmer(n)),a=europe.find(n=>n.id!=='madrid'),b=N[NI.madrid];
    const col=iaVilles(f).find(n=>comAmer(n)&&n.port);
    assert(!!col&&!!a&&!!b,'territoires de départ');
    assert(!acte('province','ble','paris')&&!acte('maison','noces','esp')&&!acte('armee','train','-1')&&!acte('etats','loi0','',{m:-1}),'cibles et dates');
    assert(!S.conseil30,'aucune écriture en cas de refus');
    assert(acte('etats','loi1'),'hospices');
    const r=S.conseil30,x=r.pays[f];
    assert(!acte('etats','lever')&&x.ordres[1]===81&&x.pouvoir===58,'acte en double');
    assert(acte('province','accueil',b.id),'refuge');
    assert(acte('colonie','compagnie',col.id),'charte');
    assert(Math.abs(C.part(col,f)-1.2)<1e-10,'production');
    const arm=C.armes(f)[0];arm.food=0;
    assert(acte('armee','train',String(arm.id)),'ravitaillement');
    const avant=S.gold.esp;
    assert(!acte('armee','train',String(arm.id))&&S.gold.esp===avant,'double perception');
    r.villes[a.id]={...C.local(a,f),fievre:3};
    const popA=r.villes[a.id].pop,popB=r.villes[b.id].pop;
    avance();
    assert(arm.food===arm.units.length*10&&!x.train,'livraison');
    assert(x.flux>0&&r.villes[b.id].entrees===x.flux,'accueil des migrants');
    const z=r.villes[a.id];
    assert(z.pop===popA-z.deces-z.sorties&&r.villes[b.id].pop===popB+x.flux,'conservation des habitants');
    const avant2=S.gold.esp;
    assert(acte('province','soins',a.id)&&S.gold.esp===avant2-12,'lazaret à tarif réduit');
    assert(!acte('etats','loi1'),'délai de révision');
    const prev=JSON.stringify(r);
    C.clore(30);marches22.calcul(60);
    assert(JSON.stringify(r)===prev,'double règlement ou prévision avec effet');
    const soldes=S.gold.esp;S.gold.esp=0;
    assert(!acte('maison','direct')&&!x.candidat,'acte à découvert');S.gold.esp=soldes;
    const copie=JSON.stringify(r);
    assert(!acte('colonie','assemblee','paris')&&!acte('agents','forcer','aucun')&&!acte('colonie','foire','__proto__'),'paramètres invalides');
    assert(JSON.stringify(r)===copie,'refus sans effet');
    const hiver=C.consommation(arm,x,270),ete=C.consommation(arm,x,90);
    assert(hiver!==ete,'saisons');
    assert(acte('armee','reserve')&&C.consommation(arm,x,270)<hiver,'magasins mobiles');
    assert(acte('maison','direct'),'candidature');
    avance();assert(!r.villes[a.id].fievre,'soins');
    assert(acte('maison','noces','por'),'lien ibérique');
    const capital=S.gold.esp;
    x.releve=3;avance();
    assert(x.mandat===2&&S.gold.esp===capital+75&&!x.crise&&!x.dot,'héritage');
    x.releve=4;avance();
    assert(x.crise&&x.legitimite===30,'crise de succession');
    x.complot=89;x.ordres[1]=12;
    assert(acte('agents','espion')&&C.indices(x,C.mois()).fiable,'enquête');
    avance();assert(x.guerre&&x.guerre.villes.length,'guerre civile');
    assert(townIncome(N[NI[x.guerre.villes[0]]])===0,'refus de l’impôt');
    assert(acte('agents','paix')&&!x.guerre,'paix civile');
    const port=r.villes[col.id];port.liberte=95;
    avance();assert(port.rupture&&C.part(col,f)===0,'soulèvement');
    assert(acte('colonie','amnistie',col.id)&&!port.rupture&&C.part(col,f)===.8,'amnistie');
    port.liberte=99;port.statut='compagnie';
    for(let k=0;k<4;k++)avance();
    assert(ownerN(col.i)===null,'indépendance de la place');
    assert(S.gold.esp>=0&&Number.isFinite(S.gold.esp),'solde fini');
    return {source:a.n,refuge:b.n,port:col.n,hiver,ete,mandats:x.mandat}
  }finally{S=origine;territoryDirty=true}
}
function projections30(){
  const C=conseil30,origine=S;
  const scenarios=[];
  try{
    for(const voie of ['ordinaire','privileges','contribution']){
      S=JSON.parse(JSON.stringify(origine));S.day=0;S.gold.esp=900;delete S.conseil30;delete S.marches22;
      const t=performance.now();let conflits=0,regences=0,profil;
      const agir=(page,action)=>C.decider('esp',{page,action,id:'',m:C.mois()});
      // Frontières de départ, sans mouvements ni revenus ordinaires.
      for(let m=0;m<1272;m++){
        if(voie==='privileges'&&m<3)agir('etats','loi'+m);
        if(voie==='contribution'&&m%4===0)agir('etats','lever');
        const x=C.etat('esp');
        if(voie!=='contribution'&&x.releve-m===6)agir('maison','direct');
        const g=C.budget('esp',x,(m+1)*30);
        S.gold.esp=Math.max(0,S.gold.esp+g.net);
        S.day=(m+1)*30;C.clore(S.day);
        const p=C.lire('esp');
        if(m===119)profil=[Math.round(S.gold.esp),p.paix,p.pouvoir,iaVilles('esp').length];
        if(p.guerre)conflits++;if(p.crise)regences++;
        if(p.journal.length>18||p.histoire.length>24||!(p.paix>=0&&p.paix<=100)||!Number.isFinite(S.gold.esp))throw Error('registre invalide en '+m);
      }
      const x=C.lire('esp');
      scenarios.push({voie,profil,villes:iaVilles('esp').length,stabilite:x.paix,autorite:x.pouvoir,conflits,regences,or:Math.floor(S.gold.esp),ms:Math.round(performance.now()-t),octets:new TextEncoder().encode(JSON.stringify(S.conseil30)).length})
    }
    return scenarios
  }finally{S=origine;territoryDirty=true}
}
