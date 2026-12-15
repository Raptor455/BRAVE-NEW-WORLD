'use strict';
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)throw Error('Profil isolé requis');
ouvrir(async api=>{
  const cmd=await connecter(api);
  const demander=async (volet,id='',action='',numero=0)=>(await cmd({type:'couronnes120',volet,id,action,numero})).dossier;
  await api.ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const autorisations=await api.ev('('+function(){
    const s='por',t=shipFor('lourd',10000),avant=S.gold[s],file=S.fq;
    try{
      S.gold[s]=10000;
      S.fq={};
      const libre=window.chantier120(s,t);
      S.fq.test={side:s,t,n:170};
      const plein=window.chantier120(s,t);
      S.gold[s]=0;S.fq={};
      return [libre,plein,window.chantier120(s,t),window.chantier120('fra',t)];
    }finally{S.gold[s]=avant;S.fq=file}
  }+')()');
  assert.deepEqual(autorisations,[true,false,false,true]);
  const rapport=[];
  for(const pays of ['fra','esp','ang','hol','por']){
    const depart=await cmd({type:'depart',mode:'couronne',pays,difficulte:'normal'});
    const lignes=[];
    for(let v=111;v<=118;v++){
      const p=await demander(v);
      assert.ok(p?.titre,pays+' '+v);
      assert.ok((p.actions||[]).length<=4,p.titre);
      lignes.push([p.titre,p.lignes?.length||0]);
      if(p.lignes?.length>1){
        const id=String(p.lignes[1].id);
        const autre=await demander(v,id);
        assert.equal(autre.id,id,p.titre);
      }
    }
    assert.equal(await api.ev('S.gold[ME()]'),depart.or);
    const dest=pays==='por'?'fra':'por';
    const ambassade=await demander(117,dest);
    if(ambassade.actions.some(x=>x.id==='mission')&&depart.or>=60){
      const avant=await cmd({type:'sauver'});
      const payer=()=>demander(117,dest,'mission',ambassade.numero);
      await payer();
      assert.equal(await api.ev('S.gold[ME()]'),depart.or-60);
      assert.match((await payer()).message,/périmé/);
      const point=await cmd({type:'sauver'});
      assert.equal(JSON.parse(point.partie).gold[pays],depart.or-60);
      await cmd({type:'charger',partie:avant.partie});
      assert.match((await payer()).message,/périmé/);
      assert.equal(await api.ev('S.gold[ME()]'),depart.or);
      await cmd({type:'charger',partie:point.partie});
      assert.equal((await demander(117,dest)).actions.some(x=>x.id==='mission'),false);
    }
    console.log(pays,lignes);
    rapport.push({pays,lignes});
  }
  await cmd({type:'depart',mode:'couronne',pays:'fra',difficulte:'normal'});
  const budget=await demander(111);
  const emprunt=await demander(111,budget.id,'court',budget.numero);
  assert.ok(emprunt.actions.some(a=>a.id==='solder'));
  const ambassade=await demander(117,'por');
  await demander(117,'por','mission',ambassade.numero);
  const service=await api.ev('('+function(){
    const d=S.intendance113.fra.dette;
    const initial=d.solde;
    for(let i=0;i<90;i++){
      S.paused=false;tick(1);
      while(S.cur||NAVQ.length)window.__front38.deleguer();
      if(!$('modal').hidden)closeModal();
    }
    S.paused=true;
    return [S.day,initial-d.solde,3*d.mensuel,S.cloture116,!!S.missions117['fra>por'],cours23.liste('por','fra').some(m=>m.nom==='Ambassade reçue')];
  }+')()');
  console.log('Clôtures',service);
  assert.deepEqual(service,[90,service[2],service[2],3,false,true]);
  await cmd({type:'depart',mode:'quebec',pays:'fra',difficulte:'facile'});
  await api.ev('('+function(){
    let g=quebec79();
    function ordre(id){
      const a=g.actions.find(x=>x.id===id);
      g=quebec79({action:id,cout:a.cout,phase:g.etape,jour:g.jour});
    }
    ordre('choisir');ordre('marcher');
    while(qcChamplain().legs.length&&S.day<490){S.paused=false;tick(.25)}
    S.paused=true;g=quebec79();ordre('fonder');
    return true;
  }+')()');
  const colonies=await demander(118);
  assert.ok(colonies.lignes?.length);
  const poste=colonies.lignes.find(t=>/qu.bec/i.test(t.nom))||colonies.lignes[0];
  const fiche=await demander(118,poste.id);
  const execute=await demander(118,poste.id,'secours',fiche.numero);
  assert.match(execute.detail,/secours/);
  const point=await cmd({type:'sauver'});
  await cmd({type:'charger',partie:point.partie});
  assert.match((await demander(118,poste.id)).detail,/secours/);
  console.log('Mandat',poste);
  ecrire('conseil120.json',rapport);
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
