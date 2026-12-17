'use strict';
// Studio BNW, profil éphémère et carte hors ligne uniquement.
const assert=require('node:assert/strict');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)
  throw Error('Profil isolé et dossier de mesures obligatoires');
process.env.BNW_EXERCICE190='oui';
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

ouvrir(async api=>{
  const cmd=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const debut=await cmd({type:'depart',pays:'fra',mode:'couronne',difficulte:'normal'});
  const sauver=async()=>(await cmd({type:'sauver'})).partie;
  const charger=async partie=>{
    const r=await cmd({type:'charger',partie});
    assert.ok(r.unites,r.refus);
    return r;
  };
  const mission=(action,region='normandie',id=1)=>cmd({type:'mission200',action,region,id});
  const unite=r=>r.unites.find(u=>u.id===1);
  const fiche=r=>r.missions200?.[1];
  const chef='S.armies.find(a=>a.id===1)';
  const position=()=>ev('['+chef+'.x,'+chef+'.y]');
  const donnees=JSON.parse(await sauver());
  delete donnees.missions200;
  delete donnees.ia200;
  const ancien=JSON.stringify(donnees);
  assert.ok(!fiche(await charger(ancien)));
  assert.ok(!await ev("atWar('fra','ang')"));

  // La garde fournit un itinéraire réel, sans mouvement au moment de la décision.
  const origine=await position();
  const garde=await mission('defendre');
  assert.ok(fiche(garde)?.cible,garde.message200||garde.refus);
  assert.ok(debut.controle190.lieux[fiche(garde).cible].fort);
  assert.ok(unite(garde).route.length>0);
  assert.deepEqual(await position(),origine);
  await cmd({type:'pas',n:64});
  const [x,y]=await position();
  assert.ok(Math.hypot(x-origine[0],y-origine[1])>.01,'Marche déléguée immobile');
  const partie=await sauver();
  const annule=await mission('annuler');
  assert.ok(!fiche(annule));
  assert.equal(unite(annule).route.length,0);
  const restaure=await charger(partie);
  assert.equal(fiche(restaure).action,'defendre');
  assert.equal(fiche(restaure).cible,fiche(garde).cible);
  assert.ok(unite(restaure).route.length>0);
  assert.deepEqual(await position(),[x,y]);
  console.log('Garde, marche, annulation, sauvegarde et reprise vérifiées');

  await charger(ancien);
  const seine=await mission('seine','seine');
  assert.ok(['poissy','meulan','pontarche'].includes(fiche(seine)?.cible),JSON.stringify(fiche(seine)));
  assert.ok(unite(seine).route.length);
  assert.ok(!await ev("atWar('fra','ang')"));
  const apercu=await cmd({type:'apercu',id:1,vers:'rouen'});
  assert.ok(apercu.prevu,apercu.refus);
  const caduc=await cmd({type:'ordre',id:1,vers:'rouen',jour:apercu.prevu.jour-1});
  assert.ok(caduc.refus);
  const intact=await charger(await sauver());
  assert.equal(fiche(intact).action,'seine','Un aperçu ou un ordre périmé a effacé la mission');
  const manuel=await cmd({type:'ordre',id:1,vers:'rouen',jour:apercu.prevu.jour});
  assert.ok(manuel.ordre,manuel.refus);
  assert.ok(!fiche(manuel));
  assert.equal(unite(manuel).vers,'rouen');
  assert.ok((await mission('defendre')).refus,'Ne pas remplacer une marche manuelle');
  const lendemain=await cmd({type:'pas',n:64});
  assert.equal(unite(lendemain).vers,'rouen');
  assert.ok(!fiche(await charger(await sauver())));
  await charger(ancien);
  const picardie=await mission('defendre','picardie');
  assert.equal(fiche(picardie).region,'picardie');
  const halte=await cmd({type:'halte',id:1});
  assert.ok(!fiche(halte));
  assert.equal(unite(halte).route.length,0);
  console.log('Seine, diplomatie, aperçu, ordre caduc, priorité manuelle et halte vérifiés');

  await charger(ancien);
  const veille=await mission('reprendre');
  assert.equal(fiche(veille).cible,'');
  assert.equal(unite(veille).route.length,0);
  await cmd({type:'exercice190'});
  const jour=await cmd({type:'pas',n:64});
  assert.equal(jour.controle190.lieux.caen.attaque,'ang');
  assert.equal(fiche(jour).cible,'bretteville','La veille de reconquête doit réagir à une occupation');
  const secours=await mission('defendre');
  assert.equal(fiche(secours).cible,'caen');
  assert.ok(unite(secours).route.length);
  assert.ok(fiche(secours).raison);
  await ev('window.controle190.exercice=false;true');
  console.log('Veille, reconquête de Bretteville et secours à Caen vérifiés');

  // Une armée libre étrangère à proximité est placée dans le profil isolé.
  // Le choix du fort et la création du chemin sont laissés au moteur.
  await charger(ancien);
  await ev(`(()=>{
    const a=S.armies.find(u=>u.id===2),[x,y]=laeaF(-.365,49.183);
    Object.assign(a,{x:x+6,y,side:'ang',at:null,inG:false,legs:[],target:null});
    window.missions200.jour();
    return true;
  })()`);
  const etatIA=()=>ev('(()=>{const a=S.armies.find(u=>u.id===2);return [S.ia200?.[2]?.cible||"",a.legs.length]})()');
  assert.deepEqual(await etatIA(),['',0],'Aucun ordre hostile en paix');
  await ev("pwSet('fra','ang','guerre');window.missions200.jour();true");
  const [cible,longueur]=await etatIA();
  assert.ok(debut.controle190.lieux[cible]?.fort&&longueur>0,'Objectif IA invalide '+cible);
  console.log('Objectif IA en guerre',cible,longueur,'segments');

  await charger(ancien);
  await ev('passerEnGodot(true,false);true');
  assert.ok((await mission('defendre')).refus,'Mission interdite en coopération');
  await ev('passerEnGodot(true,true);true');
  const creation=await cmd({type:'depart',mode:'capitaine',pays:'fra',difficulte:'normal'});
  assert.ok(creation.depart.creation);
  await ev("$('cfGo').click();true");
  assert.ok((await mission('defendre')).refus,'Mission interdite en compagnie');
  console.log('Coopération et compagnie exclues du commandement délégué');
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
