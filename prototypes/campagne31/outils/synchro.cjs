'use strict';

// Deux fenêtres sur la même machine. Un seul moteur, un seul
// calendrier. Pas de serveur TCP, d'adresse publique ni de fichier d'identifiants.
// Le lanceur distribue deux clés distinctes dans l'environnement des enfants.
const fs=require('node:fs');
const path=require('node:path');
const net=require('node:net');
const {randomBytes}=require('node:crypto');
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const {createInterface}=require('node:readline');
const cle=()=>randomBytes(24).toString('hex');
const adresse=canal=>'\\\\.\\pipe\\bnw39-'+canal;
const postes=['hote','invite'];
const refus=refus=>({schema:1,refus});
const champsEtat=['jour','date','or','chefs','unites','vision','meteo','commission','service','combat',
  'arret','levees','flottes','chantiers','pontsCoupes','suivi','postes','affretements'];
function instantane(r){
  const image={schema:1};
  for(const k of champsEtat)if(Object.hasOwn(r,k))image[k]=r[k];
  return image;
}

function client(){
  const {BNW_COOP_CANAL:canal,BNW_COOP_CLE:secret}=process.env;
  if(![canal,secret].every(s=>/^[0-9a-f]{48}$/.test(s)))throw Error('Session locale invalide');
  const socket=net.createConnection(adresse(canal));
  socket.once('connect',()=>{
    socket.write(secret+'\n');
    process.stdin.pipe(socket).pipe(process.stdout);
  });
  socket.once('close',()=>process.stdin.destroy());
  socket.on('error',()=>process.exitCode=1);
  process.stdout.on('error',()=>socket.destroy());
}

// Les images de visibilité et les figurines n'arrivent qu'une fois du moteur.
// Chaque poste doit avoir reçu son propre exemplaire avant les seuls deltas.
async function campagne(api,partie){
  const executer=await require('./simulation.cjs').connecter(api);
  await api.ev('passerEnGodot(true);S.paused=true;true');
  // Charger avant de distribuer les postes. Le moteur reclasse les chefs en
  // service dans la partie restaurée. Le fichier et ses métadonnées restent ici.
  const depart=await executer(partie?{type:'charger',partie}:{type:'init'});
  if(depart.refus||depart.pays!=='fra'||!Array.isArray(depart.chefs)||depart.chefs.length<2||
      !depart.chefs.slice(0,2).every(id=>depart.unites.some(u=>u.id===id&&u.commandable)))
    throw Object.assign(Error('Deux généraux requis'),{raison:'pointSalon'});
  const invite=depart.chefs[1];
  const masques=new Map(),figurines=new Map();
  let image,revision=0,occupe=false,proprietaires,voile,lieux;
  const suivis=Object.fromEntries(postes.map((poste,i)=>[poste,{
    poste,nom:depart.unites.find(u=>u.id===depart.chefs[i]).nom,version:0,
    masques:new Set(),figurines:new Set(),proprietaires:null,initialise:false
  }]));

  function enregistrer(r){
    if(!r.unites)return;
    if(r.proprietaires)proprietaires=r.proprietaires;
    if(r.voile)voile=r.voile;
    if(r.lieux||r.decouvertes)lieux=r.lieux||r.decouvertes;
    const actifs=new Set();
    for(const v of r.vision){
      actifs.add(v.cle);
      if(v.png)masques.set(v.cle,v.png);
    }
    for(const k of masques.keys())if(!actifs.has(k))masques.delete(k);
    for(const [k,v] of Object.entries(r.miniatures||{}))figurines.set(k,v);
    // Écarter les résultats privés d'un ordre, d'un contrat ou du Conseil.
    image=instantane(r);
    revision++;
  }
  enregistrer(depart);

  function transmettre(p,fin,supplement={}){
    const r={...supplement,...image,coop:{poste:p.poste,nom:p.nom,connecte:!fin,occupe,fin}};
    const controle=id=>p.poste==='invite'?id===invite:id!==invite;
    r.unites=image.unites.map(u=>u.commandable?{...u,commandable:controle(u.id),partenaire:!controle(u.id)}:u);
    if(r.flottes)r.flottes=r.flottes.map(f=>f.disponibles?
      {...f,disponibles:f.disponibles.filter(a=>a.id!==invite)}:f);
    r.vision=image.vision.map(({png,...v})=>{
      if(!p.masques.has(v.cle))v.png=masques.get(v.cle);
      return v;
    });
    p.masques=new Set(masques.keys());
    delete r.miniatures;
    for(const [k,v] of figurines){
      if(p.figurines.has(k))continue;
      (r.miniatures??={})[k]=v;
      p.figurines.add(k);
    }
    if(proprietaires!==p.proprietaires)r.proprietaires=p.proprietaires=proprietaires;
    // Le partenaire peut avoir sauté plusieurs journées. Reprendre le dernier
    // voile et les lieux découverts même si le pas suivant ne les renvoie plus.
    if(voile!==p.voile)r.voile=p.voile=voile;
    if(lieux!==p.lieux){
      if(r.lieux)r.lieux=lieux;
      else r.decouvertes=lieux;
      p.lieux=lieux;
    }
    if(occupe||fin)r.arret=true;
    p.version=revision;
    return r;
  }

  return async(poste,req,fin)=>{
    const p=suivis[poste],hote=poste==='hote';
    if(!p||req.schema!==1)return refus('Commande non reconnue.');
    if(req.type==='init'&&!p.initialise){
      p.initialise=true;
      return transmettre(p,fin,depart);
    }
    if(!p.initialise)return refus('Initialisation requise.');
    if(req.type==='actualiser'){
      if(!fin&&p.version===revision)return {schema:1,identique:true};
      return transmettre(p,fin);
    }
    if(req.type==='sauver'&&hote&&!occupe)return executer({type:'sauver'});
    if(fin)return transmettre(p,true);
    if(['ordre','apercu','halte','allure','camp'].includes(req.type)){
      if(occupe)return refus('Une bataille est en cours.');
      if((req.id===invite)===hote)return refus('Ce général est commandé par votre partenaire.');
      if(!hote&&req.type==='ordre'){
        const prevus=[p.projet,p.projet?.comparaison];
        const identique=a=>a&&a.jour===image.jour&&req.jour===a.jour&&a.id===req.id&&a.vers===req.vers&&
          (a.via||'')===(req.via||'')&&JSON.stringify(a.point??null)===JSON.stringify(req.point??null);
        if(!prevus.some(identique))return refus('Attendez la pause de l’hôte, puis préparez à nouveau la marche.');
      }
      p.projet=null;
    }else if(!hote)return refus('Seul l’hôte dispose de cette commande.');
    else if((req.type==='marine'&&req.general===invite)||
      (['marche','signer','rompre'].includes(req.type)&&req.id===invite))
      return refus('Ce général est commandé par votre partenaire.');
    else if(req.type==='bataille'){
      if(!occupe||req.action==='choix')return refus('Exercice indisponible en coopération.');
    }else if(!['pas','conseil','pluie','atelier','modele','lever','marche','signer','rompre','marine'].includes(req.type)){
      return refus('Commande indisponible en coopération.');
    }
    const r=await executer(req);
    if(req.type==='apercu')p.projet=r.prevu;
    if(r.bataille&&!occupe){
      occupe=true;
      revision++;
    }
    if(!r.unites)return r;
    occupe=false;
    enregistrer(r);
    return transmettre(p,false,r);
  };
}

