'use strict';

// Campagne réelle, deux postes, même protocole que le contrôle deux-monde.
// Le serveur ne sert que les ressources de l'édition hors ligne et écoute
// sur la boucle locale. Le salon ?mplocal emploie BroadcastChannel.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs'), http=require('node:http'), path=require('node:path');
const {createHash}=require('node:crypto');
const {once}=require('node:events');
const {sortie,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');

async function serveur(){
  const monde=fs.realpathSync(process.env.BNW_MONDE);
  const source=fs.readFileSync(path.join(monde,'index.html'),'utf8');
  const k=source.lastIndexOf('/* ================= BOUCLE');
  if(k<0)throw Error('Boucle introuvable');
  const html=source.slice(0,k)+'\nwindow.__essai31=c=>eval(c);\n'+source.slice(k);
  const mime={'.css':'text/css','.js':'application/javascript','.woff2':'font/woff2','.jpg':'image/jpeg','.png':'image/png'};
  const srv=http.createServer((q,r)=>{
    const nom=q.url.split('?')[0];
    if(nom==='/index.html'){
      r.writeHead(200,{'Content-Type':'text/html; charset=utf-8'});r.end(html);return;
    }
    const type=mime[path.extname(nom)];
    if(type&&/^\/(carte|lib)\/[a-zA-Z0-9_\-./]+$/.test(nom)&&!nom.includes('..')){
      const fichier=path.join(monde,nom);
      if(fs.existsSync(fichier)&&fs.realpathSync(fichier).startsWith(monde+path.sep)){
        r.writeHead(200,{'Content-Type':type});r.end(fs.readFileSync(fichier));return;
      }
    }
    r.writeHead(404);r.end();
  });
  srv.listen(0,'127.0.0.1');
  await once(srv,'listening');
  return srv;
}

async function session(action){
  const srv=await serveur();
  const base='http://127.0.0.1:'+srv.address().port+'/';
  let br;
  try{
    br=await chromium.launch({headless:true});
    const contexte=await br.newContext({viewport:{width:1600,height:900}});
    const erreurs=[];
    await contexte.route('**/*',route=>route.request().url().startsWith(base)?route.continue():route.abort());
    const ouvrir=async()=>{
      const page=await contexte.newPage();
      page.on('pageerror',e=>erreurs.push(e.message.slice(0,220)));
      page.on('console',m=>{if(m.type()==='error'&&m.text().startsWith('[MP]'))erreurs.push(m.text().slice(0,220))});
      const ev=code=>page.evaluate(s=>window.__essai31(s),code);
      const attendre=(code,timeout=25000)=>page.waitForFunction(s=>window.__essai31(s),code,{timeout,polling:100});
      await page.goto(base+'index.html?mplocal',{timeout:90000});
      await page.waitForSelector('#chgNew',{state:'visible',timeout:90000});
      return {page,ev,attendre};
    };
    const A=await ouvrir();
    await A.page.click('#chgNew');
    await A.page.click('#stPeo [data-peo=fra]');
    await A.page.click('#stGo');
    await A.page.click('#mGo',{timeout:90000});
    await A.ev('S.paused=true;MP.nick="France";mpHost(false)');
    assert.equal(await A.ev('MP.kind'),'local');
    const code=await A.ev('MP.code');
    const B=await ouvrir();
    await B.ev('MP.nick="Angleterre";mpJoin('+JSON.stringify(code)+',"ang")');
    await B.attendre('!!MP.ready',90000);
    assert.equal(await B.ev('MP.kind'),'local');
    for(const p of [A,B]){
      await p.ev('closeModal();S.paused=true;computeVis();true');
      p.jouer=await connecter(p);
      p.initial=await p.jouer({type:'init'});
      p.conseil=async champs=>(await p.jouer({type:'conseil',...champs})).conseil;
      p.signer=async(choisir)=>{
        const q=await p.conseil(),acte=choisir(q);
        assert.ok(acte?.numero>=0,JSON.stringify(acte));
        const r=await p.conseil({generation:q.generation,acte:acte.numero});
        assert.ok(r.ok,r.avis);
        if(p===B)assert.ok(r.transmis);
      };
    }
    const retour=await action(A,B);
    assert.deepEqual(erreurs,[]);
    return retour;
  }finally{
    if(br)await br.close();
    srv.close();
  }
}


async function preuve(A,B){
  const etapes=[];
  const a=A.initial,b=B.initial;
  console.log('Postes',a.pays,a.chefs,b.pays,b.chefs);
  assert.equal(a.pays,'fra');assert.equal(b.pays,'ang');
  assert.equal(await A.ev('humanSides().includes("ang")&&!aiSides().includes("ang")'),true);
  assert.equal(await A.ev('N.length'),await B.ev('N.length'));
  const ensemble=async code=>{await A.attendre(code);await B.attendre(code)};
  const phase=async nom=>{
    await A.ev('mpKfSoon(0);true');
    await B.attendre('MP.pending.length===0&&S.day==='+await A.ev('S.day'));
    const lecture=p=>p.ev('JSON.stringify({jour:S.day,pause:S.paused,or:[S.gold.fra,S.gold.ang],'+
      'marches:S.marches22,conseil:S.conseil30,cours:S.cours23})').then(JSON.parse);
    const hote=await lecture(A);
    // Les positions arrivent avant le registre complet, qui est compressé.
    let invite;
    for(let essai=0;essai<40;essai++){
      invite=await lecture(B);
      if(JSON.stringify(hote)===JSON.stringify(invite))break;
      await B.page.waitForTimeout(125);
    }
    assert.deepEqual(invite,hote,nom);
    const empreinte=createHash('sha256').update(JSON.stringify(hote)).digest('hex');
    console.log(nom,hote.jour,hote.or,hote.pause);
    etapes.push({nom,jour:hote.jour,or:hote.or,pause:hote.pause,empreinte});
  };
  await phase('Ouverture');
  await B.signer(q=>q.finances.edits.find(a=>a.edit==='reserve'));
  await ensemble('S.marches22?.choix.ang?.edit==="reserve"');
  assert.equal(await A.ev('S.marches22.choix.fra?.edit||"libre"'),'libre');
  await B.signer(q=>q.etats[0].actes[0]);
  await ensemble('!!S.conseil30?.pays.ang?.lois[0]');
  await A.signer(q=>q.etats[0].actes[1]);
  await ensemble('!!S.conseil30?.pays.fra?.lois[1]');
  assert.equal(await B.ev('S.conseil30.pays.fra.lois[0]'),false);
  await phase('Édits et privilèges');
  await B.signer(q=>q.cours.find(c=>c.id==='fra').actes[0]);
  await ensemble('S.cours23?.offres.some(o=>o.a==="ang"&&o.b==="fra")');
  await A.signer(q=>q.cours.find(c=>c.id==='ang').actes[0]);
  await ensemble('!!cours23.traite("fra","ang")?.commerce');
  await phase('Traité des deux cours');

  const ordres=[];
  for(const [p,autre] of [[A,B],[B,A]]){
    const a=p.initial, id=a.chefs[0], troupe=a.unites.find(u=>u.id===id);
    const lieu=a.lieux.filter(l=>l.pays===a.pays&&l.id!==troupe.lieu);
    const distance=l=>Math.hypot(l.p[0]-troupe.p[0],l.p[1]-troupe.p[1]);
    lieu.sort((a,b)=>distance(a)-distance(b));
    const vers=lieu[0].id;
    assert.ok((await autre.jouer({type:'ordre',id,vers})).refus,'Une armée appartient à un seul joueur');
    const prevu=await p.jouer({type:'apercu',id,vers});
    assert.ok(prevu.prevu,JSON.stringify(prevu));
    const ordre=await p.jouer({type:'ordre',id,vers});
    assert.equal(ordre.ordre.vers,vers);
    if(p===B)await B.ev('mpGuestDiff();true');
    else await A.ev('mpKfSoon(0);true');
    await ensemble('S.armies.find(a=>a.id==='+id+')?.target===NI['+JSON.stringify(vers)+']');
    ordres.push({pays:a.pays,id,nom:troupe.nom,de:troupe.lieu,vers,jours:prevu.prevu.jours});
  }
  console.log(ordres);
  await phase('Deux marches');
  await B.ev('S.paused=false;mpGuestDiff();true');
  await A.attendre('!S.paused');
  await B.attendre('!S.paused&&MP.pending.length===0');
  await B.ev('S.paused=true;mpGuestDiff();true');
  await ensemble('S.paused');
  await phase('Pause invitée');

  // Sans rendu HTML, conserver l'interpolation d'origine du joueur invité.
  // Sinon l'armée arrivée reste entre deux positions jusqu'au prochain draw.
  for(const p of [A,B])await p.ev('passerEnGodot();true');
  await B.ev('setInterval(mpSmooth,30);true');
  const debut=await A.ev('S.day');
  for(const cible of [4,12,30,32]){
    let jour=await A.ev('S.day');
    while(jour<debut+cible-1e-7){
      const r=await A.jouer({type:'pas',n:Math.min(64,Math.round(64*(cible+debut-jour)))});
      assert.ok(r.jour>jour,'Le calendrier avance');
      jour=r.jour;
    }
    await phase('J + '+cible);
  }
  assert.equal(await B.ev('S.marches22.jour'),30);
  for(const o of ordres){
    const fin='S.armies.find(a=>a.id==='+o.id+')?.at===NI['+JSON.stringify(o.vers)+']';
    await ensemble(fin);
  }
  const position=p=>p.ev('S.armies.filter(a=>'+JSON.stringify(ordres.map(x=>x.id))+'.includes(a.id)).map(a=>[a.id,a.x,a.y,a.units.reduce((n,u)=>n+u.men,0)])');
  const positions=await position(A);
  await B.attendre('!MPSM.m.has("armies:'+ordres[0].id+'")&&!MPSM.m.has("armies:'+ordres[1].id+'")');
  assert.deepEqual(await position(B),positions);
  return {version:A.page.context().browser().version(),mode:'Deux puissances · BroadcastChannel local',ordres,etapes,positions};
}

async function cooperer(){
  const {spawn}=require('node:child_process');
  const {createInterface}=require('node:readline');
  const {coordonner}=require('./synchro.cjs');
  const demarrer=env=>{
    const p=spawn(process.execPath,[path.join(__dirname,'synchro.cjs')],{
      windowsHide:true,env,stdio:['pipe','pipe','inherit']
    });
    const lignes=createInterface({input:p.stdout,crlfDelay:Infinity})[Symbol.asyncIterator]();
    const fin=once(p,'exit');
    const jouer=async(type,details={})=>{
      p.stdin.write(JSON.stringify({schema:1,type,...details})+'\n');
      const {value}=await lignes.next();
      assert.ok(value,'La liaison répond à '+type);
      return JSON.parse(value);
    };
    const fermer=async()=>{
      if(!p.stdin.writableEnded)p.stdin.end('{"type":"fermer"}\n');
      assert.equal((await fin)[0],0);
    };
    return {jouer,fermer};
  };
  return coordonner(async envs=>{
    const A=demarrer(envs.hote),B=demarrer(envs.invite);
    const {setTimeout:attendre}=require('node:timers/promises');
    try{
      const [a,b]=await Promise.all([A.jouer('init'),B.jouer('init')]);
      const chefs=r=>r.unites.filter(u=>u.commandable).map(u=>u.id);
      assert.equal(a.coop.poste,'hote');assert.equal(b.coop.poste,'invite');
      assert.ok(a.coop.connecte&&b.coop.connecte);
      assert.deepEqual(chefs(a),[1]);assert.deepEqual(chefs(b),[2]);
      assert.ok(a.vision.length&&a.vision.every(v=>v.png));
      assert.ok(Object.keys(a.miniatures).length);
      assert.deepEqual(a.vision,b.vision);
      assert.deepEqual(a.miniatures,b.miniatures);
      assert.ok((await B.jouer('actualiser')).identique);
      assert.ok((await B.jouer('ordre',{id:1,vers:'rouen'})).refus);
      assert.ok((await A.jouer('ordre',{id:2,vers:'paris'})).refus);
      assert.ok((await B.jouer('halte',{id:1})).refus);
      assert.ok((await A.jouer('halte',{id:2})).refus);
      assert.ok((await A.jouer('allure',{id:2,jour:0,valeur:'force'})).refus);
      assert.ok((await B.jouer('camp',{id:1,jour:0})).refus);
      const allures=r=>r.unites.find(u=>u.id===2).allure;
      assert.equal(allures(await B.jouer('allure',{id:2,jour:0,valeur:'force'})),'force');
      assert.equal(allures(await A.jouer('actualiser')),'force');
      assert.equal(allures(await B.jouer('allure',{id:2,jour:0,valeur:'norm'})),'norm');
      assert.ok((await B.jouer('ordre',{id:2,vers:'paris'})).refus);
      assert.ok((await B.jouer('conseil')).refus);
      assert.ok((await B.jouer('pas',{n:1})).refus);
      assert.ok((await B.jouer('sauver')).refus);
      assert.ok((await A.jouer('reprise')).refus);
      for(const [poste,id,vers] of [[A,1,'rouen'],[B,2,'paris']]){
        const apercu=await poste.jouer('apercu',{id,vers});
        const ordre=await poste.jouer('ordre',{id,vers,jour:apercu.prevu.jour});
        assert.equal(ordre.ordre.vers,vers);
        assert.equal(ordre.ordre.jours,apercu.prevu.jours);
      }
      const identite=u=>[u.id,u.km,u.vers,u.lieu,u.hommes];
      const etapes=[];
      const avant=await B.jouer('apercu',{id:2,vers:'rouen'});
      for(let i=0;i<11;i++){
        const h=await A.jouer('pas',{n:64});
        const g=await B.jouer('actualiser');
        assert.deepEqual(g.vision,h.vision);
        assert.equal(h.jour,g.jour);
        assert.equal(h.or,g.or);
        assert.deepEqual(h.unites.map(identite),g.unites.map(identite));
        assert.deepEqual(chefs(h),[1]);assert.deepEqual(chefs(g),[2]);
        etapes.push({jour:h.jour,postes:[h.coop.nom,g.coop.nom],
          armees:h.unites.filter(u=>[1,2].includes(u.id)).map(identite)});
      }
      assert.equal(etapes.at(-1).armees.find(u=>u[0]===1)[3],'rouen');
      assert.ok((await B.jouer('ordre',{id:2,vers:'rouen',jour:avant.prevu.jour})).refus,'Aperçu expiré');
      const halte=await B.jouer('halte',{id:2});
      assert.equal(halte.halte,2);
      assert.equal((await A.jouer('actualiser')).unites.find(u=>u.id===2).route.length,0);
      await B.fermer();
      let r;
      for(let i=0;i<30;i++){
        r=await A.jouer('actualiser');
        if(r.coop?.fin)break;
        await attendre(100);
      }
      assert.ok(r.coop.fin&&r.arret,'Suspension dès la sortie de l’invité');
      assert.equal((await A.jouer('pas',{n:64})).jour,r.jour);
      const copie=JSON.parse((await A.jouer('sauver')).partie);
      assert.equal(copie.day,r.jour);
      assert.deepEqual(copie.hum,['fra']);
      assert.ok(!copie.mpP);
      return {etapes,vision:a.vision.length,figurines:Object.keys(a.miniatures).length,
        departInvite:r.coop.fin,repriseSolo:copie.day};
    }finally{
      await Promise.all([A.fermer(),B.fermer()]);
    }
  });
}

(async()=>{
  fs.mkdirSync(sortie,{recursive:true});
  if(!process.argv.includes('--duo')){
    const resultat=await session(preuve);
    ecrire('synchro-campagne.json',resultat);
    console.log('Deux puissances synchronisées pendant 32 jours.');
  }
  if(!process.argv.includes('--puissances')){
    const duo=await cooperer();
    ecrire('synchro-duo.json',duo);
    console.log('Duo français local, deux processus, marches et sauvegarde solo',duo.repriseSolo);
  }
})().catch(e=>{console.error(e);process.exitCode=1});
