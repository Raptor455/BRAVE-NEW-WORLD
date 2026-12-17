'use strict';
// Contrôle hors ligne, sans accès au profil du joueur.
const assert=require('node:assert/strict');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
ouvrir(async api=>{
  if(process.argv.includes('--photos')){
    // Même état de départ, même modèle des Gardes françaises et même fenêtre.
    const fs=require('node:fs'),path=require('node:path'),{sortie}=require('./campagne.cjs');
    fs.mkdirSync(sortie,{recursive:true});
    await api.ev("centerOn(N[NI.paris].x,N[NI.paris].y,3);reveillerCarte();true");
    await api.page.waitForFunction(()=>window.__essai31("!cameraCarte.incomplete&&!cameraCarte.lot&&!cameraCarte.fondu&&!MD_DIRTY.length"));
    await api.ev("openWorkshop();wsD=wsSerie('fra',0);renderWorkshop();true");
    await api.page.locator('#wSave').waitFor();
    await api.page.screenshot({path:path.join(sortie,'avant-atelier.png')});
    await api.page.locator('[data-page=collection]').click();
    await api.page.mouse.move(2,2);
    await api.page.screenshot({path:path.join(sortie,'avant-collection.png')});
    await api.ev("closeModal();true");
  }
  const jouer=await connecter(api);
  await api.ev('passerEnGodot();true');
  const faire=(type,options={})=>jouer({type,...options});
  const debut=await faire('init');
  assert.deepEqual(debut.chefs,[1,2,3]);
  assert.match(debut.unites.find(u=>u.id===3).nom,/Champlain/);
  const id=debut.chefs[0],second=debut.chefs[1];
  const force=(etat,id)=>etat.unites.find(u=>u.id===id);
  assert.equal(force(debut,id).rangs.length,8);
  assert.equal(force(debut,second).rangs.length,5);
  assert.ok(Object.values(debut.miniatures).every(p=>p.png.startsWith('iVBOR')));
  const {atelier:a}=await faire('atelier');
  assert.equal(a.livrees.length,12);
  assert.equal(a.stats.men,1200);
  assert.equal(a.stats.days,20);
  assert.equal(a.stats.mor,90);
  assert.equal(a.stats.cost,55);
  assert.equal(a.besoin,'1 fer');
  assert.ok(!a.depots.find(d=>d.id==='paris').motif);
  const pays=Object.keys(a.choix.pays);
  let nb=0;
  for(const p of pays){
    const {atelier}=await faire('atelier',{pays:p,memeTenue:true});
    assert.equal(atelier.patrons.length,8);
    assert.ok(atelier.patrons.every(m=>m.d.base in a.choix.base&&m.drapeau.startsWith('iVBOR')));
    nb+=atelier.patrons.length;
  }
  assert.equal(nb,56);
  for(const base of Object.keys(a.choix.base)){
    const {atelier}=await faire('atelier',{brouillon:{...a.brouillon,base}});
    assert.ok(atelier.figurines.png.startsWith('iVBOR'));
  }
  assert.ok((await faire('modele',{brouillon:{base:'tercio'}})).refus);
  const brouillon={...a.brouillon,...a.livrees[3].teintes,train:'levee',name:'Les Gardes de Seine'};
  const {atelier:engage}=await faire('modele',{brouillon,defile:true});
  assert.ok(engage.defile.startsWith('iVBOR'));
  const modele=engage.brouillon.id;
  assert.ok(modele);
  const doublon=await faire('modele',{brouillon});
  assert.equal(doublon.atelier.modeles.length,1);
  assert.match(doublon.atelier.avis,/déjà/);
  assert.ok((await faire('lever',{ville:'madrid',modele})).refus);
  const levee=await faire('lever',{ville:'paris',modele});
  assert.equal(levee.or,debut.or-44);
  assert.equal(levee.levees[0].jours,15);
  assert.equal(await api.ev('S.popRes.paris'),1200);
  assert.ok((await faire('lever',{ville:'paris',modele})).refus);
  const renfort=await faire('lever',{ville:'rouen',modele});
  assert.equal(renfort.or,debut.or-88);
  assert.equal(renfort.levees.length,2);
  const {atelier:revision}=await faire('modele',{brouillon:{...engage.brouillon,train:'vet'}});
  assert.notEqual(revision.brouillon.id,modele);
  assert.equal(revision.stats.mor,100);
  assert.equal(revision.stats.days,30);
  assert.ok(revision.depots.find(d=>d.id==='brest').motif);
  assert.ok((await faire('lever',{ville:'brest',modele:revision.brouillon.id})).refus);
  const {partie}=await faire('sauver');
  const archive=JSON.parse(partie);
  assert.equal(archive.q.paris.ds,modele);
  assert.equal(archive.q.rouen.ds,modele);
  assert.ok(archive.designs.find(d=>d.id===modele).del);
  await faire('reprise');
  const reprise=await faire('charger',{partie});
  assert.deepEqual(reprise.levees,renfort.levees);
  let etat=reprise;
  for(let i=0;i<15;i++)etat=await faire('pas',{n:64});
  assert.equal(etat.jour,15);
  assert.equal(force(etat,id).hommes,force(debut,id).hommes+1200);
  assert.equal(etat.chefs.length,4);
  const nouveau=etat.chefs[3];
  assert.equal(force(etat,nouveau).lieu,'rouen');
  assert.equal(force(etat,nouveau).hommes,1200);
  const cle='fra/mousquet/'+modele;
  assert.ok(force(etat,id).rangs.includes(cle));
  assert.ok(etat.miniatures[cle].drapeau.startsWith('iVBOR'));
  const donnees=await api.ev('u3D(S.armies.find(a=>a.at===NI.paris&&!a.g).units.find(u=>u.d==='+modele+'))');
  assert.equal(donnees.gear.train,'levee');
  assert.equal(donnees.moraleDelta,-10);
  assert.equal(donnees.gear.veste,brouillon.veste);
  const ordres=[[id,'amiens'],[second,'orleans'],[nouveau,'paris']];
  for(const [id,vers] of ordres)assert.equal((await faire('ordre',{id,vers})).ordre.vers,vers);
  const marches=await faire('pas',{n:32});
  assert.ok(!marches.miniatures);
  for(const [id,vers] of ordres){
    const u=force(marches,id);
    assert.equal(u.vers,vers);
    assert.notDeepEqual(u.km,force(etat,id).km);
  }
  const fichier=(await faire('sauver')).partie;
  await faire('reprise');
  const retour=await faire('charger',{partie:fichier});
  assert.deepEqual(retour.chefs,etat.chefs);
  for(const [id] of ordres)assert.deepEqual(force(retour,id),force(marches,id));
  const rapport={scenario:1607,pays:'fra',patrons:nb,corps:Object.keys(a.choix.base).length,modele:donnees.name,
    formation:levee.levees[0],cout:debut.or-levee.or,regiments:force(etat,id).regiments,
    date:etat.date,chefs:etat.chefs,commandements:ordres.map(([id])=>force(marches,id).nom)};
  await faire('reprise');
  const offres=await faire('marche',{id});
  const bande=offres.offres[0].id;
  assert.ok((await faire('signer',{id,bande,duree:60})).refus);
  const long=await faire('signer',{id,bande,duree:90});
  assert.equal(long.or,offres.or-offres.offres[0].cout90);
  assert.equal(long.commission.duree,90);
  assert.equal(long.service.chef,'Sully');
  assert.ok((await faire('signer',{id,bande:offres.offres[1].id})).refus);
  const rupture=await faire('rompre',{id,bande});
  assert.equal(rupture.or,offres.or);
  assert.equal(rupture.commission,null);
  assert.ok((await faire('rompre',{id,bande})).refus);
  const rhone=await faire('marche',{id:second});
  const guet=rhone.offres.find(x=>x.km===0);
  const court=await faire('signer',{id:second,bande:guet.id});
  assert.equal(court.commission.duree,30);
  for(let i=0;i<15;i++)etat=await faire('pas',{n:64});
  assert.equal(etat.commission.verse,guet.cout/2);
  const suite=await faire('rompre',{id:second,bande:guet.id});
  assert.equal(suite.or,etat.or+guet.cout/2);
  rapport.contrats=[{nom:long.commission.nom,jours:90,reserve:long.commission.prime,retour:rupture.or-long.or},
    {nom:guet.nom,jours:30,reserve:guet.cout,verse:etat.commission.verse,retour:suite.or-etat.or}];
  ecrire('validation-armees.json',rapport);
  console.log(rapport);
}).catch(e=>{console.error(e);process.exitCode=1});
