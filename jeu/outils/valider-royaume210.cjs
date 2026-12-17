'use strict';
// V210 · Mesures locales hors écran, aucun seuil lié au matériel de la machine.
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const {performance}=require('node:perf_hooks');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)
  throw Error('Profil isolé et dossier de mesures obligatoires');
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

function catalogue(fichier){
  const source=fs.readFileSync(path.join(__dirname,'..',fichier),'utf8');
  const lire=cle=>{
    const contenu=source.split('const '+cle+' := [')[1].split(/\r?\n\]/)[0];
    return JSON.parse('['+contenu.trim().replace(/,\s*$/,'')+']');
  };
  return {lieux:lire('LIEUX'),routes:lire('ROUTES')};
}
const pilote=catalogue('lieux180.gd'),extension=catalogue('royaume210.gd');
const lieux=[...pilote.lieux,...extension.lieux];
const graphe=new Map(),regions=new Set(),provinces=new Set();
for(const [id,nom,x,y,region,province,genre,bien] of lieux){
  assert.ok(!graphe.has(id),'Identifiant en double '+id);
  assert.ok(Number.isFinite(x)&&Number.isFinite(y)&&x>=-6&&x<=9&&y>=42&&y<=52,nom);
  assert.ok(nom&&id&&region&&province&&genre&&bien,id);
  graphe.set(id,new Set());
  regions.add(region);
  provinces.add(province);
}
for(const chaine of [...pilote.routes,...extension.routes]){
  for(const id of chaine)assert.ok(graphe.has(id),'Liaison orpheline '+id);
  for(let i=1;i<chaine.length;i++){
    const a=chaine[i-1],b=chaine[i];
    graphe.get(a).add(b);
    graphe.get(b).add(a);
  }
}
const vus=new Set(['paris']);
for(const id of vus)for(const voisin of graphe.get(id))vus.add(voisin);
assert.deepEqual([...graphe.keys()].filter(id=>!vus.has(id)),[],'Sites isolés');
assert.ok(regions.size>=12&&regions.has('bretagne')&&regions.has('provence'));
console.log('Réseau connecté',lieux.length,'lieux',regions.size,'régions',provinces.size,'provinces');

// Seule la fonction spatiale du moteur est exercée ici. Il ne s'agit pas
// d'une campagne contenant 4096 sites jouables ni d'une mesure de rendu.
function chargeSynthetique(){
  const faux=Array.from({length:4096},(_,id)=>({id,x:(id%64-32)*6,y:((id>>6)-32)*6}));
  const debut=performance.now(),chercher=window.controle190.indexer(faux);
  const construction=performance.now()-debut;
  const requetes=Array.from({length:240},(_,i)=>[(i*31)%401-200,(i*19)%379-189,[4,8,10,12,90][i%5]]);
  const ids=liste=>Array.from(liste,n=>n.id).sort((a,b)=>a-b);
  const t=performance.now();
  const reponses=requetes.map(([x,y,r])=>ids(chercher(x,y,r)));
  const lecture=performance.now()-t;
  for(const [i,[x,y,r]] of requetes.entries()){
    const attendus=ids(faux.filter(n=>(n.x-x)**2+(n.y-y)**2<=r*r));
    if(JSON.stringify(attendus)!==JSON.stringify(reponses[i]))throw Error('Index incorrect à la requête '+i);
  }
  return {sites:faux.length,requetes:requetes.length,construction_ms:construction,requetes_avec_tri_ms:lecture};
}

