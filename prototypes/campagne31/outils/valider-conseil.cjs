'use strict';

// Contrôle hors ligne sur deux profils éphémères. Le premier utilise les
// fenêtres du jeu de référence, le second les commandes du Conseil Godot.
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const {ouvrir,sortie,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const jouer=(ev,fn)=>ev('('+fn+')()');

function figerTirages(){
  const initial=tick;
  let seed=371607;
  tick=function(...args){
    const rng=Math.random;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{return initial.apply(this,args)}finally{Math.random=rng}
  };
}
function bilan(){
  const f=ME(), M=marches22, x=conseil30.etat(f), A=M.present();
  const prevision=M.compte(f,M.calcul(M.moisSuivant(),A));
  return JSON.stringify({
    jour:S.day,or:S.gold[f],solde:prevision.solde,
    gouvernement:x,paris:conseil30.local(N[NI.paris],f),
    marche:M.choix(A,f),chantiers:A.chantiers,commerce:A.pays[f],dernier:A.jour,
    accord:cours23.traite(f,'ang'),villes:Object.values(A.villes).filter(v=>v.side===f)
  });
}
// Déclencher la clôture normale avec une succession contestée et un niveau
// élevé de fronde. Cette situation fabriquée est réservée à ce test.
function crise(){
  const x=conseil30.lire(ME());
  x.candidat='';x.releve=2;x.paix=25;x.complot=97;x.ordres=[25,45,40];
  S.day=60;conseil30.clore(60);
  return !!x.crise&&!!x.guerre;
}

async function temoin({ev,page}){
  page.setDefaultTimeout(14000);
  const resultat=[];
  const relever=async()=>resultat.push(JSON.parse(await jouer(ev,bilan)));
  const photo=async nom=>{
    await page.mouse.move(2,2);
    await page.screenshot({path:path.join(sortie,'web-conseil-'+nom+'.png')});
  };
  const ouvrirVue=id=>ev("$('"+id+"').click();true");
  const clic=selecteur=>page.locator(selecteur).click();
  const conseil=async(onglet,cle,id,avant)=>{
    await clic('#interieur30 nav [data-page30="'+onglet+'"]');
    if(id)await page.selectOption('#lieu30',id);
    if(avant)await photo(avant);
    await clic('#interieur30 [data-acte30="'+cle+'"]');
    await relever();
  };
  await ev('centerOn(N[NI.paris].x,N[NI.paris].y,3);reveillerCarte();true');
  await page.waitForTimeout(1400);
  await page.waitForFunction(()=>window.__essai31(
    '!cameraCarte.fondu&&!cameraCarte.incomplete&&!cameraCarte.rapide&&!cameraCarte.raccord&&!MD_DIRTY.length'));
  await relever();
  await ouvrirVue('bMarches22');
  await page.waitForSelector('#bourse22');
  await photo('finances');
  await clic('#bourse22 [data-act=edit][data-valeur=reserve]');
  await relever();
  await clic('#bourse22 [data-act=page][data-valeur=villes]');
  await clic('#bourse22 [data-act=ville][data-id=paris]');
  await clic('#bourse22 [data-act=priorite]');
  await relever();
  await clic('#bourse22 [data-act=projet][data-g="0"]');
  await photo('marches');
  await clic('#bourse22 [data-act=batir]');
  await relever();
  await clic('#bourse22 #mClose');
  await ouvrirVue('bConseil30');
  await conseil('etats','loi1');
  await photo('etats');
  await conseil('province','ble','paris');
  await conseil('colonie','assemblee');
  await conseil('armee','reserve','1');
  await conseil('maison','direct');
  await conseil('agents','espion');
  await photo('agents');
  await clic('#interieur30 #dip30');
  await clic('#ch23 [data-pays=ang]');
  await clic('#ch23 nav [data-choix=traites]');
  await clic('#ch23 [data-choix=proposer]');
  await relever();
  await clic('#ch23 #mClose');
  await jouer(ev,figerTirages);
  await jouer(ev,()=>{
    for(let n=0;n<30*64;n++){
      S.paused=false;tick(1/64);computeVis();S.paused=true;
      if(S.cur||S.over||NAVQ.length)throw Error('Clôture interrompue');
    }
    return true;
  });
  await relever();
  assert.ok(await jouer(ev,crise));
  await ouvrirVue('bConseil30');
  await conseil('agents','paix','0','crise-test');
  await conseil('maison','regence',null,'regence-test');
  return resultat;
}

async function natif(api){
  const {ev}=api;
  const resultat=[],delais=[];
  const relever=async()=>resultat.push(JSON.parse(await jouer(ev,bilan)));
  const requete=await connecter(api);
  await ev('passerEnGodot();S.paused=true;true');
  await requete({type:'init'});
  const lire=async(cmd={})=>{
    const debut=performance.now();
    const r=await requete({type:'conseil',...cmd});
    delais.push(Math.round(performance.now()-debut));
    assert.equal(r.or,r.conseil.or);
    return r.conseil;
  };
  const depart=await ev('JSON.stringify(S)');
  let q=await lire();
  assert.ok(await ev('JSON.stringify(S)')===depart,'Consultation sans effet');
  assert.equal(q.or,700);
  assert.equal(q.marches.length,20);
  assert.equal(q.cours.length,6);
  assert.ok(!q.agents[0].sous.includes('Bourgeoisie'));
  const signer=async a=>{
    assert.ok(a&&a.numero>=0,JSON.stringify(a));
    const commande={acte:a.numero,generation:q.generation};
    let apercu;
    if(a.nom==='Moulins'||a.nom.startsWith('Donner la priorité')){
      const avant=await ev('JSON.stringify(S)');
      ({apercu}=(await requete({type:'conseil',generation:q.generation,apercu:a.numero})).conseil);
      assert.ok(await ev('JSON.stringify(S)')===avant,'Simulation du marché sans effet');
    }
    q=await lire(commande);
    if(apercu){
      const local=q.marches.find(v=>v.id==='paris');
      assert.equal(q.solde,apercu.solde);
      for(const k of ['prod','besoin','stock','prix','manque'])assert.deepEqual(local[k],apercu.ville[k]);
    }
    assert.ok(q.ok,q.avis);
    await relever();
    return commande;
  };
  const choisir=(page,id)=>id?q[page].find(c=>c.id===id):q[page][0];
  const acte=(page,debut,id)=>signer(choisir(page,id).actes.find(a=>a.nom.startsWith(debut)));
  await relever();
  const edits=q.finances.edits.map(a=>({edit:a.edit,solde:a.solde,reserve:a.reserve}));
  await signer(q.finances.edits.find(a=>a.edit==='reserve'));
  await acte('marches','Donner','paris');
  const ancien=await acte('marches','Moulins','paris');
  q=await lire(ancien);
  assert.ok(!q.ok&&q.or===640,'Pas de double dépense');
  await acte('etats','Accorder · Dîme');
  assert.ok(q.etats[0].actes.every(a=>a.numero<0),'Un acte par rubrique et par mois');
  assert.equal(choisir('province','paris').actes[1].cout,9);
  await acte('province','Financer','paris');
  await acte('colonie','Assemblée');
  await acte('armee','Magasins','1');
  await acte('maison','Investir la ligne');
  await acte('agents','Recouper');
  assert.ok(q.agents[0].sous.includes('Bourgeoisie'));
  await acte('cours','Accord commercial','ang');
  assert.equal(q.or,572);
  await jouer(ev,figerTirages);
  for(let i=0;i<30;i++){
    const r=await requete({type:'pas',n:64});
    assert.equal(r.jour,i+1);
  }
  await relever();
  q=await lire();
  assert.ok(q.dernier?.echanges.length>0&&q.etats[0].actes.some(a=>a.numero>=0));
  const {partie}=await requete({type:'sauver'});
  assert.ok(await jouer(ev,crise));
  q=await lire();
  assert.ok(q.alertes.agents&&q.alertes.maison);
  const copie=await requete({type:'sauver'});
  ecrire('conseil-crise-test.json',{schema:1,partie:copie.partie,centre:[0,0],zoom:3,choix:1,journal:[]});
  await acte('agents','Accorder une paix');
  await acte('maison','Négocier la fin');
  assert.ok(!q.alertes.agents&&!q.alertes.maison);
  await requete({type:'charger',partie});
  assert.deepEqual(JSON.parse(await jouer(ev,bilan)),resultat[11],'Reprise des décisions du mois');
  ecrire('conseil-mesures.json',{edits,delais});
  return resultat;
}

(async()=>{
  fs.mkdirSync(sortie,{recursive:true});
  const web=await ouvrir(temoin);
  ecrire('conseil-web.json',web);
  const godot=await ouvrir(natif);
  ecrire('conseil-liaison.json',godot);
  assert.equal(web.length,14);
  assert.deepEqual(godot,web);
  console.log('Accord complet de la liaison avec le jeu en 14 étapes',web.map(b=>[b.jour,b.or,b.solde]));
})().catch(e=>{console.error(e);process.exitCode=1});
