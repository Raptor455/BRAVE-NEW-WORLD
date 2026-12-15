'use strict';
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const assert=require('node:assert/strict');

// Le compte rendu indépendant ne lit aucun des résultats du panneau Godot.
function temoin(force){
  const a=S.armies.find(u=>u.id===1),b=N[NI.rouen];
  if(force)a.pace='force';
  if(!order(a,b.x,b.y,b.i))throw Error('Trajet fermé');
  const estimation=legsCost(a,a.x,a.y,a.legs);
  const points=[];
  while(a.legs.length&&S.day<16){
    S.paused=false;tick(1/64);computeVis();S.paused=true;
    if(Number.isInteger(S.day)||!a.legs.length)
      points.push([S.day,a.x,a.y,a.fat||0,Math.round(a.units.reduce((s,u)=>s+u.men,0))]);
  }
  return {estimation,points};
}

ouvrir(async api=>{
  const cmd=await connecter(api);
  await cmd({type:'init'});
  const u=r=>r.unites.find(a=>a.id===1);
  await api.ev('passerEnGodot();true');
  const depart={id:1,jour:0};
  assert((await cmd({type:'allure',...depart,valeur:'autre'})).refus);
  assert((await cmd({type:'camp',...depart})).refus);
  const essais={};
  for(const valeur of ['norm','force']){
    await cmd({type:'reprise'});
    const web=await api.ev('('+temoin+')('+(valeur==='force')+')');
    await cmd({type:'reprise'});
    assert.equal(u(await cmd({type:'allure',...depart,valeur})).allure,valeur);
    let r=await cmd({type:'ordre',...depart,vers:'rouen'});
    assert(Math.abs(r.ordre.jours-web.estimation)<1e-6);
    const points=[];
    for(let n=0;n<16&&u(r).route.length;n++){
      r=await cmd({type:'pas',n:64});
      const a=u(r);
      points.push([r.jour,...a.km,a.fatigue,a.hommes]);
    }
    assert.equal(u(r).lieu,'rouen');
    assert.deepEqual(points,web.points);
    essais[valeur]={estimation:web.estimation,arrivee:r.jour,fatigue:u(r).fatigue,points};
  }
  assert(essais.force.arrivee<essais.norm.arrivee);
  assert(essais.force.fatigue>essais.norm.fatigue);
  await cmd({type:'reprise'});
  await cmd({type:'allure',...depart,valeur:'force'});
  await cmd({type:'ordre',...depart,vers:'rouen'});
  for(let i=0;i<4;i++)await cmd({type:'pas',n:64});
  assert((await cmd({type:'camp',id:1,jour:4})).refus);
  assert((await cmd({type:'allure',...depart,valeur:'norm'})).refus);
  const halte=u(await cmd({type:'halte',id:1}));
  assert.equal(halte.camp,'possible');
  assert.equal(u(await cmd({type:'camp',id:1,jour:4})).camp,'travaux');
  assert((await cmd({type:'camp',id:1,jour:4})).refus);
  const {partie}=await cmd({type:'sauver'});
  await cmd({type:'reprise'});
  const retour=u(await cmd({type:'charger',partie}));
  assert.equal(retour.camp,'travaux');
  assert.equal(retour.allure,'force');
  const repos=u(await cmd({type:'pas',n:64}));
  assert.equal(repos.camp,'pret');
  assert.equal(repos.fatigue,halte.fatigue-15);
  assert.deepEqual(repos.km,halte.km);
  await cmd({type:'ordre',id:1,jour:5,vers:'rouen'});
  const reprise=u(await cmd({type:'pas',n:64}));
  assert.equal(reprise.camp,'');
  essais.camp={avant:halte.fatigue,apres:repos.fatigue,km:repos.km};
  console.log('Jour et fatigue à Rouen',essais.norm.points.at(-1),essais.force.points.at(-1),essais.camp);
  ecrire('allures.json',essais);
}).catch(e=>{console.error(e);process.exitCode=1});
