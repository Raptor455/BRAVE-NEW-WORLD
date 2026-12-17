'use strict';
// V220 · campagne France, profil isolé. Les déplacements instantanés ne servent
// qu'à fixer la présence d'une armée pour tester la règle quotidienne locale.
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)
  throw Error('Profil isolé et dossier de mesures obligatoires');
process.env.BNW_EXERCICE220='oui';
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

// Relire les chaînes cartographiques indépendamment de l'index de la simulation.
const sites=new Map(),routes=new Set();
for(const fichier of ['lieux180.gd','royaume210.gd']){
  const gd=fs.readFileSync(path.join(__dirname,'..',fichier),'utf8');
  const table=nom=>JSON.parse('['+gd.split('const '+nom+' := [')[1].split(/\r?\n\]/)[0].trim().replace(/,$/,'')+']');
  for(const [id,nom,,,region,province,genre] of table('LIEUX'))sites.set(id,{nom,region,province,genre});
  for(const chaine of table('ROUTES')){
    for(let i=1;i<chaine.length;i++){
      routes.add(chaine[i-1]+'/'+chaine[i]);
      routes.add(chaine[i]+'/'+chaine[i-1]);
    }
  }
}

// Oracle volontairement simple. Retirer successivement chaque relais de paix
// puis compter les sites restant accessibles par au moins un chef-lieu.
function verifierImpact(c){
  const voisins=new Map([...sites.keys()].map(id=>[id,[]]));
  for(const route of routes){
    const [a,b]=route.split('/');
    voisins.get(a).push(b);
  }
  const sources=[...sites.keys()].filter(id=>sites.get(id).genre==='chef'&&c.lieux[id].pays==='fra');
  for(const [id,n] of sites){
    if(n.genre==='chef')continue;
    const vus=new Set(sources);
    for(const u of vus)for(const v of voisins.get(u))
      if(v!==id&&c.lieux[v].pays==='fra')vus.add(v);
    const impact=[...sites].filter(([v,s])=>s.genre!=='chef'&&v!==id&&!vus.has(v)).length;
    assert.equal(c.lieux[id].impact,impact,'Impact du retrait de '+id);
  }
}

function verifierLignes(c){
  const isoles=[];
  for(const [id,n] of sites){
    if(n.genre==='chef')continue;
    const d=c.lieux[id];
    if(d.occupe||d.attaque)continue;
    assert.equal(typeof d.relie,'boolean',id);
    if(!d.relie){
      isoles.push(id);
      assert.deepEqual(d.ligne,[],id);
      assert.equal(d.source,'',id);
      continue;
    }
    const ligne=d.ligne;
    assert.equal(ligne.at(-1),id,id);
    assert.equal(sites.get(ligne[0]).genre,'chef',id);
    assert.equal(d.source,sites.get(ligne[0]).nom,id);
    assert.equal(new Set(ligne).size,ligne.length,'Boucle vers '+id);
    for(const [i,relais] of ligne.entries()){
      assert.equal(c.lieux[relais].pays,'fra',id);
      assert.ok(!c.lieux[relais].attaque,'Relais attaqué vers '+id);
      if(i)assert.ok(routes.has(ligne[i-1]+'/'+relais),'Liaison fictive vers '+id);
    }
  }
  return isoles.sort();
}

