'use strict';
// Campagne hors ligne, escadre de départ de Brest. Aucun téléportage ni
// modification de la route ou des réserves pendant la traversée.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
async function traversee(api){
  const jouer=await connecter(api);
  await api.ev(`passerEnGodot(true,true);S.paused=true;
    (()=>{let g=16070301;Math.random=()=>((g=(Math.imul(1664525,g)+1013904223)>>>0)/4294967296)})();true`);
  const init=await jouer({type:'init'});
  const destination=init.lieux.find(n=>n.id==='portroyal');
  assert.ok(destination.port&&destination.pays==='fra');
  const navire=init.flottes.find(f=>f.moi&&f.port==='brest');
  const id=navire.id,port=destination.id;
  const suivre=r=>r.flottes.find(f=>f.moi&&f.id===id);
  const ordre=(ordre,options={})=>jouer({type:'marine',id,ordre,...options});
  const catalogue=(await ordre('ports')).escales.ports;
  const poc=catalogue.find(e=>e.id===port);
  assert.ok(poc.cote&&poc.large&&poc.large.jours<poc.cote.jours);
  assert.equal(navire.soute,await api.ev('NAVH.soute'));
  let prevu;
  for(const mode of ['cote','large']){
    if(mode!==navire.mode)await ordre(mode);
    const r=await ordre('apercu',{port});
    prevu=r.voyage;
    assert.equal(suivre(r).route.length,0);
    // La nomination d'un amiral à l'ouverture du panneau d'origine peut
    // modifier la vitesse de l'escadre sans changer le tracé.
    const vitesse=await api.ev('fSpeed(S.fleets.find(f=>f.id==='+id+'))');
    assert.ok(Math.abs(prevu.jours-prevu.km/vitesse)<1e-6);
    assert.equal(prevu.km,poc[mode].km);
    assert.ok(prevu.route.length>1&&prevu.km>5000);
    const etapes=await api.ev("fleetLegsTo(S.fleets.find(f=>f.id==="+id+"),...N[NI.portroyal].anch).length");
    assert.equal(prevu.route.length,etapes);
  }
  const projection=await api.ev("(()=>{const f=S.fleets.find(f=>f.id==="+id+");return traverseeJours([f.x,f.y],N[NI.portroyal].anch,S.day,f)})()");
  if(prevu.saison!=null)assert.equal(prevu.saison,projection);
  console.log('Prévisions au départ',prevu.jours,projection);
  const cap=suivre(await ordre('cap',{port}));
  assert.equal(cap.destination,port);
  assert.deepEqual(cap.route,prevu.route);
  const t={scenario:1607,pays:'fra',port,parcours:prevu,projection,cote:poc.cote,navires:cap.nombre,cale:cap.soute,jours:[],rencontres:[]};
  // Relevés quotidiens de l'escadre dans la simulation (64 pas par jour).
  for(let i=0;i<100;i++){
    let r=await jouer({type:'pas',n:64});
    while(r.bataille){
      assert.ok(t.rencontres.length<15,'Bataille non résolue');
      t.rencontres.push({date:r.bataille.date,mode:r.bataille.mode});
      r=await jouer({type:'bataille',action:'deleguer'});
    }
    assert.ok(r.flottes,r.refus||'État après la rencontre');
    const f=suivre(r);
    assert.ok(f,'Escadre absente de la vue mondiale');
    t.jours.push({jour:r.jour,port:f.port,km:f.km,segments:f.route.length,eau:f.eau,soute:f.soute,navires:f.nombre});
    if(f.port===port||r.arret)break;
    if(!f.route.length||f.destination!==port)break;
  }
  ecrire('traversee.json',t);
  assert.equal(t.jours.at(-1).port,port,'Arrivée à Port-Royal');
  assert.ok(Math.min(...t.jours.map(d=>d.soute))<navire.soute,'Consommation de la cale en haute mer');
  assert.ok(Math.hypot(...t.jours.at(-1).km.map((n,i)=>n-destination.km[i]))<5);
  console.log({ports:catalogue.length,km:prevu.km,dureeEstimee:prevu.jours,arrivee:t.jours.at(-1),rencontres:t.rencontres,caleMin:Math.min(...t.jours.map(d=>d.soute))});
}
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)throw Error('Profil isolé requis');
ouvrir(traversee,{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