// Deux pays humains dans le même registre. Les vues possèdent des caches de
// lieux, d'unités et de visibilité indépendants. La file du coordinateur
// sérialise les changements de point de vue et chaque pas du calendrier.
async function couronnes(api,pays=['fra','ang']){
  if(!Array.isArray(pays)||pays.length!==2||pays[0]===pays[1]||
      !pays.every(k=>['fra','ang','esp','por','hol'].includes(k)))throw Error('Couronnes indisponibles.');
  const {connecter}=require('./simulation.cjs');
  const joueurs={hote:{pays:pays[0],poste:'hote'},invite:{pays:pays[1],poste:'invite'}};
  let actif='',revision=0,occupe=false;
  await api.ev("S.hum="+JSON.stringify(pays)+";S.paused=true;window.__registres79={};true");
  for(const p of Object.values(joueurs)){
    await api.ev("MY='"+p.pays+"';computeVis();true");
    p.commander=await connecter(api);
    await api.ev(`passerEnGodot(true);
      window.__registres79[ME()]={commande31:window.commande31,colonnes35:window.colonnes35,
        flottes40:window.flottes40,armees35:window.armees35,marine40:window.marine40,
        conseil37:window.conseil37,suivi64:window.suivi64,buts64:window.buts64,
        __front38:window.__front38,__dive38:window.__dive38};true`);
    p.masques=new Set();
    p.version=-1;
    p.ids=[];
  }
  async function selectionner(p){
    if(actif===p.pays)return;
    await api.ev("MY='"+p.pays+"';Object.assign(window,window.__registres79[MY]);computeVis();true");
    actif=p.pays;
  }
  function publier(p,r,fin=false){
    if(!r.unites)return r;
    // Le registre commun des contrats inclut les commissions étrangères.
    // La seule commission lisible est déjà filtrée par ME() dans la simulation.
    delete r.compagnies;
    delete r.contrat;
    // Aucune souveraineté derrière le voile. Garder les indices des provinces
    // pour la texture de frontières, et publier les changements de découverte.
    if(r.proprietaires)p.proprietaires=r.proprietaires;
    if(r.lieux||r.decouvertes)p.connus=new Set((r.lieux||r.decouvertes).map(n=>n.i));
    if(r.proprietaires||r.decouvertes)r.proprietaires=p.proprietaires.map((f,i)=>p.connus.has(i)?f:null);
    const initial=!p.image;
    if(initial)p.nom=r.unites.find(u=>u.commandable)?.nom||r.nation;
    p.ids=r.unites.filter(u=>u.commandable).map(u=>u.id);
    // retourCombat reconstruit les masques. Ne renvoyer que ceux dont la
    // fenêtre n'a pas encore de copie depuis sa dernière réponse.
    for(const v of r.vision)if(p.masques.has(v.cle))delete v.png;
    p.masques=new Set(r.vision.map(v=>v.cle));
    p.version=revision;
    const coop={poste:p.poste,pays:p.pays,nom:p.nom,couronnes:true,connecte:!fin,occupe,fin};
    p.image={...instantane(r),coop};
    return {...r,coop};
  }
  return async(poste,req,fin)=>{
    const p=joueurs[poste],hote=poste==='hote';
    if(!p||req.schema!==1)return refus('Commande non reconnue.');
    if(!p.image){
      if(req.type!=='init')return refus('Initialisation requise.');
      await selectionner(p);
      return publier(p,await p.commander({type:'init'}),fin);
    }
    if(req.type==='sauver'&&hote&&!occupe){
      // Une sauvegarde solo contient aussi les marches et la carte de l'autre
      // pays. Ne jamais exposer ce registre tant que l'invité joue.
      if(!fin)return refus('Attendez la déconnexion de l’invité pour conserver cette campagne en solo.');
      await selectionner(p);
      const r=await p.commander({type:'sauver'});
      if(!r.partie)return r;
      // Reprise locale en solo. La deuxième couronne revient à l’IA.
      const s=JSON.parse(r.partie);
      s.hum=[joueurs.hote.pays];
      return {schema:1,partie:JSON.stringify(s)};
    }
    if(fin||occupe&&!hote){
      p.version=revision;
      return {...p.image,arret:true,coop:{...p.image.coop,occupe,fin,connecte:!fin}};
    }
    if(req.type==='actualiser'){
      if(p.version===revision)return {schema:1,identique:true};
      await selectionner(p);
      return publier(p,await p.commander({type:'retourCombat'}));
    }
    if(['ordre','apercu','halte','allure','camp'].includes(req.type)){
      if(occupe||!p.ids.includes(req.id))return refus('Ce chef ne relève pas de votre commandement.');
      if(!hote&&req.type==='ordre'){
        const identique=a=>a&&a.jour===req.jour&&a.id===req.id&&a.vers===req.vers&&
          (a.via||'')===(req.via||'')&&JSON.stringify(a.point??null)===JSON.stringify(req.point??null);
        if(p.version!==revision||![p.projet,p.projet?.comparaison].some(identique))
          return refus('Attendez la pause de l’hôte puis préparez de nouveau la marche.');
      }
      p.projet=null;
    }else if(!hote)return refus('Seul l’hôte dispose de cette commande.');
    else if(req.type==='bataille'){
      if(!occupe||req.action==='choix')return refus('Exercice indisponible en coopération.');
    }else if(!['pas','conseil','pluie','atelier','modele','lever','marche','signer','rompre','marine'].includes(req.type))
      return refus('Commande indisponible en coopération.');
    await selectionner(p);
    const r=await p.commander(req);
    if(req.type==='apercu')p.projet=r.prevu;
    if(r.bataille&&!occupe){
      occupe=true;revision++;
    }
    if(!r.unites)return r;
    occupe=false;revision++;
    return publier(p,r);
  };
}

