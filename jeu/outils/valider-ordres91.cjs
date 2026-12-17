'use strict';
// Les cinq départs de la campagne en contexte hors ligne. Ces vérifications
// portent sur les commandes, sans intervenir sur les résultats des batailles.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)throw Error('Profil de contrôle requis');
ouvrir(async api=>{
  const jeu=await connecter(api);
  await api.ev('passerEnGodot(true,true);true');
  await jeu({type:'init'});
  const bilan=[];
  const jouer=async(action,donnees={})=>{
    const r=await jeu({type:'bataille',action,...donnees});
    assert(!r.refus&&!r.bataille?.erreur,r.refus||r.bataille?.erreur);
    return r.bataille;
  };
  for(const pays of ['ang','esp','hol','por','fra']){
    const e=await jeu({type:'depart',mode:'couronne',pays,difficulte:'normal'});
    assert.equal(e.pays,pays);
    const id=e.chefs[0];
    const offre=await jouer('choix',{id});
    assert.equal(offre.mode,'exercice');
    const note={pays,terre:offre.terre,mer:offre.mer};
    assert(note.terre&&note.mer);
    assert.notEqual(note.terre[0],note.terre[2]);
    assert.notEqual(note.mer[0],note.mer[2]);
    // Ces deux exercices étaient ceux où le pays adverse par défaut
    // pouvait initialement se confondre avec celui choisi au lancement.
    if(pays==='esp'||pays==='ang'){
      const mode=pays==='ang'?'mer':'terre';
      const t=await jouer('ouvrir',{mode});
      assert.equal(t.exercice,true);
      assert.notEqual(t.pays[0],t.pays[1]);
      note.combat=t.pays;
      if(mode==='terre'){
        const carre=t.pieces.find(p=>!p[2]&&p[13]&&(p[13][0]&1));
        assert(carre);
        const invalide=await jouer('ordre',{cle:'ps:salve',ids:[-99,'x']});
        assert.deepEqual(invalide.pieces.map(p=>p[13]),t.pieces.map(p=>p[13]));
        const ordre=await jouer('ordre',{cle:'ps:salve',ids:[carre[0]],alt:true});
        assert(ordre.pieces.some(p=>p[0]===carre[0]&&p[13][1]==='salve'));
        for(const p of ordre.pieces)if(p[2])assert.equal(p[13],null);
        const groupe=t.pieces.filter(p=>p[1]===carre[1]),ids=groupe.map(p=>p[0]);
        await jouer('ordre',{cle:'ps:salve',ids});
        const retenue=await jouer('ordre',{cle:'ps:cycle',ids});
        const membres=retenue.pieces.filter(p=>p[1]===carre[1]);
        assert(membres.every(p=>p[13][1]===((p[13][0]&1)?'hold':'roul')));
        note.ordre='ps:salve';
      }
    }
    assert.equal((await jouer('retour')).phase,'ferme');
    assert.equal(await api.ev('S.day'),0);
    bilan.push(note);
    console.log(note);
  }
  ecrire('couronnes91.json',bilan);
},{godot:true}).catch(e=>{console.error(e.stack.slice(0,560));process.exitCode=1});