ouvrir(async api=>{
  const cmd=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const depart=await cmd({type:'depart',pays:'fra',mode:'couronne',difficulte:'normal'});
  const sauver=async()=>(await cmd({type:'sauver'})).partie;
  const charger=async partie=>{
    const r=await cmd({type:'charger',partie});
    assert.ok(r.controle190,r.refus);
    return r;
  };
  const lire=()=>ev('window.controle190.etat()');
  const jours=n=>ev('(()=>{for(let i=0;i<'+n+';i++){S.day++;window.controle190.jour()}return window.controle190.etat()})()');
  const mission=()=>cmd({type:'mission200',id:1,action:'rouvrir',region:'normandie'});
  const placer=(id,pays)=>ev('('+function(id,side){
    const a=S.armies.find(u=>u.id===1),n=window.controle190.secondaires.find(s=>s.id===id);
    Object.assign(a,{x:n.x,y:n.y,side,at:null,inG:false,legs:[],food:a.units.length*10});
    return true;
  }+')('+JSON.stringify(id)+','+JSON.stringify(pays)+')');
  const vivres=()=>ev('(()=>{const a=S.armies.find(u=>u.id===1);return aFood(a)/a.units.length})()');

  const initial=depart.controle190,origine=await sauver();
  assert.equal(sites.size,551);
  verifierImpact(initial);
  assert.deepEqual(verifierLignes(initial),[]);
  assert.ok(initial.lieux.cherbourg.ligne.includes('valognes'));
  assert.equal(initial.lieux.cherbourg.duree,8);
  assert.equal(initial.provinces.Cotentin.phase,'Sûre');
  assert.equal(initial.lieux.valognes.front,false);
  assert.equal(initial.lieux.valognes.impact,3);
  assert.equal(initial.lieux.valognes.priorite,0);
  const veille=(await mission()).missions200[1];
  assert.equal(veille.etat,'Veille');
  assert.equal(veille.cible,'');
  await placer('cherbourg','fra');
  await jours(1);
  assert.ok(await vivres()>10,'Cherbourg reliée doit ravitailler la troupe');
  console.log('Lignes de paix, ravitaillement et veille vérifiés');

  await charger(origine);
  await ev('window.exercice220();true');
  const crise=await lire(),coupure=await sauver();
  const isoles=['barfleur','brix','cherbourg'];
  assert.deepEqual(verifierLignes(crise),isoles);
  assert.equal(crise.provinces.Cotentin.phase,'Contestée');
  assert.equal(crise.provinces.Cotentin.isoles,3);
  assert.equal(crise.lieux.valognes.pays,'ang');
  assert.equal(crise.lieux.valognes.priorite,3);
  assert.ok(crise.lieux.valognes.front&&crise.lieux.brix.front);
  assert.equal(crise.lieux.cherbourg.duree,6);
  await placer('cherbourg','fra');
  await jours(1);
  assert.equal(await vivres(),10,'Le fort isolé fournit encore des vivres');
  await charger(coupure);
  const ordre=await mission(),m=ordre.missions200[1];
  assert.equal(m.cible,'valognes',JSON.stringify(m));
  assert.match(m.raison,/3/);
  assert.ok(ordre.unites.find(a=>a.id===1).route.length);
  const reprise=await charger(await sauver());
  assert.equal(reprise.missions200[1].action,'rouvrir');
  assert.equal(reprise.missions200[1].cible,'valognes');
  assert.deepEqual(verifierLignes(reprise.controle190),isoles);
  console.log('Valognes, trois lieux coupés, ordre de réouverture et reprise vérifiés');

  await charger(coupure);
  await placer('valognes','fra');
  assert.equal((await jours(1)).lieux.valognes.pays,'ang');
  const secours=await jours(1);
  assert.equal(secours.lieux.valognes.pays,'fra');
  assert.deepEqual(verifierLignes(secours),[]);
  assert.equal(secours.provinces.Cotentin.isoles,0);
  assert.equal(secours.lieux.cherbourg.duree,8);
  await placer('cherbourg','fra');
  await jours(1);
  assert.ok(await vivres()>10,'Le ravitaillement doit reprendre');
  console.log('Reprise de Valognes en deux jours et rétablissement des vivres vérifiés');

  await charger(coupure);
  await placer('cherbourg','ang');
  const siege=await jours(5);
  assert.equal(siege.lieux.cherbourg.pays,'fra');
  assert.equal(siege.lieux.cherbourg.jours,5);
  assert.equal((await jours(1)).lieux.cherbourg.pays,'ang');
  console.log('Prise réelle du fort isolé au sixième jour de siège local');

  // Faire varier uniquement les détenteurs afin d'isoler le poids du dernier fort.
  const occupation=JSON.parse(coupure);
  for(const [id,n] of sites)if(n.province==='Cotentin'&&id!=='cherbourg')
    occupation.controle190.lieux[id].pays='ang';
  const poche=(await charger(JSON.stringify(occupation))).controle190;
  assert.equal(poche.provinces.Cotentin.phase,'Occupée');
  assert.equal(poche.provinces.Cotentin.surcout,1);
  occupation.controle190.lieux.cherbourg.pays='ang';
  const conquete=(await charger(JSON.stringify(occupation))).controle190;
  assert.equal(conquete.provinces.Cotentin.phase,'Conquise');
  assert.equal(conquete.provinces.Cotentin.surcout,2);
  await ev("pwSet('fra','ang','paix');true");
  const paix=await jours(1);
  assert.equal(paix.provinces.Cotentin.phase,'Sûre');
  assert.equal(paix.provinces.Cotentin.perte,0);
  assert.deepEqual(verifierLignes(paix),[]);
  console.log('Occupation, conquête et restitution à la paix vérifiées');
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
