'use strict';
// Banc hors ligne V64–66. Les échéances lointaines sont atteintes par
// positionnement à la date voulue et contrôle mensuel du jeu (bloc 162).
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {installer}=require('./buts.cjs');
async function essayer({ev}){
  await ev('('+installer+')()');
  const relire=()=>ev('buts64()');
  const agir=(action,generation)=>ev('buts64('+JSON.stringify({action,generation})+')');
  const depart=f=>ev("start1607('"+f+"','normal');$('mGo').click();S.paused=true;true");
  async function garder(nom){
    if(!process.env.BNW_FIXTURES)return;
    const partie=await ev('JSON.stringify(S)');
    const rep=process.env.BNW_FIXTURES;
    fs.mkdirSync(rep,{recursive:true});
    fs.writeFileSync(path.join(rep,nom+'.json'),partie);
  }
  const pays={};
  for(const f of ['fra','ang','esp','hol','por']){
    await depart(f);
    const avant=await ev('JSON.stringify(S)');
    const b=await relire(),s=await ev('suivi64()');
    assert.equal(b.pays,f);
    assert.equal(b.objectifs.length,5);
    assert.equal(b.rangs.length,5);
    assert.equal(b.rangs[b.rang-1].pays,f);
    assert.deepEqual(b.rangs.map(x=>x.score),await ev('butsRang().map(x=>x.score)'));
    assert.equal(b.score,await ev('butsScore(ME())'));
    assert.equal(b.faits,s.faits);
    assert.equal(s.score,b.score);
    assert.equal(s.jours,38200);
    assert.ok(b.objectifs.every(e=>e.potentiel>=b.score&&e.potentiel<=100));
    assert.equal((await agir('libre',b.generation)).ok,false);
    assert.equal(await ev('JSON.stringify(S)'),avant,'La lecture ne modifie pas la campagne');
    pays[f]={score:b.score,faits:b.faits,rang:b.rang};
  }
  assert.deepEqual(await ev('[44,45,69,70,84,85].map(butsVerdict)'),
    ['defaite','paix','paix','victoire','victoire','triomphe']);
  await depart('fra');
  await ev("setRel('fra','esp','guerre');capture(NI.paris,'esp');true");
  assert.equal((await relire()).capitale,360);
  await ev("S.day=330;butsMensuel(S.day);true");
  const peril=await relire();
  assert.equal(peril.capitale,30);
  await garder('capitale');
  await ev("capture(NI.paris,'fra');true");
  assert.equal((await relire()).capitale,-1);
  await ev("capture(NI.paris,'esp');S.day=690;butsMensuel(S.day);true");
  const perdu=await relire();
  assert.equal(perdu.raison,'capitale');
  assert.equal(perdu.verdict,'Défaite');
  assert.equal(perdu.poursuite,false);
  assert.equal((await agir('libre',perdu.generation)).ok,false);
  await garder('defaite');
  await depart('fra');
  await ev("for(const n of N)if(ownerN(n.i)==='fra'&&n.size>=1)S.own[n.id]='esp';S.day=30;butsMensuel(S.day);true");
  assert.equal((await relire()).raison,'plus');
  await depart('fra');
  await ev('S.day=BUTS_FIN-1;true');
  const veille=await relire();
  assert.equal(veille.jours,1);
  assert.ok(veille.alerte&&!veille.fin);
  await garder('veille');
  await ev('S.day=BUTS_FIN;butsMensuel(S.day);true');
  const utrecht=await relire();
  assert.equal(utrecht.raison,'1713');
  assert.ok(utrecht.poursuite&&utrecht.fin&&utrecht.jours===0);
  await garder('utrecht');
  assert.equal((await agir('libre',veille.generation)).ok,false);
  const libre=await agir('libre',(await relire()).generation);
  assert.ok(libre.ok&&libre.libre&&!libre.fin);
  assert.equal(libre.archive.score,utrecht.score);
  assert.equal((await agir('libre',libre.generation)).ok,false);
  await ev("S.day=38220;butsMensuel(S.day);true");
  assert.equal((await relire()).fin,false);

  await depart('fra');
  await ev("S.day=360;butsMensuel(S.day);S.own.lille='fra';S.day=720;butsMensuel(S.day);true");
  const histoire=await relire();
  assert.equal(histoire.courbe.length,2);
  assert.ok(histoire.courbe[1].scores.fra>histoire.courbe[0].scores.fra);
  await garder('annales');

  // Cas dirigé des cinq buts simultanés. Seules les possessions et les
  // alliances sont préparées. Le moteur évalue les buts et fait lui-même l'offre.
  const cinq=async()=>{
    await depart('fra');
    await ev(`for(const id of ['lille','dunkerque','besancon'])S.own[id]='fra';
      S.communautes=S.communautes||[];
      for(const [lon,lat,q] of [[-65,47,6],[-70,17,3],[-90,32,2]]){
        const [x,y]=laeaF(lon,lat);
        for(let i=0;i<q;i++)S.communautes.push({id:'essai'+S.communautes.length,side:'fra',x:x+i*5,y,pop:100});
      }
      S.ind=S.ind||{};S.ind.ptr=['hur','iro','inn','wam','pow'].map(f=>({p:'fra',f}));
      S.day=30;closeModal();butsMensuel(S.day);true`);
    const b=await relire();
    assert.equal(b.faits,5);
    assert.ok(b.offre&&!b.fin);
    return b;
  };
  const offre=await cinq();
  await garder('offre');
  const suite=await agir('poursuivre',offre.generation);
  assert.ok(suite.ok&&!suite.offre&&!suite.fin&&!suite.libre);
  assert.equal((await agir('conclure',suite.generation)).ok,false);
  const proposition=await cinq();
  const fin=await agir('conclure',proposition.generation);
  assert.ok(fin.ok&&fin.fin&&!fin.offre&&fin.poursuite);
  assert.equal(fin.verdict,'Triomphe');
  assert.equal((await agir('libre',fin.generation)).libre,true);
  const bilan={pays,capitale:peril.capitale,defaite:perdu.verdict,utrecht:utrecht.verdict,triomphe:fin.score};
  ecrire('buts64.json',bilan);
  console.log(bilan);
}
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)throw Error('Profil de test requis');
ouvrir(essayer,{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
