'use strict';
// Même parcours que controle_batailles.gd -- --campagne, par le protocole
// local du jeu. Aucun placement injecté, aucune relation ou date modifiée.
// La bataille n'est pas scénarisée. Le test accepte les deux vainqueurs.
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const {brancher}=require('./archives.cjs');

const essais=process.env.BNW_ARCHIVES_TEST||os.tmpdir();
fs.mkdirSync(essais,{recursive:true});
process.env.BNW_ARCHIVES_TEST=fs.mkdtempSync(path.join(essais,'siege-1607-'));

ouvrir(async api=>{
  const jeu=brancher(await connecter(api));
  await api.ev('passerEnGodot();S.paused=true;true');
  const campagne=async(type,options={})=>{
    const r=await jeu({type,...options});
    assert(!r.refus,r.refus);
    assert(!r.bataille?.erreur,r.bataille?.erreur);
    return r.bataille||r;
  };
  const jouer=(action,champs={})=>campagne('bataille',{action,...champs});
  const debut=await campagne('init'), ville=debut.lieux.find(n=>n.id==='chambery');
  const a=debut.unites.find(u=>u.commandable&&u.lieu==='lyon');
  assert.equal(a.nom,'Lesdiguières');
  assert.equal(debut.pays,'fra');assert.equal(debut.jour,0);
  assert.equal(ville.pays,'sav');
  const ordre={id:a.id,vers:ville.id};
  const {prevu}=await campagne('apercu',ordre);
  assert.equal(prevu.autorisation,'sav');assert.equal(prevu.hostile,false);
  assert((await jeu({type:'ordre',...ordre})).refus,'Frontière franchie sans confirmation');
  assert(!(await jouer('choix',{id:a.id})).siege);
  assert.equal((await jouer('siege',{confirmer:true})).mode,'exercice');
  await jouer('retour');
  await campagne('ordre',{...ordre,jour:prevu.jour,autorisation:prevu.autorisation});
  let r;
  for(let i=0;i<10;i++){
    r=await campagne('pas',{n:64});
    if(!r.unites.find(u=>u.id===a.id)?.route.length)break;
  }
  assert.equal(r.unites.find(u=>u.id===a.id).lieu,ville.id);
  assert.equal(r.date,prevu.arrivee);assert.equal(r.date,'6 mars 1607');
  const avant=await campagne('sauver'), auSiege=JSON.parse(avant.partie);
  assert.equal(auSiege.fac.sav.st,'guerre_fra');assert(auSiege.siege.chambery.shut);
  const {siege}=await jouer('choix',{id:a.id});
  assert.deepEqual(siege.forces,[4700,720]);assert(!siege.sortie);
  assert.equal((await jouer('siege')).mode,'exercice','Confirmation explicite requise');
  const rencontre=await jouer('siege',{confirmer:true});
  assert.equal(rencontre.mode,'terre');assert.deepEqual(rencontre.depart,siege.forces);
  assert.equal(rencontre.ennemi,'Garnison de Chambéry');
  let t=await jouer('ouvrir',{mode:'terre'});
  assert(!t.exercice&&t.place&&!t.place.defense&&t.place.postes.length>0);
  const place=t.place;
  await jouer('auto');
  for(let k=0;k<365&&!t.rapport;k++)t=await jouer('pas',{n:100});
  assert(t.rapport,'Résultat tactique manquant');
  const {win,campagne:effet}=t.rapport;
  assert.deepEqual(effet.avant,siege.forces);
  assert.notDeepEqual(effet.apres,siege.forces);
  const retour=await jouer('retour');
  const pays=win===0?'fra':'sav';
  function verifier(v){
    assert.equal(v.jour,r.jour);assert(!v.combat&&!v.arret);
    assert.equal(v.unites.find(u=>u.id===a.id)?.hommes||0,effet.apres[0]);
    assert.equal(v.proprietaires?.[ville.i]||ville.pays,pays);
  }
  verifier(retour);
  const point=await campagne('sauver');
  const s=JSON.parse(point.partie);
  if(win===0){
    assert.equal(s.own.chambery,'fra');assert(!s.siege.chambery);
    assert.equal(effet.apres[1],0);
  }
  assert((await campagne('pas',{n:1})).jour>r.jour);
  verifier(await campagne('charger',{partie:point.partie}));
  const copie=await campagne('exporter');
  assert.equal(copie.archive.jour,r.jour);
  const brut=JSON.parse(fs.readFileSync(path.join(process.env.BNW_ARCHIVES_TEST,copie.archive.fichier),'utf8'));
  assert.equal(brut.own.chambery,s.own.chambery);
  assert.equal(brut.fac.sav.st,s.fac.sav.st);
  assert.deepEqual(brut.armies.find(u=>u.id===a.id)?.units,s.armies.find(u=>u.id===a.id)?.units);
  // Alternative légitime depuis le point du siège. Déléguer une rencontre
  // doit aussi la clore et laisser le joueur poursuivre la campagne.
  await campagne('charger',{partie:avant.partie});
  assert((await jouer('choix',{id:a.id})).siege);
  assert.equal((await jouer('siege',{confirmer:true})).mode,'terre');
  const rapide=await jouer('deleguer');
  assert(!rapide.combat&&!rapide.arret&&rapide.jour===r.jour);
  const bilan={date:r.date,jour:r.jour,km:prevu.km,siege,place,temps:t.temps,
    rapport:t.rapport,pays,export:copie.archive.format,delegation:rapide.proprietaires?.[ville.i]||ville.pays};
  ecrire('siege-campagne.json',bilan);
  console.log(bilan);
}).catch(e=>{console.error(String(e.stack||e).slice(0,1400));process.exitCode=1});
