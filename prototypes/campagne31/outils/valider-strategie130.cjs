'use strict';
const assert=require('node:assert/strict');
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui')throw Error('Profil isolé requis');
ouvrir(async api=>{
  const cmd=await connecter(api);
  const lire=async(volet,id='',action='',numero=0)=>(await cmd({type:'couronnes120',strategie:true,volet,id,action,numero})).dossier;
  const signer=(volet,p,a)=>lire(volet,p.id,a,p.numero);
  await api.ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const depart=pays=>cmd({type:'depart',mode:'couronne',pays,difficulte:'normal'});
  for(const f of ['ang','esp','por','hol','fra']){
    const r=await depart(f),p=await lire(114);
    const vivres=await lire(113);
    console.log(f,p.id,vivres.lignes);
    assert.ok(vivres.lignes?.length);
    assert.equal(p.lignes.length,6);
    assert.equal(await api.ev('S.gold[ME()]'),r.or);
  }
  const p=await lire(114),b=await signer(114,p,'charte');
  assert.equal(await api.ev('S.gold[ME()]'),610);
  assert.match((await signer(114,p,'charte')).message,/périmé/);
  const c=await signer(114,await lire(114,p.id),'flotte');
  console.log(c.indicateurs);
  console.log(await api.ev("S.armies.filter(a=>a.side===ME()&&!a.g).map(a=>[a.name,a.at,a.inG,a.reinf,a.id,foodDays(a),lineOf(a).k])"));
  const auto=await signer(112,await lire(112),'paix');
  const archive=await cmd({type:'sauver'});
  await cmd({type:'charger',partie:archive.partie});
  assert.ok((await lire(114,p.id)).actions.some(a=>a.id==='rappel'));
  const avancer=()=>api.ev('('+function(){
    for(let i=0;i<30;i++){
      S.paused=false;tick(1);
      while(S.cur||NAVQ.length)window.__front38.deleguer();
      if(!$('modal').hidden)closeModal();
    }
    S.paused=true;
    return S.cabinet130[ME()];
  }+')()');
  await api.ev("S.ord.paris=28;true");
  const mois1=await avancer();
  console.log(mois1);
  assert.ok(mois1.verse>0);
  assert.ok(mois1.rapport);
  const solde=await api.ev("S.gold[ME()]");
  assert.equal(await api.ev("window.cloture130();S.gold[ME()]"),solde);
  const crise=await lire(112);
  assert.equal(crise.id,'crise');
  const or=await api.ev('S.gold[ME()]');
  await signer(112,crise,'vente');
  assert.equal(await api.ev('S.gold[ME()]'),or+25);
  await api.ev("S.day=210;window.cloture130();true");
  const hiver=await lire(112);
  assert.ok(hiver.actions.some(a=>a.id==='conserver'));
  await signer(112,hiver,'conserver');
  await depart('fra');
  const t=await lire(113);
  assert.ok(!t.actions.some(a=>a.id==='depot'));
  await signer(113,t,'gestion');
  await api.ev("S.armies.find(a=>a.id===1).food=0;true");
  const alerte=await lire(113,'1');
  assert.equal(alerte.niveau,4);
  const req=await signer(113,alerte,'requisition');
  assert.equal(req.jours,7);
  assert.ok(!req.actions.some(a=>a.id==='requisition'));
  const pret=await api.ev("S.dep.paris.f");
  const servi=await signer(113,req,'gestion');
  assert.ok(servi.jours>7);
  assert.ok(await api.ev("S.dep.paris.f")<pret);
  await signer(113,servi,'gestion');
  await api.ev('('+function(){
    const a=S.armies.find(a=>a.id===1),p=N[NI.paris],r=N[NI.rouen];
    a.x=p.x*.75+r.x*.25;a.y=p.y*.75+r.y*.25;
    a.at=null;a.inG=false;a.food=0;
    return true;
  }+')()');
  const route=await signer(113,await lire(113,'1'),'gestion');
  console.log('En route',route.detail,route.indicateurs);
  assert.equal(route.indicateurs[2].valeur,'1');
  const livraison=await api.ev('('+function(){
    const a=S.armies.find(a=>a.id===1);
    const c=convsTo(a)[0],d=()=>[Math.hypot(a.x-c.x,a.y-c.y),c.legs.length],trajet=[d()];
    for(let i=0;i<100&&convsTo(a).length;i++){
      if(i%4===0)convoysDaily();
      moveConvoys(.25);
      if(i%16===0)trajet.push(d());
    }
    return [a.food,convsTo(a).length,trajet];
  }+')()');
  console.log('Livraison',livraison);
  assert.ok(livraison[0]>0&&!livraison[1]);
  const creation=await cmd({type:'depart',mode:'capitaine',pays:'fra',difficulte:'normal'});
  assert.ok(creation.depart.creation);
  await api.ev("$('cfGo').click();true");
  const refus=await cmd({type:'couronnes120',strategie:true,volet:114});
  assert.ok(refus.refus);
  const cp=await cmd({type:'charger',partie:(await cmd({type:'sauver'})).partie});
  assert.equal(cp.pays,'franc');assert.equal(cp.or,85);
  console.log('Compagnie jouable et reprise intactes.');
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
