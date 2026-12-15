'use strict';

// Seul le processus principal décide quel binaire lancer. Le dépôt fournit une
// archive versionnée, dont les deux empreintes sont figées à la construction.
const raw=process.versions.electron ? require('original-fs') : require('node:fs');
const fs=raw.promises;
const path=require('node:path');
const {createHash, randomUUID}=require('node:crypto');
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const {requete,telecharger}=require('./maj');

const edition=Object.freeze({
  version:'V40', nom:'BNW-V40-Godot', taille:365160172,
  sha:'1165c53a8dc2057684b89eff0bf00b1533fff3f0d6bad54ac47b9c0eeaebd71c',
  manifeste:'2613545b255bc798cf8714c1744c9971a40a4d459b0493547ae4b373cf445630',
  fichiers:3721
});
const depot='Raptor455/BRAVE-NEW-WORLD';
const marque='Campagne/moteur/chromium/chromium_headless_shell-1243/DEPENDENCIES_VALIDATED';
function exiger(ok,raison='invalide'){
  if(!ok)throw Object.assign(new Error(raison),{raison});
}
function publication(r){
  exiger(r && r.draft===false && r.prerelease===false && /^v\d+\.\d+\.\d+$/.test(r.tag_name)
    && Array.isArray(r.assets),'absent');
  const nom=edition.nom+'.zip';
  const actifs=r.assets.filter(a=>a.name===nom);
  exiger(actifs.length,'absent');
  const a=actifs[0];
  exiger(actifs.length===1 && a.state==='uploaded' && a.size===edition.taille &&
    a.digest==='sha256:'+edition.sha);
  return {taille:edition.taille,sha:edition.sha,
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
async function verifier(racine,signal,progres=()=>{}){
  signal.throwIfAborted();
  await repertoire(racine);
  const fichier=path.join(racine,'empreintes.json');
  const info=await fs.lstat(fichier);
  exiger(info.isFile() && info.size<1024*1024);
  const source=await fs.readFile(fichier);
  exiger(createHash('sha256').update(source).digest('hex')===edition.manifeste);
  const liste=JSON.parse(source);
  exiger(Object.keys(liste).length===edition.fichiers);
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
  exiger(travail.length===edition.fichiers);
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
function commande(racine,duo,archives){
  const projet=path.join(racine,'Campagne'), moteur=path.join(projet,'moteur');
  const exe=path.join(moteur,'godot.exe');
  // Conserver le profil user:// de l'édition V40, et les exports en dehors du paquet.
  const env={...process.env};
  for(const k of Object.keys(env)){
    if(/^(BNW_|NODE_|ELECTRON_|GODOT_|PLAYWRIGHT_)/i.test(k))delete env[k];
  }
  env.PLAYWRIGHT_BROWSERS_PATH=path.join(moteur,'chromium');
  env.BNW_ARCHIVES_TEST=archives;
  return {
    binaire:duo?path.join(moteur,'node.exe'):exe,
    args:duo?[path.join(projet,'outils','synchro.cjs'),'--duo',exe,projet]:['--path',projet],
    options:{cwd:projet,env,windowsHide:duo,shell:false,stdio:'ignore'}
  };
}
function godot({profil,ressources,fetcher=globalThis.fetch}){
  const stock=path.join(profil,'godot-v1'), index=path.join(stock,'actif.json');
  const inclus=path.join(ressources,edition.nom);
  const archives=path.join(profil,'Archives Godot');
  const actif=async()=>{
    try{
      await repertoire(stock);
      const st=await fs.lstat(index);
      exiger(st.isFile() && st.size<512);
      const info=JSON.parse(await fs.readFile(index,'utf8'));
      exiger(info.empreinte===edition.manifeste && /^v-[a-f0-9-]{36}$/.test(info.nom));
      return path.join(stock,info.nom);
    }catch{return null;}
  };
  async function candidats(){
    const chemins=[await actif(),inclus].filter(Boolean);
    return chemins.filter(p=>raw.existsSync(path.join(p,'empreintes.json')));
  }
  async function dossier(){
    await fs.mkdir(archives,{recursive:true});
    await repertoire(archives);
    return archives;
  }
  async function installer({source,signal,etat}){
    signal.throwIfAborted();
    await fs.mkdir(stock,{recursive:true});
    await repertoire(stock);
    const tmp=await fs.mkdtemp(path.join(stock,'lot-'));
    try{
      const zip=path.join(tmp,'source.zip');
      if(source){
        const info=await fs.lstat(source);
        exiger(info.isFile() && info.size===edition.taille);
        etat('copie');
        await fs.copyFile(source,zip,raw.constants.COPYFILE_EXCL);
        exiger(await somme(zip,signal)===edition.sha);
      }else{
        etat('recherche');
        const r=await requete(fetcher,'https://api.github.com/repos/'+depot+'/releases/latest',
          AbortSignal.any([signal,AbortSignal.timeout(12000)]));
        const cible=publication(await r.json());
        signal.throwIfAborted();
        await telecharger(fetcher,cible,zip,AbortSignal.any([signal,AbortSignal.timeout(15*60*1000)]),
          pct=>etat('transfert',pct));
      }
      signal.throwIfAborted();
      const precedent=await actif();
      if(precedent){
        try{
          await verifier(precedent,signal,pct=>etat('controle',pct));
          return;
        }catch{signal.throwIfAborted();}
      }
      etat('extraction');
      await decompresser(zip,tmp,signal);
      const lot=path.join(tmp,edition.nom);
      etat('controle',0);
      await verifier(lot,signal,pct=>etat('controle',pct));
      const nom='v-'+randomUUID();
      const pointeur=path.join(tmp,'actif.json');
      await fs.writeFile(pointeur,JSON.stringify({nom,empreinte:edition.manifeste}),{flag:'wx'});
      signal.throwIfAborted();
      // Point de validation, aucune modification de la copie précédente.
      await fs.rename(lot,path.join(stock,nom));
      await fs.rename(pointeur,index);
    }finally{
      await fs.rm(tmp,{recursive:true,force:true,maxRetries:3}).catch(()=>{});
    }
  }
  async function preparer(duo,signal,etat){
    const chemins=await candidats();
    exiger(chemins.length,'absent');
    for(const racine of chemins){
      try{
        await verifier(racine,signal,pct=>etat('controle',pct));
      }catch{
        signal.throwIfAborted();
        continue;
      }
      return commande(racine,duo,await dossier());
    }
    exiger(false);
  }
  return {present:async()=>!!(await candidats()).length,installer,preparer,dossier};
}
module.exports={godot,edition,verifier,publication,commande};
