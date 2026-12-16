'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)
  throw Error('Profil isolé et mesures indispensables');
process.env.BNW_EXERCICE240='oui';
const {ouvrir}=require('./campagne.cjs'),{connecter}=require('./simulation.cjs');
const texte=fs.readFileSync(path.join(__dirname,'..','atlas240.gd'),'utf8');
const table=k=>JSON.parse('['+texte.split('const '+k+' := [')[1].split(/\r?\n\]/)[0].trim().replace(/,$/,'')+']');
const sites=table('LIEUX'),routes=table('ROUTES');
const index=new Map(sites.map(n=>[n[0],n]));
assert.equal(index.size,sites.length,'Identifiants uniques');
const liaisons=new Set();
for(const route of routes){
  for(const id of route)assert.ok(index.has(id),'Relais inconnu '+id);
  for(let i=1;i<route.length;i++){
    const a=route[i-1],b=route[i];
    liaisons.add(a+'/'+b);liaisons.add(b+'/'+a);
  }
}
ouvrir(async api=>{
  const cmd=await connecter(api),ev=api.ev;
  await ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  const debut=await cmd({type:'depart',pays:'ang',mode:'couronne',difficulte:'normal'});
  assert.ok(debut.europe240,debut.refus);
  const lire=()=>ev('window.europe240.etat()');
  const jours=n=>ev('(()=>{for(let i=0;i<'+n+';i++){S.day++;window.europe240.jour()}return window.europe240.etat()})()');
  const action=(id,action)=>cmd({type:'europe240',id,action});
  const solde=()=>ev('S.gold.ang');
  const sauver=async()=>(await cmd({type:'sauver'})).partie;
  const charger=async partie=>(await cmd({type:'charger',partie})).europe240;
  const initial=debut.europe240;
  assert.equal(Object.keys(initial.lieux).length,sites.length);
  const chefs=sites.filter(n=>n[6]==='chef').map(n=>n[0]);
  const absents=await ev(JSON.stringify(chefs)+'.filter(id=>NI[id]==null)');
  assert.deepEqual(absents,[]);
  const ecarts=sites.filter(n=>initial.lieux[n[0]].pays!==n[4]).map(n=>n[0]);
  assert.deepEqual(ecarts,[],'Territoires initiaux '+ecarts.join(', '));
  for(const [id,l] of Object.entries(initial.lieux)){
    assert.ok(l.relie,id+' isolé à la création');
    assert.equal(l.ligne.at(-1),id);
    assert.equal(index.get(l.ligne[0])[6],'chef');
    for(let i=1;i<l.ligne.length;i++)assert.ok(liaisons.has(l.ligne[i-1]+'/'+l.ligne[i]));
    assert.equal(l.occupe,false,id);
  }
  console.log('Europe',Object.keys(initial.pays).length,'pays',Object.keys(initial.provinces).length,'provinces',sites.length,'lieux',liaisons.size/2,'liaisons');
  const archive=JSON.parse(await sauver());
  delete archive.europe240;
  assert.ok((await charger(JSON.stringify(archive))).lieux.windsor240.relie);
  assert.equal(initial.lieux.kingston240.impact,2);
  const or=await solde();
  assert.equal((await action('windsor240','ameliorer')).europe240.lieux.windsor240.niveau,2);
  assert.equal(await solde(),or-40);
  const crise=(await cmd({type:'exercice240'})).europe240;
  assert.equal(crise.lieux.kingston240.priorite,2);
  assert.equal(crise.provinces.Tamise.isoles,2);
  assert.equal(crise.lieux.windsor240.duree,10);
  assert.equal(crise.lieux.windsor240.relie,false);
  const mission=await cmd({type:'mission200',action:'rouvrir',region:'Tamise',id:4});
  assert.equal(mission.missions200[4].cible,'kingston240');
  const repriseOrdre=await cmd({type:'charger',partie:await sauver()});
  assert.equal(repriseOrdre.missions200[4].cible,'kingston240');
  await cmd({type:'mission200',action:'annuler',id:4});
  const datee=await jours(15);
  assert.equal(datee.provinces.Tamise.joursFront,15);
  assert.equal(datee.provinces.Tamise.population,97);
  const avant=await solde();
  const p=(await action('windsor240','secours')).europe240.provinces.Tamise;
  assert.equal(p.stabilite,Math.min(100,datee.provinces.Tamise.stabilite+12));
  assert.equal(p.population,100);
  assert.equal(p.secours,30);
  await action('windsor240','secours');
  assert.equal(await solde(),avant-15);
  const reprise=await charger(await sauver());
  assert.equal(reprise.lieux.windsor240.niveau,2);
  assert.equal(reprise.provinces.Tamise.secours,30);
  assert.equal(reprise.provinces.Tamise.isoles,2);
  console.log('Windsor, amélioration, rupture de Kingston, aide et sauvegarde vérifiées');
  await ev("pwSet('ang','fra','paix');true");
  const paix=await jours(1);
  assert.equal(paix.provinces.Tamise.phase,'Sûre');
  assert.equal(paix.lieux.windsor240.duree,12);
  assert.equal(paix.provinces.Tamise.isoles,0);
  assert.equal(paix.provinces.Tamise.joursFront,15);
  assert.equal((await jours(6)).provinces.Tamise.joursFront,0);
  const n=index.get('kingston240');
  await ev("(()=>{pwSet('ang','fra','guerre');const [x,y]=laeaF("+n[2]+","+n[3]+");const a=S.armies.find(a=>a.id===1);Object.assign(a,{x,y,side:'fra',at:null,legs:[],inG:false});return true})()");
  assert.equal((await jours(1)).lieux.kingston240.attaque,'fra');
  assert.equal((await jours(1)).lieux.kingston240.pays,'fra');
  assert.equal((await lire()).lieux.windsor240.relie,false);
  console.log('Restitution à la paix et capture sur position vérifiées');
  const marches=[];
  for(const pays of ['ang','esp','por','hol']){
    const depart=await cmd({type:'depart',pays,mode:'couronne',difficulte:'normal'});
    assert.equal(depart.pays,pays);
    const id=depart.chefs[0],region=sites.find(n=>n[4]===pays)[5];
    const refus=await cmd({type:'mission200',action:'defendre',region:'normandie',id});
    assert.ok(refus.refus);
    const repos=await cmd({type:'mission200',action:'rouvrir',region,id});
    assert.equal(repos.missions200[id].etat,'Veille');
    await cmd({type:'mission200',action:'annuler',id});
    if(process.argv.includes('--trajets')){
      for(const [localite,nom,x,y,origine,,genre] of sites){
        if(origine!==pays||genre==='chef')continue;
        let p;
        for(const chef of depart.chefs){
          p=await cmd({type:'apercu',id:chef,vers:'',localite,point:[(x-2.35)*90,(48.86-y)*111.195],zoom:8});
          if(p.prevu)break;
        }
        marches.push({pays,nom,localite,chef:p.prevu?.id,km:p.prevu?.km,confirmation:p.prevu?.autorisation||null,refus:p.refus||''});
        assert.ok(p.prevu,nom+' : '+p.refus);
      }
    }
    const defense=await cmd({type:'mission200',action:'defendre',region,id});
    assert.ok(defense.missions200[id].cible,region);
    console.log(pays,region,defense.missions200[id].cible);
  }
  if(process.argv.includes('--trajets')){
    assert.equal(marches.length,105);
    fs.writeFileSync(path.join(process.env.BNW_MESURES,'marches240.json'),JSON.stringify(marches,null,2));
    console.log(marches.length,'aperçus vérifiés, dont',marches.filter(m=>m.confirmation).length,'avec confirmation');
  }
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