async function coordonner(ouvrirPostes,options={}){
  const moteur=path.resolve(__dirname,'../moteur');
  if(fs.existsSync(path.join(moteur,'monde'))){
    process.env.BNW_MONDE=path.join(moteur,'monde');
    process.env.PLAYWRIGHT_BROWSERS_PATH=path.join(moteur,'chromium');
  }
  const canal=cle(),droits=new Map(),environnements={};
  for(const poste of postes){
    const secret=cle();
    droits.set(secret,poste);
    environnements[poste]={...process.env,BNW_COOP:poste,BNW_COOP_CLE:secret,BNW_COOP_CANAL:canal};
  }
  const pret=Promise.withResolvers(),presence=Promise.withResolvers(),arret=Promise.withResolvers();
  const clients=new Set();
  let fin=false,file=Promise.resolve();
  function suspendre(){
    fin=true;
    presence.resolve();
  }
  async function servir(socket){
    const entree=createInterface({input:socket,crlfDelay:Infinity});
    let poste;
    socket.setTimeout(10000,()=>socket.destroy());
    for await(const ligne of entree){
      if(!poste){
        poste=droits.get(ligne);
        if(!poste)break;
        droits.delete(ligne);
        socket.setTimeout(0);
        socket.once('close',suspendre);
        if(!droits.size)presence.resolve();
        continue;
      }
      if(ligne.length>4096)break;
      const req=JSON.parse(ligne);
      if(req.type==='fermer')break;
      await presence.promise;
      const emettre=await pret.promise;
      if(socket.destroyed||!emettre)break;
      // Même un ordre simultané à un pas de temps est traité dans la file
      // de la campagne. La simulation n'est jamais appelée en concurrence.
      const travail=file.then(()=>emettre(poste,req,fin));
      file=travail.catch(suspendre);
      const reponse=await travail;
      if(!socket.destroyed)socket.write(JSON.stringify(reponse)+'\n');
    }
    if(poste)suspendre();
    socket.end();
  }
  const serveur=net.createServer(socket=>{
    clients.add(socket);
    socket.once('close',()=>clients.delete(socket));
    socket.on('error',()=>socket.destroy());
    servir(socket).catch(()=>socket.destroy());
  });
  serveur.listen(adresse(canal));
  await once(serveur,'listening');
  let timer;
  presence.promise.then(()=>clearTimeout(timer));
  const {ouvrir}=require('./campagne.cjs');
  let erreur;
  const simulation=ouvrir(async api=>{
    pret.resolve(await (options.couronnes?couronnes(api,options.pays):campagne(api,options.partie)));
    await arret.promise;
  },{godot:true}).catch(e=>{erreur=e;pret.resolve(null);suspendre()});
  try{
    // Le code de reprise ne doit pas être créé si la simulation refuse le point.
    if(options.partie&&!await pret.promise)throw erreur;
    timer=setTimeout(suspendre,options.partie?210000:90000);
    const resultat=await ouvrirPostes(environnements,suspendre);
    if(erreur)throw erreur;
    return resultat;
  }finally{
    suspendre();
    for(const s of clients)s.destroy();
    serveur.close();
    await file;
    arret.resolve();
    await simulation;
    if(erreur)throw erreur;
  }
}

