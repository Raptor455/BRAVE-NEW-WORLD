'use strict';
// node outils/controle/controle.js seul=cours
const assert=require('node:assert/strict'), path=require('node:path'),fs=require('node:fs');
module.exports=async function cours(p,rapport){
  fs.mkdirSync(rapport,{recursive:true});
  const erreurs=[];
  p.on('console',m=>{if(m.type()==='error'&&/\[(IA|DIPLO)\]/.test(m.text()))erreurs.push(m.text())});
  const vue=async n=>{
    await p.mouse.move(2,2);await p.waitForTimeout(450);
    await p.screenshot({path:path.join(rapport,n+'.jpg'),quality:93});
    const dim=await p.evaluate(()=>{const h=document.querySelector('#ch23');return h&&[h.clientWidth,h.scrollWidth]});
    if(dim)assert.ok(dim[1]<=dim[0]+2,n+' déborde');
  };
  const clic=a=>p.click('[data-choix="'+a+'"]',{timeout:15000});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=esp]');await p.click('#stGo');await p.click('#mGo');
  await p.ev('S.paused=true;true');
  await p.ev("DVS.tab='pw';openDip();true");await p.click('#coursAcces');
  await vue('Audience');
  await clic('carte');await vue('Carte');
  await clic('traites');await p.check('#c23neutre');await p.selectOption('#c23bien','1');await p.selectOption('#c23lots','5');
  await vue('Negociation');
  assert.ok(await p.ev("!S.cours23"),'pas de modification à la lecture');
  await clic('contre');
  const avant=await p.ev('S.gold.esp'),don=Number(await p.inputValue('#c23don'));
  assert.ok(don>0);
  await clic('proposer');
  assert.equal(await p.ev('S.gold.esp'),avant-don);
  await vue('Signature');
  await clic('fermer');
  const essai=await p.ev(`(()=>{
    const D=cours23,M=marches22,k=relKey('fra','esp');
    const verif=(v,msg)=>{if(!v)throw Error(msg)};
    const sig=()=>JSON.stringify([S.cours23,S.gold,S.marches22]);
    const initial=sig();
    verif(!D.decision('esp',{action:'proposer',b:'fra',conditions:D.base()}),'double signature');
    verif(!D.decision('esp',{action:'proposer',b:'ang',conditions:{...D.base(),don:-12}}),'don négatif');
    verif(!D.decision('esp',{action:'proposer',b:'ang',conditions:{...D.base(),pret:NaN}}),'prêt invalide');
    verif(!D.decision('esp',{action:'accepter',b:'fra',id:0}),'offre absente');
    verif(D.prudent('fra','esp'),'neutralité');
    pwAct('fra','guerre');verif(!atWar('esp','fra'),'pacte ignoré');
    const prev=M.calcul(30);
    verif(initial===sig(),'prévision avec effet');
    save();verif(JSON.stringify(load()?.cours23)===JSON.stringify(S.cours23),'sauvegarde');
    const copie=JSON.parse(JSON.stringify(S));
    try{
      verif(D.decision('esp',{action:'rompre',b:'fra'}),'rupture');
      verif(D.relation('fra','esp').confiance<30,'mémoire');
      verif(D.decision('esp',{action:'embargo',b:'fra'}),'embargo');
      const R=M.calcul(30);
      verif(!R.liens.some(([a,b])=>relKey(R.villes[a].side,R.villes[b].side)===k),'embargo contourné');
      verif(D.decision('esp',{action:'lever',b:'fra'}),'levée');
      const orInitial=S.gold.esp;
      const pret={...D.base(),pret:100,emprunt:true};
      verif(D.decision('esp',{action:'proposer',b:'por',conditions:pret}),'emprunt auprès du Portugal');
      verif(S.gold.esp===orInitial+100&&D.echeancier('esp',1)===-10,'capital et échéance');
      verif(D.decision('esp',{action:'rompre',b:'por'})&&S.gold.esp===orInitial-10,'solde anticipé');
      S.hum=['esp','ang'];S.gold.ang=500;
      const c={...D.base(),ports:true,pret:100,aide:2,mois:6};
      verif(D.decision('esp',{action:'proposer',b:'ang',conditions:c}),'prêt');
      const id=D.lire().offres[0].id;
      verif(!D.decision('fra',{action:'accepter',b:'esp',id}),'mauvais signataire');
      verif(D.decision('ang',{action:'accepter',b:'esp',id}),'accord joueur');
      verif(D.ports('ang','esp'),'ports');
      verif(D.echeancier('ang',1)===-17&&D.echeancier('esp',6)===98,'échéancier');
      verif(!D.decision('ang',{action:'accepter',b:'esp',id}),'double acceptation');
      const courant=JSON.stringify(S);
      for(let d=30;d<=180;d+=30){S.day=d;M.clore(d);D.mois(d);const s=sig();D.mois(d);verif(sig()===s,'double règlement')}
      verif(S.gold.ang===502&&!D.traite('ang','esp'),'remboursement du prêt avec intérêts');
      S=JSON.parse(courant);
      for(let d=30;d<=90;d+=30){S.day=d;S.gold.ang=0;M.clore(d);D.mois(d)}
      verif(!D.traite('ang','esp')&&D.lire().defauts.ang>90,'défaut');
      S=JSON.parse(courant);
      const prises=iaVilles('fra').filter(n=>n.i!==capOf('fra')).slice(0,4);
      S.ia.j=prises.map(n=>[0,n.id,'fra','esp']);for(const n of prises)S.own[n.id]='esp';
      S.hum=['esp'];
      for(const a of ['fra','ang'])verif(D.decision(a,{b:'esp',action:'ligue'}),'ligue '+a);
      pwSet('esp','fra','guerre');verif(atWar('ang','esp'),'secours de la ligue');
    }finally{S=copie}
    return {don:D.traite('esp','fra').don,livraison:prev.contrats[k]||0}
  })()`);
  console.log('Signature, clauses, sauvegarde, sanctions, prêt, défaut et coalition',essai);
  assert.equal(essai.livraison,5);
  await p.ev(`(()=>{
    for(let i=0;i<120;i++){
      S.paused=false;tick(.25);
      if(S.cur){applyResult(S.cur,autoResolve(S.cur));S.cur=null}
      if(!$('modal').hidden)closeModal()
    }
    S.paused=true;chancellerie23('fra');return true
  })()`);
  await clic('traites');await vue('Avril');
  await clic('cour');await vue('Relations');
  await clic('fermer');
  const bilan=await p.ev(`(()=>{
    // Test de durée isolé. Carte et budget courant fixes, sauf dépenses d'ateliers et traités.
    const D=cours23,M=marches22,r=D.lire();
    const edits=new Set(),ia=new Set(),t0=performance.now(),signatures=new Set();
    let max=0;
    for(let j=60;j<=7200;j+=30){
      S.day=j;M.clore(j);D.mois(j);
      for(const [a,p] of Object.entries(r.politique)){
        edits.add(p.edit);
        if(p.projet)ia.add(a);
        if(isHuman(a))throw Error('Décision IA pour un humain');
      }
      for(const [k,t] of Object.entries(r.traites)){
        if(t.fin<=j||atWar(t.a,t.b)||!Number.isFinite(t.reste))throw Error('Traité invalide');
        if(!isHuman(t.a)&&!isHuman(t.b))signatures.add(k+'|'+t.fin);
      }
      for(const a of sidesList())if(!Number.isFinite(S.gold[a])||S.gold[a]<0)throw Error('Solde invalide');
      for(const z of Object.values(r.memoire))max=Math.max(max,z.length);
      if(r.offres.length>21)throw Error('Trop d’offres')
    }
    return {edits:[...edits],investisseurs:[...ia],traitesIA:signatures.size,ateliers:Object.keys(M.present().chantiers).length,maxMemoire:max,ms:Math.round(performance.now()-t0)}
  })()`);
  console.log('Marchés et cours jusqu’en 1627, frontières fixes',bilan);
  assert.ok(bilan.edits.length>1&&bilan.investisseurs.length&&bilan.traitesIA>0&&bilan.traitesIA<160&&bilan.maxMemoire<=12);
  assert.deepEqual(p.errs,[]);
  assert.deepEqual(erreurs,[]);
};
