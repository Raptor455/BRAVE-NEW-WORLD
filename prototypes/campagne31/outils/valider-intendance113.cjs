'use strict';

const assert = require('node:assert/strict');
const {ouvrir} = require('./campagne.cjs');
const {connecter} = require('./simulation.cjs');
const {installer} = require('./intendance113.cjs');

function bilan(){
  const f=ME(),avant=S.gold[f], p=intendance113(111), a=intendance113(112), l=intendance113(113);
  for (const vue of [p,a,l]) {
    if(vue.indicateurs.length!==4 || !vue.selection || vue.actions.length>4 || vue.detail.length>340) throw Error(JSON.stringify(vue).slice(0,400));
  }
  const pret=intendance113(111,{action:'court'});
  const d=S.intendance113?.[f].dette;
  if (!d || S.gold[f]!==avant+d.capital) throw Error(pret.message);
  const jour=S.day;
  for(let i=1;i<=6;i++) {
    S.day+=30;
    mois113();
    const courant=S.gold[f];
    mois113();
    if (Math.abs(courant-S.gold[f])>0.001 || courant!==avant+d.capital-Math.min(d.mensuel*i,d.capital+d.interets)) throw Error('Double prélèvement');
  }
  S.day=jour;
  if (S.intendance113[f].dette || S.gold[f]!==avant-d.interets) throw Error('Dette résiduelle');
  return {f,or:avant,horizon:p.serie.length,fin:p.serie.at(-1),alerte:p.message,capital:d.capital,interets:d.interets,villes:a.lignes.length,depots:l.points.length};
}

function exercice(){
  const id='paris', f=ME(), n=N[NI[id]],t=townIncome(n),ordre=ordTarget(n);
  const action=(v,action)=>intendance113(v,{id,action});
  const fiscal=action(112,'taux');
  if (townIncome(n)<=t || ordTarget(n)>=ordre) throw Error(fiscal.detail+' '+fiscal.message+' '+ordTarget(n)+' '+ordre);
  const commerce=action(112,'commerce');
  if (!S.intendance113[f].local[id].commerce) throw Error(commerce.message);
  const mouvement=action(113,'chef');
  const a=S.armies.find(a=>a.side===f&&!a.g&&a.at===NI.lyon);
  a.food=0;
  const avant=S.dep[id].f;
  const envoi=action(113,'convoi');
  if(!(avant>S.dep[id].f && convsTo(a).length===1)) throw Error(mouvement.detail+' '+envoi.message);
  action(113,'auto');
  if(S.dep[id].auto!==a.id) throw Error('Auto');
  const travaux=intendance113(112,{id:'lyon',action:'agriculture'});
  if (!S.marches22.chantiers.lyon) throw Error(travaux.message);
  const solde=S.gold[f];
  intendance113(112,{id:'londres',action:'commerce'});
  if(S.gold[f]!==solde)throw Error('Commande périmée');
  if(travaux.message==='true') throw Error('Message de chantier');
  const depot=intendance113(113).lignes.find(l=>!S.dep[l.id]).id;
  intendance113(113,{id:depot,action:'depot'});
  if(S.dep[depot]?.f!==50 || S.gold[f]!==solde-30) throw Error('Création de dépôt');
  intendance113(111,{action:'long'});
  return [fiscal.detail,travaux.message,envoi.message,depot];
}

ouvrir(async api=>{
  const jeu=await connecter(api);
  await api.ev('passerEnGodot(true);('+installer+')();true');
  await jeu({type:'init'});
  for(const pays of ['ang','esp','hol','por','fra']){
    await jeu({type:'depart',mode:'couronne',pays,difficulte:'normal'});
    const stats=await api.ev('('+bilan+')()');
    assert.equal(stats.f,pays);
    assert.equal(stats.horizon,12);
    console.log(stats);
  }
  console.log(await api.ev('('+exercice+')()'));
  const {partie}=await jeu({type:'sauver'});
  const avant=JSON.parse(partie);
  assert.ok(avant.intendance113.fra.dette.solde>0);
  await jeu({type:'charger',partie});
  const apres=await api.ev('({d:S.intendance113,a:S.dep.paris.auto})');
  assert.deepEqual(apres.d,avant.intendance113);
  assert.equal(apres.a,avant.dep.paris.auto);
  const retard=await api.ev('S.gold.fra=0;S.day+=30;mois113();S.intendance113.fra.dette.retard');
  assert.equal(retard,avant.intendance113.fra.dette.mensuel);
  console.log('Archives, envois automatiques et impayés vérifiés.');
},{godot:true}).catch(e=>{console.error(e.stack.slice(0,1200));process.exitCode=1});
