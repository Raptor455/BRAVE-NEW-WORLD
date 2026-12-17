'use strict';
// Contrôle hors ligne des commandes et des comptes du jeu de campagne.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const vm={scenario:1607,pays:'fra'};
async function transport(api){
  const jouer=await connecter(api);
  await api.ev('passerEnGodot();true');
  const init=await jouer({type:'init'});
  const id=init.flottes.find(f=>f.moi&&f.port==='brest').id;
  const moi=r=>r.flottes.find(f=>f.moi&&f.id===id);
  const m=(ordre,options={})=>jouer({type:'marine',ordre,id,...options});
  const pas=(n=64)=>jouer({type:'pas',n});
  assert.equal(moi(init).nombre,5);
  assert.equal(moi(init).capacite,3);
  assert.ok(moi(init).abri);
  for(const r of [{id:0,port:'stmalo'},{port:'brest'},{port:'paris'},{p:[-14000,0]},
    {p:[0,'0']},{p:[0]},{cible:id},{pirate:-1}]){
    assert.ok((await m('cap',r)).refus);
  }
  assert.ok((await m('embarquer',{general:1})).refus);
  assert.ok((await m('debarquer')).refus);
  assert.ok((await m('chantier',{port:'paris'})).refus);
  assert.ok((await m('chantier',{port:'brest'})).arsenal.tarifs.every(t=>t.refus));
  assert.ok((await m('construire',{port:'brest',navire:'flute'})).refus);
  assert.equal(moi(await m('abri')).abri,false);
  assert.equal(moi(await m('patrouille')).mission,'patrol');
  assert.equal(moi(await m('abri')).abri,true);
  assert.equal(moi(await m('large')).mode,'large');
  const point=[-715,120];
  const trajet=await m('apercu',{p:point});
  assert.ok(trajet.voyage.route.at(-1).every((c,i)=>Math.abs(c-point[i])<.1));
  assert.ok(!moi(trajet).route.length&&moi(trajet).abri);
  assert.equal(moi(await m('cote')).mode,'cote');
  const port='larochelle';
  const prevu=await m('apercu',{port});
  assert.ok(prevu.voyage.jours>0&&prevu.voyage.km>400);
  assert.equal(prevu.voyage.nom,'La Rochelle');
  assert.deepEqual(moi(prevu).p,moi(init).p);
  const {arsenal}=await m('chantier',{port:'dieppe'});
  const sloop=arsenal.tarifs.find(t=>t.id==='sloop');
  assert.equal(sloop.cout,10);
  assert.equal(sloop.besoin,'2 bois');
  assert.equal(sloop.jours,10);
  const construction={port:'dieppe',navire:'sloop'};
  assert.equal((await m('construire',construction)).or,init.or-10);
  assert.ok((await m('construire',construction)).refus);
  const {atelier}=await jouer({type:'modele',brouillon:{
    base:'mousquet',train:'levee',name:'Volontaires du Ponant'}});
  const formation=await jouer({type:'lever',modele:atelier.brouillon.id,ville:port});
  assert.equal(formation.or,init.or-54);
  const depart=await m('cap',{port});
  assert.deepEqual(moi(depart).route,prevu.voyage.route);
  assert.equal(moi(depart).destination,port);
  assert.equal(moi(await m('halte')).route.length,0);
  let route=await m('cap',{port});
  for(let i=0;i<15;i++)route=await pas();
  assert.equal(moi(route).port,port);
  assert.equal(route.chantiers.length,0);
  assert.equal(route.flottes.find(f=>f.moi&&f.port==='dieppe').nombre,5);
  const general=moi(route).disponibles[0].id;
  const bord=await m('embarquer',{general});
  assert.ok(moi(bord).heures>0);
  assert.equal(moi(bord).charge,1);
  assert.ok(!bord.chefs.includes(general));
  assert.ok((await m('debarquer')).refus);
  assert.ok((await m('abri')).refus);
  // Même escorte, même chargement. Les ordres viennent du panneau d'origine.
  assert.ok((await m('separer',{nombre:3})).refus);
  await pas();
  const avant=await m('escadres');
  assert.equal(avant.groupe.transports,3);
  assert.ok(!avant.groupe.motif);
  assert.deepEqual(avant.groupe.reunion,[]);
  assert.ok((await m('separer',{nombre:1})).refus);
  const separation=await m('separer',{nombre:3});
  const convoi=separation.groupe.id;
  const flutes=r=>r.flottes.find(f=>f.moi&&f.id===convoi);
  assert.notEqual(convoi,id);
  assert.equal(moi(separation).nombre,2);
  assert.equal(moi(separation).charge,0);
  assert.equal(flutes(separation).sillage,id);
  assert.equal(flutes(separation).nombre,3);
  assert.equal(flutes(separation).nom,'Convoi du Ponant');
  assert.equal(flutes(separation).charge,1);
  assert.ok(!separation.chefs.includes(general));
  const bateau=()=>api.ev('S.armies.find(a=>a.id==='+general+').ship');
  assert.equal(await bateau(),convoi);
  assert.ok((await m('separer',{nombre:3})).refus);
  assert.ok((await m('rallier',{guide:convoi})).refus);
  assert.ok((await m('rallier',{guide:id})).refus);
  const horsZone=separation.flottes.find(f=>f.moi&&f.port==='dieppe').id;
  assert.ok((await m('rallier',{id:convoi,guide:horsZone})).refus);
  assert.ok((await m('reunir',{voisines:[horsZone]})).refus);
  const independant=await m('detacher',{id:convoi});
  assert.equal(flutes(independant).sillage,0);
  assert.deepEqual(independant.groupe.guides,[id]);
  assert.ok((await m('detacher',{id:convoi})).refus);
  const lie=await m('rallier',{id:convoi,guide:id});
  assert.equal(flutes(lie).sillage,id);
  const copie=await jouer({type:'sauver'});
  const nouveauCap=await m('cap',{id:convoi,port:'brest'});
  assert.equal(flutes(nouveauCap).sillage,0);
  assert.ok(flutes(nouveauCap).route.length>0);
  assert.ok((await m('reunir',{voisines:[convoi]})).refus);
  const recharge=await jouer({type:'charger',partie:copie.partie});
  assert.equal(flutes(recharge).sillage,id);
  assert.equal(flutes(recharge).charge,1);
  assert.equal(await bateau(),convoi);
  assert.deepEqual((await m('escadres')).groupe.reunion,[convoi]);
  const reunion=await m('reunir',{voisines:[convoi]});
  assert.equal(await bateau(),id);
  assert.ok(!flutes(reunion));
  assert.equal(moi(reunion).charge,1);
  assert.equal(moi(reunion).nombre,5);
  assert.equal(moi(reunion).composition,moi(avant).composition);
  assert.equal(reunion.or,avant.or);
  assert.equal(reunion.jour,avant.jour);
  assert.ok(!reunion.chefs.includes(general));
  assert.ok((await m('reunir',{voisines:[convoi]})).refus);
  vm.escadres={date:reunion.date,lieu:port,escorte:moi(separation).nombre,
    convoi:flutes(separation).nombre,reunion:moi(reunion).nombre,charge:moi(reunion).charge};
  assert.equal(moi(await m('cap',{port:'brest'})).destination,'brest');
  assert.ok((await m('separer',{nombre:3})).refus);
  const enMer=await pas(28);
  assert.ok(moi(enMer).route.length);
  assert.ok((await m('debarquer')).refus);
  const {partie}=await jouer({type:'sauver'});
  const reprise=await jouer({type:'charger',partie});
  for(const k of ['p','route','destination','charge','bord','eau','vivres']){
    assert.deepEqual(moi(reprise)[k],moi(enMer)[k],k);
  }
  for(let i=0;i<8;i++){
    route=await pas();
    if(moi(route).port)break;
  }
  assert.equal(moi(route).port,'brest');
  const libre=await m('debarquer');
  const a=libre.unites.find(u=>u.id===general);
  assert.equal(a.lieu,'brest');
  assert.equal(a.hommes,1200);
  assert.equal(moi(libre).charge,0);
  assert.ok(libre.chefs.includes(general));
  vm.transport={depart:init.date,fin:libre.date,hommes:a.hommes,jours:prevu.voyage.jours,km:prevu.voyage.km,
    escadres:libre.flottes.filter(f=>f.moi).map(f=>[f.port,f.nombre]),sauvegarde:enMer.date};
}
// Avec --rencontre, commander une nouvelle flotte, puis attendre les
// contacts renvoyés par le moteur. Aucun navire ni combat n'est injecté.
async function rencontre(api){
  const jouer=await connecter(api);
  await api.ev('passerEnGodot();window.aleaMer=35;Math.random=()=>((window.aleaMer=(Math.imul(1664525,window.aleaMer)+1013904223)>>>0)/4294967296);true');
  await jouer({type:'init'});
  const m=(ordre,opts)=>jouer({type:'marine',ordre,...opts});
  const chantier=await m('construire',{port:'larochelle',navire:'sloop'});
  assert.ok(chantier.chantiers.length);
  let id,sortie=false;
  for(let i=0;i<55;i++){
    const r=await jouer({type:'pas',n:64});
    if(r.bataille){
      assert.ok(id);
      assert.equal(r.bataille.mode,'mer');
      const b=async(action,opts={})=>(await jouer({type:'bataille',action,...opts})).bataille;
      const t=await b('ouvrir',{mode:'mer'});
      assert.equal(t.exercice,false);
      assert.equal(t.depart[0],5);
      await b('auto');
      let etape;
      for(let n=0;n<365;n++){
        etape=await b('pas',{n:100});
        if(etape.rapport)break;
      }
      assert.ok(etape.rapport?.campagne);
      const {avant,apres}=etape.rapport.campagne;
      assert.deepEqual(avant,t.depart);
      const c=await jouer({type:'bataille',action:'retour'});
      assert.equal(c.flottes.find(f=>f.moi&&f.id===id)?.nombre||0,apres[0]);
      vm.rencontre={date:r.bataille.date,nom:r.bataille.titre,ennemi:r.bataille.ennemi,avant,apres};
      return;
    }
    const f=r.flottes.find(x=>x.moi&&(id?x.id===id:x.port==='larochelle'));
    if(!f)continue;
    id=f.id;
    const contact=r.flottes.find(x=>x.pirate);
    if(contact&&f.mission!=='poursuite'){
      const cible={id,pirate:contact.id};
      const offre=await m('apercu',cible);
      if(!offre.voyage)continue;
      assert.ok(offre.voyage.poursuite);
      const chasse=await m('cap',cible);
      assert.equal(chasse.flottes.find(x=>x.moi&&x.id===id).mission,'poursuite');
    }else if(!sortie){
      const cap=await m('cap',{id,p:[-795,1470]});
      assert.ok(cap.avisMer);
      sortie=true;
    }else if(!f.route.length&&!f.mission){
      assert.ok(!(await m('chasse',{id})).refus);
    }
  }
  throw Error('Aucune rencontre dans le délai de cette sortie.');
}
(async()=>{
  await ouvrir(transport);
  if(process.argv.includes('--rencontre'))await ouvrir(rencontre);
  ecrire('validation-marine.json',vm);
  console.log(vm);
})().catch(e=>{console.error(e);process.exitCode=1});
