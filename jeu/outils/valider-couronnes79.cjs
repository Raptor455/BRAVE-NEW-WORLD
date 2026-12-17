'use strict';
const assert=require('node:assert/strict'),path=require('node:path');
const {spawn}=require('node:child_process'),{once}=require('node:events');
const {createInterface}=require('node:readline');
const {setTimeout:attendre}=require('node:timers/promises');
const {coordonner}=require('./synchro.cjs');
const {ecrire}=require('./campagne.cjs');
if(!process.env.BNW_MESURES)throw Error('BNW_MESURES requis');

function client(env){
  const p=spawn(process.execPath,[path.join(__dirname,'synchro.cjs')],{windowsHide:true,env,stdio:['pipe','pipe','inherit']});
  const lignes=createInterface({input:p.stdout,crlfDelay:Infinity})[Symbol.asyncIterator]();
  const fin=once(p,'exit');
  async function commande(type,details={}){
    p.stdin.write(JSON.stringify({schema:1,type,...details})+'\n');
    const r=await lignes.next();
    assert(r.value,'Réponse absente à '+type);
    return JSON.parse(r.value);
  }
  async function fermer(){
    if(!p.stdin.writableEnded)p.stdin.end('{"type":"fermer"}\n');
    await fin;
  }
  return {commande,fermer};
}

async function tester(envs){
  const h=client(envs.hote),g=client(envs.invite);
  const A=h.commande,B=g.commande;
  const bilan={};
  try{
    const [a,b]=await Promise.all([A('init'),B('init')]);
    for(const [r,pays,or] of [[a,'fra',700],[b,'ang',600]]){
      assert.equal(r.pays,pays);assert.equal(r.or,or);assert(r.coop.couronnes);
      assert(r.chefs.length>=2&&r.unites.filter(u=>u.commandable).every(u=>u.pays===pays));
      assert(r.vision.length&&r.vision.every(v=>v.png));
      assert(!r.compagnies&&!r.contrat&&!r.guide);
      const connus=new Set(r.lieux.map(n=>n.i));
      assert(r.proprietaires.every((p,i)=>connus.has(i)||p===null));
      assert(r.flottes.filter(f=>!f.moi).every(f=>!f.route&&!f.disponibles));
      assert(Object.keys(r.miniatures).every(k=>k.startsWith(pays+'/')));
      bilan[pays]={or,chefs:r.chefs,nom:r.coop.nom,masques:r.vision.length,villes:r.lieux.length};
    }
    assert.notDeepEqual(a.vision.map(v=>v.cle),b.vision.map(v=>v.cle));
    console.log(bilan);
    assert((await A('ordre',{id:4,vers:'oxford'})).refus);
    assert((await B('ordre',{id:1,vers:'rouen'})).refus);
    assert((await B('pas',{n:1})).refus);
    assert((await B('sauver')).refus);
    const sauvegarde=await A('sauver');
    assert(sauvegarde.refus&&!sauvegarde.partie);
    assert((await B('conseil')).refus);
    assert((await B('depart',{pays:'esp'})).refus);
    const t=await A('conseil');
    assert.equal(t.conseil.pays,'France');
    const ang=await B('actualiser');
    assert(!ang.conseil&&ang.or===600);
    const v=await B('apercu',{id:4,vers:'oxford'});
    assert(v.prevu,v.refus);
    await A('pas',{n:1});
    const refuse=await B('ordre',{id:4,vers:'oxford',jour:v.prevu.jour});
    assert(refuse.refus);
    await B('actualiser');
    for(const [jouer,id,vers] of [[B,4,'oxford'],[A,1,'rouen']]){
      const p=await jouer('apercu',{id,vers});
      assert(p.prevu,p.refus);
      const ordre=await jouer('ordre',{id,vers,jour:p.prevu.jour});
      assert.equal(ordre.ordre?.vers,vers,ordre.refus);
    }
    bilan.ordres=[];
    for(let i=0;i<3;i++){
      const u=await A('pas',{n:64}),v=await B('actualiser');
      assert.equal(u.jour,v.jour);assert.equal(u.or,700);assert.equal(v.or,600);
      const ligne={jour:u.jour};
      for(const [r,pays,id] of [[u,'fra',1],[v,'ang',4]]){
        assert(r.unites.filter(x=>x.commandable).every(x=>x.pays===pays));
        assert(!r.unites.some(x=>x.pays!==pays&&x.route));
        ligne[pays]=r.unites.find(x=>x.id===id).km;
      }
      bilan.ordres.push(ligne);
    }
    for(const pays of ['fra','ang'])assert.notDeepEqual(bilan.ordres[0][pays],bilan.ordres[2][pays]);
    assert.equal((await B('halte',{id:4})).halte,4);
    await g.fermer();
    let r;
    for(let i=0;i<30;i++){
      r=await A('actualiser');
      if(r.coop?.fin)break;
      await attendre(100);
    }
    assert(r.coop.fin&&r.arret);
    assert.equal((await A('pas',{n:64})).jour,r.jour);
    const s=JSON.parse((await A('sauver')).partie);
    assert.deepEqual(s.hum,['fra']);assert.equal(s.peo,'fra');assert.equal(s.day,r.jour);
    const vera=s.armies.find(a=>a.id===4);
    assert(!vera.legs.length);assert.deepEqual([vera.x,vera.y],bilan.ordres.at(-1).ang);
    bilan.sauvegarde={pays:s.peo,jour:s.day};
    ecrire('couronnes-79.json',bilan);
    console.log('Deux pays, deux vues et sauvegarde solo validés.');
  }finally{
    await Promise.allSettled([h.fermer(),g.fermer()]);
  }
}

