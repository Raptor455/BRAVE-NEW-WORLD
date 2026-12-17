'use strict';
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
ouvrir(async api=>{
  const cmd=await connecter(api);
  await api.ev("passerEnGodot(true,true);true");
  await cmd({type:'init'});
  const rapport=[];
  for(const pays of ['fra','ang','esp','hol','por']){
    await cmd({type:'depart',mode:'couronne',pays,difficulte:'normal'});
    const action=async (action,vue,opts={})=>(await cmd({type:'registres',action,vue,...opts})).registres;
    const avant=await api.ev('[S.tax||"norm",S.day,S.gold[ME()]]');
    const bilan=await action('ouvrir',0,{cle:'comptes'});
    assert.ok(bilan.regimes,bilan.motif||JSON.stringify(bilan).slice(0,150));
    assert.deepEqual(await api.ev('[S.tax,S.day,S.gold[ME()]]'),avant);
    const {bas,norm,haut}=bilan.regimes;
    assert.ok(bas.villes.length>0&&haut.recettes>=norm.recettes&&norm.recettes>=bas.recettes);
    assert.ok(bas.villes[0].cible>=haut.villes[0].cible);
    const signe=await action('signer',bilan.vue,{taux:'bas'});
    assert.equal(signe.actif,'bas');
    assert.equal((await action('signer',bilan.vue,{taux:'haut'})).attendre,true);
    const v=await action('signer',signe.vue,{taux:'inconnu'});
    assert.equal(v.actif,'bas');
    assert.equal(await api.ev('marches22.compte(ME(),marches22.calcul(marches22.moisSuivant(),marches22.present())).solde'),bas.solde);
    assert.equal(bas.recettes-bas.depenses,bas.solde);
    const carte=await action('localiser',v.vue,{ville:bas.villes[0].id});
    assert.ok(carte.situer);
    const archive=await cmd({type:'sauver'});
    assert.equal(JSON.parse(archive.partie).tax,'bas');
    rapport.push({pays,solde:[bas.solde,norm.solde,haut.solde],villes:norm.villes.length});
  }
  ecrire('comptes110.json',rapport);console.log(rapport);
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
