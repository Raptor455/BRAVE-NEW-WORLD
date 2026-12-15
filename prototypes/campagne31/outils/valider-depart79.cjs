'use strict';
// Sur profil hors ligne uniquement. Une seule page pour tous les changements
// de pays et un contexte secondaire pour la vérification d'import.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const {brancher}=require('./archives.cjs');
if(!process.env.BNW_ARCHIVES_TEST||!process.env.BNW_MESURES)throw Error('Dossiers de test requis');
fs.mkdirSync(process.env.BNW_ARCHIVES_TEST,{recursive:true});
process.env.BNW_ARCHIVES_TEST=fs.mkdtempSync(path.join(process.env.BNW_ARCHIVES_TEST,'depart79-'));

ouvrir(async api=>{
  const jeu=brancher(await connecter(api),api.page.context().browser());
  const bilan={pays:[],archives:[],guide:[]};
  const depart=(pays,difficulte='normal',mode='couronne')=>jeu({type:'depart',mode,pays,difficulte});
  await api.ev('passerEnGodot(true,true);true');
  await jeu({type:'init'});
  assert((await depart('sue')).refus);
  assert((await depart('ang','expert')).refus);
  assert.equal(await api.ev('ME()'),'fra');
  for(const [pays,difficulte,centre,or] of [['ang','facile','londres',600],['esp','difficile','madrid',900],
      ['hol','normal','amsterdam',800],['por','normal','lisbonne',450],['fra','normal','paris',700]]){
    const e=await depart(pays,difficulte);
    assert.equal(await api.ev('ME()'),pays);
    assert.equal(e.pays,pays);assert.equal(e.difficulte,difficulte);assert.equal(e.or,or);
    assert.equal(e.depart.centre,centre);assert(e.lieux.some(n=>n.id===centre&&n.pays===pays));
    assert(e.chefs.length&&e.chefs.every(id=>e.unites.some(a=>a.id===id&&a.pays===pays&&a.commandable)));
    const atelier=await jeu({type:'atelier'});
    assert.equal(atelier.atelier?.pays,pays,atelier.refus);
    assert.equal(atelier.atelier.brouillon.side,pays);
    const exporte=await jeu({type:'exporter'});
    assert.equal(exporte.archive?.pays,pays,exporte.refus);
    bilan.archives.push(exporte.archive.fichier);
    const copie=await jeu({type:'sauver'});
    await jeu({type:'pas',n:1});
    const reprise=await jeu({type:'reprise'});
    assert.equal(reprise.pays,pays);assert.equal(reprise.jour,0);
    const lu=await jeu({type:'charger',partie:copie.partie});
    assert.equal(lu.pays,pays);assert.equal(lu.or,or);assert.equal(lu.difficulte,difficulte);
    assert.deepEqual(lu.chefs,e.chefs);
    bilan.pays.push({pays,difficulte,or,chefs:e.chefs,centre,atelier:atelier.atelier.brouillon.name});
    console.log('Couronne',pays,e.chefs,exporte.archive.fichier);
  }
  const qc=await depart('fra','normal','quebec');
  assert.equal(qc.jour,482);assert.equal(qc.difficulte,'facile');assert(qc.quebec);
  assert.equal(qc.guide.compagnons,28);assert(qc.lieux.some(x=>x.id==='quebec'));
  let suivi=qc.guide;
  const ordre=async(action,cout)=>{
    const {jour,etape}=suivi;
    const r=await jeu({type:'guide',jour,etape,action,cout});
    assert(!r.guide.avis,r.guide.avis);
    suivi=r.guide;
    bilan.guide.push({action,jour,etape:suivi.etape,or:r.or,habitants:suivi.habitants});
    console.log('Québec',action,jour,suivi.etape,r.or);
  };
  await ordre('choisir',0);
  await ordre('marcher',0);
  for(let i=0;i<10&&suivi.attente;i++){
    suivi=(await jeu({type:'pas',n:64})).guide;
  }
  assert.equal(suivi.actions[0]?.id,'fonder',suivi.conseil);
  const faux=await jeu({type:'guide',jour:suivi.jour,etape:suivi.etape,action:'fonder',cout:0});
  assert(faux.guide.avis&&faux.guide.habitants===0);
  await ordre('fonder',120);assert.equal(suivi.habitants,60);
  await ordre('convoi',suivi.actions[0].cout);
  await ordre('offrir',0);
  assert(await api.ev("S.env.some(e=>e.f==='inn')"));
  const qexport=await jeu({type:'exporter'});
  assert(qexport.archive?.quebec,qexport.refus);
  bilan.archives.push(qexport.archive.fichier);
  const qpartie=(await jeu({type:'sauver'})).partie;
  const autre=await depart('por');
  assert(!autre.quebec&&!autre.guide);
  assert(await api.ev('NI.quebec==null'));
  const qretour=await jeu({type:'charger',partie:qpartie});
  assert.equal(qretour.guide.habitants,60);assert.equal(qretour.guide.etape,3);
  const creation=await depart('fra','normal','capitaine');
  assert(creation.depart.creation);
  assert.equal(await api.ev('ME()'),'fra');
  await api.ev("$('cfGo').click();true");
  assert.equal(await api.ev('ME()'),'franc');
  const capitaine=await jeu({type:'exporter'});
  assert.equal(capitaine.archive?.pays,'franc',capitaine.refus);
  bilan.archives.push(capitaine.archive.fichier);
  const cp=await jeu({type:'charger',partie:(await jeu({type:'sauver'})).partie});
  assert.equal(cp.pays,'franc');assert.equal(cp.or,85);assert.equal(cp.chefs.length,1);
  await depart('fra');
  const page=await jeu({type:'bibliotheque',page:1});
  const rang=page.rayon.volumes.findIndex(v=>v.pays==='ang');
  assert(rang>=0);
  const vue=await jeu({type:'inspecter',rang,empreinte:page.rayon.volumes[rang].empreinte});
  assert.equal(vue.archive?.pays,'ang',vue.refus);
  const importe=await jeu({type:'importer',empreinte:vue.archive.empreinte});
  assert.equal(importe.pays,'ang',importe.refus);
  assert(importe.archive.avant.startsWith('Avant-import-'));
  bilan.import=importe.archive;
  ecrire('depart-79.json',bilan);
  console.log('Départs, guide et import validés');
},{godot:true}).catch(e=>{console.error(e.stack.slice(0,900));process.exitCode=1});