// Dans le banc seulement, récupérer l'accès au moteur de la page hors ligne.
// Les postes continuent de passer par les deux tubes et n'ont aucun accès à ce banc.
function fonderEtExplorer(){
  const temoin={};
  for(const [pays,depart,arrivee] of [['fra','brest','portroyal'],['ang','plymouth','jamestown']]){
    const a=N[NI[depart]],b=N[NI[arrivee]];
    const site=coSiteXY().filter(s=>coSiteFree(s)).sort((u,v)=>
      Math.hypot(u.x-b.x,u.y-b.y)-Math.hypot(v.x-b.x,v.y-b.y))
      .map(s=>({s,ck:coCheck(s.x,s.y,pays)})).find(t=>t.ck.ok&&ownerN(t.ck.t)===pays);
    if(!site)throw Error('Site introuvable pour '+pays);
    const poste=coCreate(pays,site.s.x,site.s.y,site.ck,60);
    const convoi=comMk(pays,'mer',a,b,{manuf:12},{ret:1,esc:0,charte:{k:'secours',f:null}});
    const decouverte=N.find(n=>!n.col&&n.lon>=-110&&n.lon<=-45&&
      !exKnown('fra',n.x,n.y)&&!exKnown('ang',n.x,n.y)&&
      !Object.values(temoin).some(t=>Math.hypot(n.x-t.x,n.y-t.y)<400));
    if(!decouverte)throw Error('Aucune ville encore inconnue');
    exMark(pays,decouverte.x,decouverte.y,38);
    temoin[pays]={poste:poste.n,convoi:convoi.id,id:decouverte.id,x:decouverte.x,y:decouverte.y};
  }
  return temoin;
}
async function suivre(couronnes){
  const moteur=require('./campagne.cjs'),{ouvrir,sha}=moteur;
  let evaluer;
  moteur.ouvrir=(jouer,options)=>ouvrir(api=>{evaluer=api.ev;return jouer(api)},options);
  try{
    await coordonner(async envs=>{
      const h=client(envs.hote),g=client(envs.invite),A=h.commande,B=g.commande;
      try{
        const [a,b]=await Promise.all([A('init'),B('init')]);
        const temoin=await evaluer('('+fonderEtExplorer+')()');
        const bilan=[];
        for(let i=1;i<=3;i++){
          const u=await A('pas',{n:i===1?64:63});
          // La mise à jour des découvertes a déjà été émise lorsque l'invité consulte la carte.
          const suite=await A('pas',{n:1}),v=await B('actualiser');
          assert.equal(suite.jour,v.jour);assert.equal(Math.floor(v.jour),i);
          for(const [r,pays] of [[u,'fra'],[v,couronnes?'ang':'fra']]){
            const propre=temoin[pays],autre=temoin[pays==='fra'?'ang':'fra'];
            assert(r.postes.some(p=>p.nom===propre.poste));
            assert(!r.postes.some(p=>p.nom===autre.poste));
            assert(r.affretements.some(c=>c.id===propre.convoi));
            assert(!r.affretements.some(c=>c.id===autre.convoi));
            assert(r.suivi&&r.suivi.jours===a.suivi.jours-i);
            if(i===1){
              assert(r.decouvertes?.some(n=>n.id===propre.id));
              assert(!r.decouvertes.some(n=>n.id===autre.id));
              assert(r.voile&&r.voile!==(pays==='fra'?a:b).voile);
            }
          }
          if(!couronnes){
            for(const k of ['postes','affretements','suivi'])assert.deepEqual(suite[k],v[k]);
            if(i===1)assert.equal(u.voile,v.voile);
          }else if(i===1)assert.notEqual(u.voile,v.voile);
          const fiche=r=>({poste:r.postes[0].nom,convoi:r.affretements[0].id,
            km:r.affretements[0].km,voile:r.voile?sha(r.voile):undefined});
          bilan.push({jour:suite.jour,hote:fiche({...suite,voile:u.voile}),invite:fiche(v)});
        }
        for(const p of ['hote','invite'])assert.notDeepEqual(bilan[0][p].km,bilan[2][p].km);
        ecrire('decouvertes-'+(couronnes?'couronnes':'duo')+'.json',{temoin,bilan});
        console.log('Postes, affrètements et voile validés en mode '+(couronnes?'couronnes':'duo'));
      }finally{
        await Promise.allSettled([h.fermer(),g.fermer()]);
      }
    },{couronnes});
  }finally{moteur.ouvrir=ouvrir}
}
(async()=>{
  await coordonner(tester,{couronnes:true});
  await suivre(false);
  await suivre(true);
})().catch(e=>{console.error(e.stack.slice(0,750));process.exitCode=1});
