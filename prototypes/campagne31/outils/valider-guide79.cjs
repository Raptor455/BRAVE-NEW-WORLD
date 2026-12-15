'use strict';
// Même graine et mêmes quarts de jour que le témoin historique du contrôle
// 1608. Les décisions passent toutes par le guide et les règles d'origine.
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const assert=require('node:assert/strict');
if(!process.env.BNW_MESURES)throw Error('Dossier de résultats requis.');
ouvrir(async api=>{
 const jeu=await connecter(api);
 await api.ev('passerEnGodot(true);true');
 const depart=await jeu({type:'depart',mode:'quebec',pays:'fra',difficulte:'facile'});
 assert.equal(depart.jour,482);
 function hiver(){
   let seed=16080703;
   const rng=Math.random;
   Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
   try{
     const journal=[];
     let g=window.quebec79();
     function faire(id){
       const a=g.actions.find(a=>a.id===id);
       if(!a)throw Error(id+' · '+JSON.stringify(g));
       g=window.quebec79({action:id,cout:a.cout,phase:g.etape,jour:g.jour});
       if(g.avis)throw Error(g.avis+' · '+id);
       journal.push({id,jour:S.day,or:S.gold.fra,etape:g.etape});
     }
     function avancer(fin,stop){
       while(!stop()&&!S.over&&S.day<fin){
         S.paused=false;tick(.25);
         if(S.cur)throw Error('Bataille imprévue');
         if(S.temoin.inn===1){
           g=window.quebec79();
           faire('don');
         }
         if(!$('modal').hidden&&!S.trc)closeModal();
       }
       S.paused=true;
       g=window.quebec79();
     }
     faire('choisir');faire('marcher');
     avancer(490,()=>!qcChamplain().legs.length);
     faire('fonder');faire('convoi');faire('offrir');
     avancer(565,()=>S.trc||qcTraite());
     if(S.trc)faire('accord');
     if(qcTraite()!=='inn')throw Error('Accord manquant');
     avancer(631,()=>S.day>=630);
     const glaces={jour:S.day,livre:S.temoin.liv,grains:qcVillages()[0].grain};
     avancer(725,()=>S.temoin.fin);
     return {journal,glaces,guide:g};
   }finally{Math.random=rng}
 }
 const r=await api.ev('('+hiver+')()');
 console.log(JSON.stringify(r));
 assert(r.glaces.livre>482&&r.glaces.livre<630);
 assert(r.guide.fin&&r.guide.etape===5&&r.guide.compagnons===18&&r.guide.partage===2&&!r.guide.famine);
 const copie=await jeu({type:'sauver'});
 const charge=await jeu({type:'charger',partie:copie.partie});
 assert.equal(charge.guide.fin,true);
 assert.equal(charge.guide.habitants,r.guide.habitants);
 ecrire('hiver-79.json',r);
},{godot:true}).catch(e=>{console.error(e.stack.slice(0,860));process.exitCode=1});
