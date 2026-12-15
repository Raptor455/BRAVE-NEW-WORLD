'use strict';
const {ouvrir,ecrire,sortie}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const assert=require('node:assert/strict');
const path=require('node:path');
// Trajet indépendant dans le jeu de référence avec les mêmes deux ordres et la
// même averse. Ni la trajectoire ni l'arrivée ne sont lues dans l'aperçu Godot.
function temoin(){
  const chefs=[];
  for(const [de,vers] of [['paris','rouen'],['lyon','paris']]){
    const a=S.armies.find(u=>u.side===ME()&&!u.g&&!u.ship&&u.at===NI[de]),n=N[NI[vers]];
    if(!order(a,n.x,n.y,n.i))throw Error('Ordre refusé');
    chefs.push(a);
  }
  const p=N[NI.paris];
  S.nav.storms=[{x:p.x,y:p.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  const mesures=[];
  for(let i=0;i<64*15&&chefs[0].legs.length;i++){
    if(i===12)S.nav.storms=[];
    const debut=performance.now();
    S.paused=false;tick(1/64);computeVis();S.paused=true;
    mesures.push(performance.now()-debut);
  }
  return {jour:S.day,mesures,troupes:chefs.map(a=>({id:a.id,nom:a.name,lieu:N[a.at]?.id||'',
    km:[a.x,a.y],hommes:Math.round(a.units.reduce((sum,u)=>sum+u.men,0))}))};
}
ouvrir(async api=>{
  const ref=await api.ev('('+temoin+')()');
  ecrire('ordre-web.json',ref);
  const natif=require(path.join(sortie,'ordre-godot.json'));
  assert.deepEqual(natif.erreurs,[]);
  assert.equal(natif.jours,ref.jour);
  for(const a of ref.troupes){
    const b=natif.troupes[a.id];
    assert.equal(b.lieu,a.lieu);
    assert.equal(b.hommes,a.hommes);
    assert.ok(Math.hypot(b.km[0]-a.km[0],b.km[1]-a.km[1])<1e-6);
  }
  console.log('Accord des deux armées',ref.jour,ref.troupes);
}).then(()=>ouvrir(async api=>{
  const jouer=await connecter(api);
  const depart=await jouer({type:'init'});
  const [id]=depart.chefs;
  assert.ok((await jouer({type:'ordre',id:9999,vers:'rouen'})).refus);
  assert.ok((await jouer({type:'ordre',id,vers:'madrid'})).refus);
  const marche=await jouer({type:'marche',id});
  const bande=marche.offres[0].id;
  const signe=await jouer({type:'signer',id,bande});
  assert.equal(signe.commission.id,bande);
  assert.equal(signe.or,depart.or-marche.offres[0].cout);
  assert.ok((await jouer({type:'signer',id,bande:marche.offres[1].id})).refus);
  await jouer({type:'ordre',id,vers:'rouen'});
  const etape=await jouer({type:'pas',n:52});
  const {partie}=await jouer({type:'sauver'});
  ecrire('sauvegarde-compagnies.json',JSON.parse(partie));
  await jouer({type:'reprise'});
  const retour=await jouer({type:'charger',partie});
  // Les champs JS indéfinis (prestige d'une compagnie non jouée) sont absents du JSON.
  assert.deepEqual(JSON.parse(JSON.stringify(etape.commission)),retour.commission);
  for(const k of ['jour','or'])assert.equal(etape[k],retour[k]);
  for(const a of etape.unites)assert.deepEqual(retour.unites.find(b=>b.id===a.id),a);
  console.log('Reprise des contrats, des effectifs et des ordres',signe.commission.nom,retour.or,retour.jour);
})).catch(e=>{console.error(e);process.exitCode=1});