ouvrir(async api=>{
  const cmd=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const initial=await cmd({type:'depart',pays:'fra',mode:'couronne',difficulte:'normal'});
  if(process.argv.includes('--trajets')){
    const marches=[];
    for(const [id,nom,x,y,,,genre] of extension.lieux){
      if(genre==='chef')continue;
      const p=await cmd({type:'apercu',id:1,vers:'',point:[(x-2.35)*90,(48.86-y)*111.195],zoom:8,localite:id});
      marches.push({id,nom,km:p.prevu?.km,autorisation:p.prevu?.autorisation||null,refus:p.prevu?'':p.refus||'Aucun aperçu'});
    }
    fs.writeFileSync(path.join(process.env.BNW_MESURES,'trajets210.json'),JSON.stringify(marches,null,2));
    assert.equal(marches.length,400);
    assert.deepEqual(marches.filter(m=>m.refus),[]);
    console.log('Aperçus depuis Paris',marches.length,'dont confirmations',marches.filter(m=>m.autorisation).length);
  }
  const sauver=async()=>(await cmd({type:'sauver'})).partie;
  const charger=partie=>cmd({type:'charger',partie});
  const agir=(id='dinan',action='ameliorer')=>cmd({type:'controle190',id,action});
  const defendre=(id,region)=>cmd({type:'mission200',id,action:'defendre',region});
  const atlas=initial.controle190;
  assert.deepEqual(new Set(Object.keys(atlas.lieux)),new Set(graphe.keys()));
  assert.deepEqual(new Set(Object.keys(atlas.provinces)),provinces);
  assert.deepEqual(new Set(Object.keys(atlas.regions)),regions);
  const profils=Object.values(atlas.provinces);
  for(const p of profils){
    assert.ok(p.economie&&p.militaire&&p.effet);
    assert.ok([8,10,12].includes(p.rayon)&&[1,2].includes(p.perteOuverte));
  }
  assert.ok(new Set(profils.map(p=>p.economie)).size>1);
  assert.ok(new Set(profils.map(p=>p.militaire)).size>1);
  for(const [id,,,,,,genre,,niveau] of extension.lieux){
    assert.ok([0,1,2,3].includes(niveau),id);
    if(genre!=='chef')assert.equal(atlas.lieux[id].niveau,niveau,id);
  }
  const origine=await sauver();
  const fort=r=>{
    const d=r.controle190.lieux.dinan;
    return [d.niveau,d.garnison,d.duree,d.cout];
  };
  assert.deepEqual(fort(initial),[1,150,8,40]);
  const or=initial.or;
  assert.equal((await agir('poissy')).or,or);
  const moyen=await agir();
  assert.deepEqual(fort(moyen),[2,250,12,70]);
  assert.equal(moyen.or,or-40);
  const reprise=await charger(await sauver());
  assert.deepEqual(fort(reprise),fort(moyen));
  const grand=await agir();
  assert.deepEqual(fort(grand),[3,350,16,0]);
  assert.equal(grand.or,or-110);
  assert.equal((await agir()).or,grand.or);
  const reserve=await agir('dinan','renforcer');
  assert.deepEqual(fort(reserve),[3,450,20,0]);
  assert.equal(reserve.or,grand.or-10);
  await charger(origine);
  await ev('S.gold.fra=39;true');
  assert.deepEqual(fort(await agir()),fort(initial));
  assert.equal(await ev('S.gold.fra'),39);

  // Sauvegarde de forme V200, sans le royaume ni les niveaux de fort.
  const ancienne=JSON.parse(origine);
  for(const [id] of extension.lieux)delete ancienne.controle190.lieux[id];
  for(const site of Object.values(ancienne.controle190.lieux))delete site.niveau;
  ancienne.controle190.lieux.caen.renfort=true;
  const migree=await charger(JSON.stringify(ancienne));
  assert.deepEqual(fort(migree),fort(initial));
  assert.ok(migree.controle190.lieux.caen.renfort);
  assert.equal(migree.controle190.lieux.caen.niveau,1);
  console.log('Dinan I à III, coût, refus, réserve, reprise et migration vérifiés');

  // Vérifier les pertes affichées par province sur une occupation contrôlée.
  await charger(origine);
  const cibles=new Map();
  for(const [id,,,,,province,genre] of lieux){
    const montant=atlas.provinces[province].perteOuverte;
    if(genre!=='chef'&&genre!=='pont'&&!atlas.lieux[id].fort&&!cibles.has(montant))cibles.set(montant,{id,province});
  }
  assert.equal(cibles.size,2);
  for(const [cout,{id,province}] of cibles){
    await charger(origine);
    const perte=await ev("(()=>{pwSet('fra','ang','guerre');S.controle190.lieux["+JSON.stringify(id)+"].pays='ang';return window.controle190.etat().provinces["+JSON.stringify(province)+"].perte})()");
    assert.equal(perte,atlas.provinces[province].perte+cout,id);
  }
  console.log('Profils provinciaux et pertes fiscales vérifiés');

  await charger(origine);
  const breton=await defendre(1,'bretagne');
  assert.equal(breton.missions200?.[1]?.region,'bretagne',breton.refus);
  // Deux armées partent du même endroit pour neutraliser l'avantage de distance.
  await charger(origine);
  await ev('(()=>{const a=S.armies.find(u=>u.id===1),b=S.armies.find(u=>u.id===2);Object.assign(b,{x:a.x,y:a.y,at:a.at,inG:a.inG,legs:[],target:null});return true})()');
  const memeOrigine=await sauver();
  const garde=await defendre(1,'normandie');
  const binome=await defendre(2,'normandie');
  const a=garde.missions200[1].cible,b=binome.missions200?.[2]?.cible;
  assert.ok(a&&b,binome.refus||JSON.stringify(binome.missions200));
  assert.notEqual(a,b,'Deux garnisons disponibles doivent être réparties');
  assert.ok(atlas.lieux[a].fort&&atlas.lieux[b].fort);
  const repriseDuo=await charger(await sauver());
  assert.equal(repriseDuo.missions200[1].cible,a);
  assert.equal(repriseDuo.missions200[2].cible,b);
  console.log('Affectations simultanées',a,b,'et mission bretonne',breton.missions200[1].etat);

  // Deux réponses possibles à la même attaque, selon les effectifs engagés.
  const sauvegardeDuo=await sauver();
  for(const pression of [500,9000]){
    await charger(memeOrigine);
    await ev("pwSet('fra','ang','guerre');Object.assign(S.controle190.lieux.caen,{attaque:'ang',jours:1,pression:"+pression+"});true");
    const premier=await defendre(1,'normandie');
    assert.equal(premier.missions200[1].cible,'caen');
    const autre=await defendre(2,'normandie');
    const soutien=autre.missions200[2];
    assert.equal(soutien.cible==='caen',pression===9000,'Soutien inadapté pour '+pression+' hommes');
    assert.ok(soutien.cible);
    assert.equal((await agir('caen')).or,or,'Travaux interdits pendant un siège');
  }
  console.log('Coordination sous pression simulée de 500 puis 9000 hommes');
  await charger(sauvegardeDuo);

  // Les pas traversent la chaîne de simulation normale. Aucun saut de date.
  const mesures=[];
  let courant=repriseDuo;
  const fin=Math.floor(courant.jour)+7;
  for(let i=0;i<20&&courant.jour<fin;i++){
    const avant=performance.now();
    courant=await cmd({type:'pas',n:64});
    mesures.push(performance.now()-avant);
    assert.ok(!courant.arret,'Simulation interrompue au jour '+courant.jour);
  }
  assert.ok(courant.jour>=fin);
  assert.ok(courant.missions200[1].cible!==courant.missions200[2].cible);
  const rapport={
    campagne:{lieux:lieux.length,provinces:provinces.size,regions:regions.size,
      jours:courant.jour-repriseDuo.jour,appels:mesures.length,
      duree_totale_ms:mesures.reduce((s,t)=>s+t,0),appels_ms:mesures},
    index_synthetique:await ev('('+chargeSynthetique+')()')
  };
  fs.writeFileSync(path.join(process.env.BNW_MESURES,'mesures-royaume210.json'),JSON.stringify(rapport,null,2));
  console.log('Campagne réelle, temps local en ms',rapport.campagne);
  console.log('Index seul, points synthétiques',rapport.index_synthetique);
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
