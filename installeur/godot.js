'use strict';

// Seul le processus principal décide quel binaire lancer. Le dépôt fournit une
// archive de référence et, sur le canal stable, des lots versionnés pour F10.
const raw=process.versions.electron ? require('original-fs') : require('node:fs');
const fs=raw.promises;
const path=require('node:path');
const {createHash, randomUUID}=require('node:crypto');
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const {requete,telecharger,comparer}=require('./transfert');

const edition=Object.freeze({
  version:'V40', numero:'40.0.0', nom:'BNW-V40-Godot', taille:365160172,
  sha:'1165c53a8dc2057684b89eff0bf00b1533fff3f0d6bad54ac47b9c0eeaebd71c',
  manifeste:'2613545b255bc798cf8714c1744c9971a40a4d459b0493547ae4b373cf445630',
  fichiers:3721
});
const depot='Raptor455/BRAVE-NEW-WORLD';
// Marque écrite par Playwright dans les anciens lots (V40 à V250), ignorée à la vérification.
const marque='Campagne/moteur/chromium/chromium_headless_shell-1243/DEPENDENCIES_VALIDATED';
function exiger(ok,raison='invalide'){
  if(!ok)throw Object.assign(new Error(raison),{raison});
}
const numero=/^(?:[1-9]\d{0,7})(?:\.(?:0|[1-9]\d{0,7})){2}$/;
const sha256=/^[0-9a-f]{64}$/;
const dossierValide=/^v-[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/;
const socle={numero:edition.numero,empreinte:edition.manifeste};
// Le nom fait partie de la publication GitHub, jamais d'une URL fournie par le jeu.
// La version de campagne avance indépendamment de la numérotation de Classique.
function publication(r){
  exiger(r && r.draft===false && r.prerelease===false && /^v\d+\.\d+\.\d+$/.test(r.tag_name)
    && Array.isArray(r.assets),'absent');
  const lots=r.assets.filter(a=>typeof a?.name==='string' && a.name.startsWith('BNW-Godot-v1-'));
  if(lots.length){
    const a=lots[0],m=/^BNW-Godot-v1-([\d.]+)-([a-f0-9]{64})\.zip$/.exec(a.name);
    exiger(lots.length===1 && m && numero.test(m[1]) && comparer(m[1],edition.numero)>=0 &&
      /^[a-f0-9]{40}$/.test(r.target_commitish) && a.state==='uploaded' &&
      Number.isSafeInteger(a.size) && a.size>0 && a.size<=1024**3 &&
      /^sha256:[0-9a-f]{64}$/.test(a.digest));
    return {numero:m[1],empreinte:m[2],taille:a.size,sha:a.digest.slice(7),
      url:'https://github.com/'+depot+'/releases/download/'+r.tag_name+'/'+a.name};
  }
  const nom=edition.nom+'.zip';
  const actifs=r.assets.filter(a=>a.name===nom);
  exiger(actifs.length,'absent');
  const a=actifs[0];
  exiger(actifs.length===1 && a.state==='uploaded' && a.size===edition.taille &&
    a.digest==='sha256:'+edition.sha);
  return {...socle,taille:edition.taille,sha:edition.sha,
    url:'https://github.com/'+depot+'/releases/download/'+r.tag_name+'/'+nom};
}
async function somme(f,signal){
  const h=createHash('sha256');
  for await(const bloc of raw.createReadStream(f,{signal,highWaterMark:1024*1024}))h.update(bloc);
  return h.digest('hex');
}
async function repertoire(d){
  const st=await fs.lstat(d);
  exiger(st.isDirectory() && !st.isSymbolicLink());
}
// Un lot hors V40 garde le moteur Godot connu. Les lots publiés jusqu'à la V250
// emportent aussi Node (empreinte connue) et l'ancienne campagne : ils restent
// acceptés comme versions de secours. Les suivants ne contiennent que Godot.
const moteurGodot='ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424';
const moteurNode='f691be7921d1e32d13307f3ed4ef16958d2ea36b69586c5a51043cbd220ca825';
function contenuAdmis(liste){
  const a=nom=>sha256.test(liste['Campagne/'+nom]??'');
  if(liste['Campagne/moteur/godot.exe']!==moteurGodot)return false;
  if(liste['Campagne/moteur/node.exe']!==undefined){
    return liste['Campagne/moteur/node.exe']===moteurNode &&
      ['project.godot','campagne.tscn','campagne.gd','outils/synchro.cjs','moteur/monde/index.html','donnees/monde.json'].every(a);
  }
  // Aucun autre exécutable que Godot ; seuls les .cmd à la racine du lot.
  return ['project.godot','affichage/partie.tscn','donnees/monde.json'].every(a) &&
    !Object.keys(liste).some(n=>n!=='Campagne/moteur/godot.exe' && /\.(exe|dll|com|scr|ps1|bat|cmd)$/i.test(n) && !/^[^/]+\.cmd$/.test(n));
}
async function verifier(racine,signal,progres=()=>{},attendu=socle){
  signal.throwIfAborted();
  await repertoire(racine);
  const fichier=path.join(racine,'empreintes.json');
  const info=await fs.lstat(fichier);
  exiger(info.isFile() && info.size<1024*1024);
  const source=await fs.readFile(fichier);
  exiger(createHash('sha256').update(source).digest('hex')===attendu.empreinte);
  const liste=JSON.parse(source);
  const total=Object.keys(liste).length;
  if(attendu.empreinte===edition.manifeste)exiger(total===edition.fichiers);
  else{
    exiger(total>0 && total<=12000);
    exiger(contenuAdmis(liste));
  }
  // Ne suivre aucune jonction. Refuser aussi une bibliothèque ou un réglage
  // supplémentaire qui changerait le comportement du moteur vérifié.
  const travail=[];
  async function parcourir(rep,prefixe){
    for(const e of await fs.readdir(rep,{withFileTypes:true})){
      signal.throwIfAborted();
      const nom=prefixe+e.name, cible=path.join(rep,e.name);
      exiger(!e.isSymbolicLink());
      if(e.isDirectory())await parcourir(cible,nom+'/');
      else{
        exiger(e.isFile());
        if(nom===marque || nom==='empreintes.json')continue;
        exiger(Object.hasOwn(liste,nom));
        travail.push({cible,nom});
      }
    }
  }
  await parcourir(racine,'');
  exiger(travail.length===total);
  let suivant=0, fait=0, dernier=-1, erreur;
  async function lire(){
    while(!erreur && suivant<travail.length){
      const {cible,nom}=travail[suivant++];
      try{
        signal.throwIfAborted();
        const s=await fs.lstat(cible);
        exiger(s.isFile() && s.size<256*1024*1024);
        const h=s.size>1024*1024 ? await somme(cible,signal)
          : createHash('sha256').update(await fs.readFile(cible)).digest('hex');
        exiger(h===liste[nom]);
        const pct=Math.floor(++fait*100/travail.length);
        if(pct!==dernier){dernier=pct;progres(pct);}
      }catch(e){erreur=e;}
    }
  }
  await Promise.all(Array.from({length:6},lire));
  if(erreur)throw erreur;
  signal.throwIfAborted();
}
async function decompresser(fichier,sortie,signal){
  // tar Windows reçoit uniquement une copie privée dont les octets sont connus.
  const tar=path.join(process.env.SystemRoot,'System32','tar.exe');
  exiger(process.platform==='win32' && raw.existsSync(tar),'extraction');
  const enfant=spawn(tar,['-xf',fichier,'-C',sortie],{windowsHide:true,stdio:'ignore'});
  const arreter=()=>enfant.kill();
  signal.addEventListener('abort',arreter,{once:true});
  try{
    if(signal.aborted)arreter();
    const [code]=await once(enfant,'close');
    signal.throwIfAborted();
    exiger(code===0,'extraction');
  }finally{signal.removeEventListener('abort',arreter);}
}
function commande(racine,archives){
  const projet=path.join(racine,'Campagne'), moteur=path.join(projet,'moteur');
  const exe=path.join(moteur,'godot.exe');
  // Conserver le profil user:// de l'édition V40, et les exports en dehors du paquet.
  const env={...process.env};
  for(const k of Object.keys(env)){
    if(/^(BNW_|NODE_|ELECTRON_|GODOT_|PLAYWRIGHT_)/i.test(k))delete env[k];
  }
  // Seuls les lots de secours d'avant la V251 ont un Chromium à cet endroit.
  env.PLAYWRIGHT_BROWSERS_PATH=path.join(moteur,'chromium');
  env.BNW_ARCHIVES_TEST=archives;
  return {binaire:exe,args:['--path',projet],options:{cwd:projet,env,windowsHide:false,shell:false,stdio:'ignore'}};
}
function godot({profil,ressources,fetcher=globalThis.fetch,incluse}){
  const stock=path.join(profil,'godot-v1'), index=path.join(stock,'actif.json');
  const inclus=path.join(ressources,incluse?'BNW-Godot':edition.nom), archives=path.join(profil,'Archives Godot');
  const racine=f=>f.nom ? path.join(stock,f.nom) : inclus;
  function lireFiche(f){
    if(!f || !dossierValide.test(f.nom) || !sha256.test(f.empreinte))return null;
    // Index V41 antérieur au versionnage indépendant de Godot.
    const num=f.numero ?? (f.empreinte===edition.manifeste ? edition.numero : null);
    if(!numero.test(num) || comparer(num,edition.numero)<0)return null;
    return {numero:num,nom:f.nom,empreinte:f.empreinte};
  }
  async function etatLocal(){
    let liste=[],pause=false;
    try{
      await repertoire(stock);
      const st=await fs.lstat(index);
      exiger(st.isFile() && st.size<=2048);
      const info=JSON.parse(await fs.readFile(index,'utf8'));
      liste=[lireFiche(info),lireFiche(info.precedent)].filter(Boolean);
      pause=info.pause===true;
    }catch{ /* Première ouverture ou index illisible. */ }
    const integree=incluse || socle;
    if(raw.existsSync(path.join(inclus,'empreintes.json'))){
      liste=liste.filter(f=>comparer(f.numero,integree.numero)>=0);
      liste.push(integree);
    }
    const presents=liste.filter(f=>raw.existsSync(path.join(racine(f),'empreintes.json')));
    return {liste:presents,pause};
  }
  async function statut(){
    const {liste,pause}=await etatLocal();
    const [actif,precedent]=liste;
    return {present:!!actif,numero:actif?.numero,
      precedent:precedent && actif.numero!==precedent.numero ? precedent.numero : undefined,pause};
  }
  async function dossier(){
    await fs.mkdir(archives,{recursive:true});
    await repertoire(archives);
    return archives;
  }
  async function activer(actif,precedent,pause,signal){
    await fs.mkdir(stock,{recursive:true});
    await repertoire(stock);
    const tmp=path.join(stock,'index-'+randomUUID()+'.tmp');
    try{
      await fs.writeFile(tmp,JSON.stringify({...actif,precedent:precedent?.nom?precedent:undefined,pause}),{flag:'wx'});
      signal.throwIfAborted();
      await fs.rename(tmp,index);
    }finally{await fs.unlink(tmp).catch(()=>{});}
  }
  // Ne retirer que des lots créés ici, explicitement écartés après validation.
  // Les exports et les sauvegardes résident en dehors de godot-v1.
  async function oublier(fiche,gardes){
    if(!fiche?.nom || !dossierValide.test(fiche.nom) || gardes.some(g=>g?.nom===fiche.nom))return;
    const dir=racine(fiche);
    try{
      await repertoire(dir);
      if(await somme(path.join(dir,'empreintes.json'))!==fiche.empreinte)return;
      await fs.rm(dir,{recursive:true,force:true,maxRetries:2});
    }catch{ /* Un fichier utilisé ne doit pas annuler la mise à jour. */ }
  }
  async function retour(signal,etat){
    const {liste}=await etatLocal();
    const [,precedent,suite]=liste;
    exiger(precedent,'absent');
    await verifier(racine(precedent),signal,pct=>etat('controle',pct),precedent);
    await activer(precedent,suite,true,signal);
    await oublier(liste[0],[precedent,suite]);
  }
  async function installer({source,signal,etat,publicationStable,automatique=false}){
    signal.throwIfAborted();
    const {liste,pause}=await etatLocal();
    const [actif,precedent]=liste;
    if(automatique && (!actif || pause))return pause?'pause':'absent';
    let cible={...socle,taille:edition.taille,sha:edition.sha};
    if(source){
      const info=await fs.lstat(source);
      exiger(info.isFile() && info.size===edition.taille);
    }else{
      etat('recherche');
      let r=publicationStable;
      if(!r){
        const reponse=await requete(fetcher,'https://api.github.com/repos/'+depot+'/releases/latest',
          AbortSignal.any([signal,AbortSignal.timeout(12000)]));
        r=await reponse.json();
      }
      signal.throwIfAborted();
      cible=publication(r);
    }
    if(actif){
      const ordre=comparer(cible.numero,actif.numero);
      if(ordre<0){
        if(automatique)return 'local';
        exiger(false,'ancienne');
      }
      if(!ordre && automatique)return 'pret';
    }
    const cibleInfo={numero:cible.numero,empreinte:cible.empreinte};
    await fs.mkdir(stock,{recursive:true});
    await repertoire(stock);
    const tmp=await fs.mkdtemp(path.join(stock,'lot-'));
    try{
      const zip=path.join(tmp,'source.zip');
      if(source){
        etat('copie');
        await fs.copyFile(source,zip,raw.constants.COPYFILE_EXCL);
        exiger(await somme(zip,signal)===cible.sha);
      }else{
        etat('transfert',0,cible.numero);
        await telecharger(fetcher,cible,zip,AbortSignal.any([signal,AbortSignal.timeout(20*60*1000)]),
          pct=>etat('transfert',pct,cible.numero));
      }
      signal.throwIfAborted();
      if(actif?.empreinte===cible.empreinte && actif.numero===cible.numero){
        try{
          await verifier(racine(actif),signal,pct=>etat('controle',pct),actif);
          await activer(actif,precedent,false,signal);
          return 'installe';
        }catch{signal.throwIfAborted();}
      }
      etat('extraction');
      await decompresser(zip,tmp,signal);
      const lot=path.join(tmp,cible.sha===edition.sha ? edition.nom : 'BNW-Godot');
      etat('controle',0);
      await verifier(lot,signal,pct=>etat('controle',pct),cibleInfo);
      const fiche={...cibleInfo,nom:'v-'+randomUUID()};
      signal.throwIfAborted();
      await fs.rename(lot,racine(fiche));
      // Deux versions dans le profil, puis le socle intégré comme ultime recours.
      const dernier=actif && actif.numero!==fiche.numero ? actif : precedent;
      try{await activer(fiche,dernier,false,signal);}
      catch(e){await oublier(fiche,[]);throw e;}
      for(const f of liste)await oublier(f,[fiche,dernier]);
      return 'installe';
    }finally{
      await fs.rm(tmp,{recursive:true,force:true,maxRetries:3}).catch(()=>{});
    }
  }
  async function preparer(signal,etat){
    const {liste}=await etatLocal();
    exiger(liste.length,'absent');
    for(const [i,fiche] of liste.entries()){
      try{
        await verifier(racine(fiche),signal,pct=>etat('controle',pct),fiche);
      }catch{
        signal.throwIfAborted();
        continue;
      }
      if(i>0)await activer(fiche,liste[i+1],true,signal);
      return commande(racine(fiche),await dossier());
    }
    exiger(false);
  }
  return {present:async()=>(await statut()).present,statut,installer,preparer,dossier,retour};
}
module.exports={godot,edition,verifier,publication,commande,contenuAdmis};
