'use strict';
// node prototypes/campagne31/outils/valider-expeditions116.cjs
// Copie locale du moteur, démarrage réel. Le scénario d'usure en tempête
// est préparé séparément pour éviter une attente météorologique aléatoire.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const {installer}=require('./expeditions116.cjs');
assert.equal(process.env.BNW_PROFIL_ISOLE,'oui','Utiliser un profil de test isolé.');
assert.ok(process.env.BNW_MESURES);
async function valider(api){
  const commander=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);S.paused=true;('+installer+')()');
  const depart=await commander({type:'init'});
  assert.equal(depart.pays,'fra');
  const registre=async(v,id='',action='')=>{
    const r=await ev('window.expeditions116('+v+','+JSON.stringify({id,action})+')');
    assert.equal(r.indicateurs.length,4);
    assert.ok(r.detail.length<=340&&r.actions.length<=4&&r.serie.every(Number.isFinite));
    for(const l of r.lignes)assert.ok(typeof l.id==='string'&&l.nom.length<=28&&l.texte.length<=56);
    for(const a of r.actions)assert.ok(a.nom.length<=25&&a.texte.length<=50);
    return r;
  };
  const appliquer=async(v,id,action)=>{
    const avant=await registre(v,id);
    assert.ok(avant.actions.some(a=>a.id===action),'Action absente '+action+' '+JSON.stringify(avant.actions));
    const apres=await registre(v,id,action);
    assert.doesNotMatch(apres.message,/refusé/);
    return apres;
  };
  const commerce=await registre(114);
  assert.ok(commerce.routes.length&&commerce.lignes.length);
  const flux=commerce.lignes[0].id;
  const ordre=commerce.actions.find(a=>a.id.startsWith('favoriser/')).id;
  await appliquer(114,flux,ordre);
  assert.equal(await ev('S.marches22.choix.fra.priorite'),ordre.split('/')[1]);
  await appliquer(114,'cour/por','embargo/por');
  assert.ok(await ev('cours23.ferme("fra","por")'));
  await appliquer(114,'cour/por','lever/por');
  assert.ok(!await ev('cours23.ferme("fra","por")'));
  const regiment=await registre(116),id=regiment.lignes[0].id;
  const avant=await ev('S.gold.fra');
  const exercice=regiment.actions.find(a=>a.id.startsWith('exercice/')).id;
  await appliquer(116,id,'nom');
  const instruit=await appliquer(116,id,exercice);
  const solde=avant-Number(exercice.split('/')[1]);
  assert.match(instruit.detail,/1 XP/);
  assert.match((await registre(116,id,exercice)).message,/refusé/);
  assert.match((await registre(116,'inconnu',exercice)).message,/refusé/);
  assert.equal(await ev('S.gold.fra'),solde);
  const marine=await registre(115),flotte=marine.lignes[0].id;
  await appliquer(115,flotte,'large');
  const initial=await commander({type:'sauver'});
  await appliquer(115,flotte,'separer/3');
  assert.equal(await ev('S.fleets.filter(f=>f.side==="fra"&&f.follow!=null).length'),1);
  assert.equal(await ev('S.fleets.filter(f=>f.side==="fra").reduce((s,f)=>s+shipsN(f),0)'),5);
  await commander({type:'charger',partie:initial.partie});
  assert.equal((await registre(116,id)).detail,instruit.detail);
  assert.equal(await ev('S.gold.fra'),solde);
  const cap=await appliquer(115,flotte,'cap/portroyal');
  assert.ok(await ev('S.fleets.find(f=>f.side==="fra").dest===NI.portroyal'));
  // Situation préparée. Un seul débit de service dans le mois, même après rechargement.
  const usure=await ev(`(()=>{
    const f=S.fleets.find(f=>f.side==="fra");
    S.day=30;S.nav.storms.push({x:f.x,y:f.y,r:34});
    const v=fSpeed(f);
    window.mois116();window.mois116();
    return [f.usure116,fSpeed(f)/v,f.journal116.length];
  })()`);
  assert.equal(usure[0],10);assert.ok(Math.abs(usure[1]-.9)<1e-9);assert.equal(usure[2],1);
  await commander({type:'charger',partie:initial.partie});
  await ev('S.fleets.find(f=>f.side==="fra").usure116=10');
  await appliquer(115,flotte,'reparer/5');
  assert.equal(await ev('S.gold.fra'),solde-5);
  assert.equal(await ev('S.fleets.find(f=>f.side==="fra").usure116'),0);
  const bilan={pays:depart.pays,jour:depart.jour,flux,ordre,flotte,cap:cap.detail,usure,id,exercice,solde};
  ecrire('expeditions116.json',bilan);
  console.log(bilan);
}
ouvrir(valider,{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