async function duo(executable,projet,options={}){
  const binaire=fs.realpathSync(executable),res=fs.realpathSync(projet);
  const test=process.env.BNW_CONTROLE_40==='1',dossier=process.env.BNW_MESURES;
  if(test&&!dossier)throw Error('BNW_MESURES requis pour le contrôle du duo');
  if(test)fs.mkdirSync(dossier,{recursive:true});
  await coordonner(async(envs,suspendre)=>{
    const jeux=postes.map(async(poste,i)=>{
      const env=envs[poste],args=['--path',res];
      if(test){
        const profil=fs.mkdtempSync(path.join(dossier,'profil-'+poste+'-'));
        env.APPDATA=env.LOCALAPPDATA=profil;
        args.push('--position','-30000,-30000','--resolution','1600x900',
          '--single-window','--audio-driver','Dummy','--disable-crash-handler',
          '--log-file',path.resolve(dossier,'coop-'+poste+'.log'),'--',options.couronnes?'--couronnes':'--duo');
      }else{
        args.push('--position',i?'108,96':'42,45');
      }
      const enfant=spawn(binaire,args,{env,windowsHide:test,stdio:'ignore'});
      try{
        const [code]=await once(enfant,'exit');
        if(code!==0)throw Error('Fenêtre '+poste+' arrêtée avec le code '+code);
      }finally{suspendre()}
    });
    const resultats=await Promise.allSettled(jeux);
    for(const r of resultats)if(r.status==='rejected')throw r.reason;
  },options);
}

module.exports={coordonner,client};
if(require.main===module){
  if(['--duo','--couronnes'].includes(process.argv[2]))duo(process.argv[3],process.argv[4],{couronnes:process.argv[2]==='--couronnes'}).catch(e=>{
    console.error('Coopération locale indisponible.',e.message);
    process.exitCode=1;
  });
  else client();
}
