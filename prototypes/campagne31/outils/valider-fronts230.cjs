'use strict';
// V230 · campagne France, profil isolé. Les déplacements instantanés ne servent
// qu'à fixer la présence d'une armée pour tester la règle quotidienne locale.
const assert=require('node:assert/strict');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)
  throw Error('Profil isolé et dossier de mesures obligatoires');
process.env.BNW_EXERCICE220='oui';
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

ouvrir(async api=>{
  const cmd=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const depart=await cmd({type:'depart',pays:'fra',mode:'couronne',difficulte:'normal'});
  const sauver=async()=>(await cmd({type:'sauver'})).partie;
  const charger=async partie=>{
    const r=await cmd({type:'charger',partie});
    assert.ok(r.controle190,r.refus);
    return r;
  };
  const lire=()=>ev('window.controle190.etat()');
  const jours=n=>ev('(()=>{for(let i=0;i<'+n+';i++){S.day++;window.controle190.jour()}return window.controle190.etat()})()');
  const placer=(id,pays)=>ev('('+function(id,side){
    const a=S.armies.find(u=>u.id===1),n=window.controle190.secondaires.find(s=>s.id===id);
    Object.assign(a,{x:n.x,y:n.y,side,at:null,inG:false,legs:[],food:a.units.length*10});
    return true;
  }+')('+JSON.stringify(id)+','+JSON.stringify(pays)+')');

  const origine=await sauver(),paix=depart.controle190;
  const forts=Object.entries(paix.lieux).filter(([,l])=>l.rempart.length);
  assert.ok(forts.length>0);
  for(const [id,l] of forts){
    assert.equal(id,l.rempart[0]);
    assert.ok(l.rempart.length>=2&&l.rempart.length<=4);
    assert.ok(paix.lieux[l.rempart.at(-1)].fort);
    assert.ok(l.appui>=50&&l.appui<=80);
  }
  console.log('Places appuyées',forts.length,'sur 127');
  await placer('cherbourg','fra');
  assert.equal((await lire()).lieux.cherbourg.influence,3);
  await charger(origine);
  await ev('window.exercice220();true');
  const crise=await sauver();
  await placer('cherbourg','ang');
  assert.equal((await lire()).lieux.cherbourg.influence,-3);
  await charger(crise);
  const etat=n=>jours(n).then(r=>r.provinces.Cotentin);
  const c=await etat(15);
  assert.equal(c.joursFront,15);
  assert.equal(c.stabilite,85);
  assert.equal(c.population,97);
  assert.ok(c.aidePossible);
  const archive=await sauver();
  const reprise=(await charger(archive)).controle190.provinces.Cotentin;
  assert.deepEqual(reprise,c);
  const or=()=>ev("S.gold.fra");
  const aide=()=>cmd({type:'controle190',id:'cherbourg',action:'secours'});
  const solde=await or();
  await aide();
  await aide();
  assert.equal(await or(),solde-15);
  const secours=await etat(0);
  assert.equal(secours.stabilite,97);
  assert.equal(secours.population,100);
  assert.equal(secours.secours,30);
  assert.equal(secours.aidePossible,false);
  assert.equal((await etat(30)).stabilite,97);
  await charger(archive);
  const long=await etat(40);
  assert.equal(long.trouble,2);
  assert.equal(long.population,89);
  await ev("pwSet('fra','ang','paix');true");
  const retour=await etat(1);
  assert.equal(retour.accalmie,1);
  assert.equal(retour.joursFront,55);
  assert.equal(retour.trouble,0);
  assert.equal((await etat(6)).joursFront,0);
  const sain=await etat(60);
  assert.equal(sain.stabilite,100);
  assert.equal(sain.population,100);
  assert.equal(sain.aidePossible,false);
  console.log('Influence, front persistant, secours, sauvegarde et retour à la normale vérifiés');
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
