'use strict';
// Parcours de campagne isolée. Les placements et contacts de contrôle sont
// injectés depuis le test et ne sont pas des commandes exposées au joueur.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

ouvrir(async api=>{
  const jeu=await connecter(api), {ev}=api;
  await ev('passerEnGodot();S.paused=true;true');
  const depart=await jeu({type:'init'}), journal=[];
  const jouer=async(action,opts={})=>{
    const r=await jeu({type:'bataille',action,...opts});
    assert(!r.refus,r.refus);assert(!r.bataille?.erreur,r.bataille?.erreur);
    return r.bataille||r;
  };
  const bilan=()=>ev('JSON.stringify([S.day,S.gold,S.armies,S.fleets,S.cur,NAVQ.length])');
  const armee=depart.chefs[0];
  for(const exercice of [true,false])for(const mode of ['terre','mer']){
    const mer=mode==='mer';
    if(!exercice)await jeu({type:'reprise'});
    const avant=await bilan();
    let choix;
    if(exercice)choix=await jouer('choix',{id:armee});
    else{
      if(mer)await ev(`(()=>{
        const f=S.fleets.find(a=>a.side==='fra'),e=S.fleets.find(a=>a.side==='ang');
        setRel('fra','ang','guerre');
        e.x=f.x;e.y=f.y-1;f.inG=e.inG=false;f.at=e.at=null;
      })()`);
      else await ev(`(()=>{
        const a=S.armies.find(a=>a.id===1),e=S.armies.find(a=>a.id===8);
        setRel('fra','esp','guerre');
        a.x+=12;a.y-=15;e.x=a.x;e.y=a.y-1;a.inG=e.inG=false;a.at=e.at=null;
      })()`);
      choix=(await jeu({type:'pas',n:1})).bataille;
      assert.equal(choix.mode,mode);
    }
    assert.equal(choix.phase,'choix');
    const t=await jouer('ouvrir',{mode});
    assert.equal(t.exercice,exercice);
    const u=t.pieces.find(p=>!p[2]), m=t.pieces.filter(p=>!p[2]&&p[1]===u[1]);
    assert(u && m.length>1);
    assert.equal(t.depart[0],mer?5:6548);
    if(!mer)assert(t.sol.length>2000);
    const ids=mer?[u[1]]:m.map(p=>p[0]);
    let v=await jouer('ordre',{ids,cle:'ligne'});
    assert(v.pieces.filter(p=>p[1]===u[1]).every(p=>p[10]==='ligne'));
    v=await jouer('ordre',{ids,cle:'marche',x:u[3]-70,y:u[4]-60});
    assert.deepEqual(await jeu({type:'sauver'}),{schema:1,refus:'Une bataille est en cours.'});
    assert((await jouer('auto')).auto);
    let k=0;
    do{v=await jouer('pas',{n:100})}while(!v.rapport&&++k<365);
    assert(v.rapport,'Pas de fin tactique');
    const {reste,prises,campagne}=v.rapport;
    assert(reste.every((n,i)=>n>=0&&n<=t.depart[i]));
    if(!exercice){
      assert.deepEqual(campagne.avant,t.depart);
      if(mer)assert.deepEqual(campagne.apres,reste.map((n,i)=>n+prises[i]));
      else assert(campagne.apres.every((n,i)=>n>=0&&n<=reste[i]+1));
      assert.notDeepEqual(campagne.apres,t.depart);
      assert.deepEqual((await jouer('pas',{n:1})).rapport,v.rapport);
    }
    const suite=await jouer('retour');
    if(exercice){
      assert.equal(suite.phase,'ferme');assert.equal(await bilan(),avant);
    }else{
      assert.equal(suite.combat,false);
      assert.equal(suite.jour,depart.jour+1/64);
      if(!mer)assert.equal(suite.unites.find(x=>x.id===armee)?.hommes||0,campagne.apres[0]);
      const copie=await bilan();await jouer('retour');
      assert.equal(await bilan(),copie,'Double décompte');
      const point=await jeu({type:'sauver'});
      const charge=JSON.parse(point.partie);
      assert.equal(charge.cur,null);
      assert.deepEqual(charge.armies,await ev('JSON.parse(JSON.stringify(S.armies))'));
      assert.deepEqual(charge.fleets,await ev('JSON.parse(JSON.stringify(S.fleets))'));
    }
    const entree={mode,exercice,date:t.date,lieu:t.titre,pays:t.pays,depart:t.depart,temps:Math.round(v.temps),...v.rapport};
    journal.push(entree);console.log(entree);
  }
  const avance=await jeu({type:'pas',n:1});
  assert(avance.jour>0);
  await jeu({type:'reprise'});
  const patron=(await jeu({type:'atelier'})).atelier.brouillon;
  const modele=(await jeu({type:'modele',brouillon:{...patron,train:'levee'}})).atelier.brouillon;
  let r=await jeu({type:'lever',ville:'paris',modele:modele.id});
  assert.equal(r.levees[0].jours,15);
  for(let i=0;i<25&&r.levees.length;i++)r=await jeu({type:'pas',n:64});
  assert.equal(r.jour,15);
  await jouer('choix',{id:armee});
  const t=await jouer('ouvrir',{mode:'terre'});
  const groupe=Object.values(t.groupes).find(g=>g[2]&&g[1]===modele.name);
  assert.equal(t.depart[0],7748);
  assert(groupe&&t.planches[groupe[3]].drapeau);
  console.log('Levée transmise',groupe[0],t.date,t.depart[0]);
  await jouer('retour');
  ecrire('retours-batailles.json',journal);
}).catch(e=>{console.error(String(e.stack||e).slice(0,1100));process.exitCode=1});
