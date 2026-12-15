'use strict';
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const assert=require('node:assert/strict');
function voyage(){
  const a=S.armies.find(a=>a.id===1),via=N[NI.amiens],b=N[NI.rouen];
  if(!order(a,via.x,via.y,via.i))throw Error('Trajet fermé');
  const prolongement=plan({...a,x:via.x,y:via.y,legs:[],at:via.i,inG:false},b.x,b.y,b.i);
  a.legs.push(...prolongement.legs);
  a.target=b.i;
  const estimation=legsCost(a,a.x,a.y,a.legs);
  const vitesse=()=>legSpeed(a,'route',1,a.x,a.y);
  const variations=[[0,vitesse()]];
  let ecart=Infinity,dernier=vitesse();
  for(let i=0;i<64*24&&a.legs.length;i++){
    S.paused=false;tick(1/64);computeVis();S.paused=true;
    if(vitesse()!==dernier){
      dernier=vitesse();variations.push([S.day,dernier,foodDays(a),a.fat]);
    }
    ecart=Math.min(ecart,Math.hypot(a.x-via.x,a.y-via.y));
  }
  return {estimation,variations,proximite:ecart,position:[a.x,a.y],jour:S.day,ville:N[a.at]?.id};
}
ouvrir(async api=>{
  const cmd=await connecter(api);
  await cmd({type:'init'});
  const web=await api.ev('('+voyage+')()');
  console.log('Référence',web.jour,web.variations.slice(0,5),web.proximite);
  assert.ok(web.proximite<.3);
  await cmd({type:'reprise'});
  await api.ev('passerEnGodot();true');
  const ordre={type:'ordre',id:1,vers:'rouen',via:'amiens'};
  const r=await cmd(ordre);
  assert.ok(Math.abs(r.ordre.jours-web.estimation)<1e-6);
  let e=r;
  for(let i=0;i<24&&e.unites.find(u=>u.id===1).route.length;i++)e=await cmd({type:'pas',n:64});
  const u=e.unites.find(u=>u.id===1);
  const godot={jour:e.jour,position:u.km,ville:u.lieu,estimation:r.ordre.jours};
  ecrire('itineraires.json',{web,godot});
  console.log('Contrat Godot',godot);
  assert.equal(e.jour,web.jour);
  assert.deepEqual(u.km,web.position);
  assert.equal(u.lieu,'rouen');
  assert.equal(u.lieu,web.ville);
}).catch(e=>{console.error(e);process.exitCode=1});
