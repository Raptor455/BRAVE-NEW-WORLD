'use strict';

// Les mises à jour classiques changent uniquement le contenu servi sur jeu://app.
// original-fs traite les ASAR comme des fichiers pour les transferts et les empreintes.
const raw = process.versions.electron ? require('original-fs') : require('node:fs');
const fs = raw.promises;
const path = require('node:path');
const {createHash, randomUUID} = require('node:crypto');
const {spawn} = require('node:child_process');
const {once} = require('node:events');
const {pipeline} = require('node:stream/promises');
const {Transform} = require('node:stream');
const depot = 'Raptor455/BRAVE-NEW-WORLD';
const derniere = 'https://api.github.com/repos/'+depot+'/releases/latest';
const paquet = 'BNW-jeu-v1.asar';
const numero = /^(?:0|[1-9]\d{0,7})(?:\.(?:0|[1-9]\d{0,7})){2}$/;
const empreinte = /^[0-9a-f]{64}$/;
const MiB = 1024*1024;

function exiger(ok, code='invalide') {
  if (!ok) throw Object.assign(new Error(code), {raison:code});
}
function comparer(a,b) {
  exiger(numero.test(a) && numero.test(b));
  const [x,y,z]=a.split('.').map(Number), [i,j,k]=b.split('.').map(Number);
  return x-i || y-j || z-k;
}
function publication(r, actuel) {
  exiger(r?.prerelease===false && r.draft===false && /^v/.test(r.tag_name)
    && /^[a-f0-9]{40}$/.test(r.target_commitish));
  const version=r.tag_name.slice(1);
  if (comparer(version,actuel)<=0) return null;
  // Compatibilité avec les publications antérieures au paquet de contenu.
  const ancien=!r.assets.some(a=>a.name===paquet);
  if (ancien) exiger(!r.assets.some(a=>/^BNW-jeu-/.test(a.name)), 'format');
  const nom=ancien ? 'Brave-New-World-installation-'+version+'.exe' : paquet;
  const a=r.assets.find(x=>x.name===nom);
  exiger(a?.state==='uploaded' && /^sha256:[0-9a-f]{64}$/.test(a.digest)
    && Number.isSafeInteger(a.size) && a.size>0 && a.size<=(ancien?400:180)*MiB);
  return {version,revision:r.target_commitish,ancien,taille:a.size,sha:a.digest.slice(7),
    url:'https://github.com/'+depot+'/releases/download/v'+version+'/'+nom};
}
async function hash(fichier) {
  const h=createHash('sha256');
  for await (const bloc of raw.createReadStream(fichier)) h.update(bloc);
  return h.digest('hex');
}
async function requete(fetcher, url, signal) {
  const r=await fetcher(url, {signal, headers:{'User-Agent':'Brave-New-World-Launcher','Cache-Control':'no-cache'}});
  exiger(r.ok && r.body, r.status===403 || r.status===429 ? 'limite' : 'reseau');
  return r;
}
async function telecharger(fetcher, cible, fichier, signal, progres) {
  const r=await requete(fetcher,cible.url,signal);
  const h=createHash('sha256');
  let taille=0, precedent=-1;
  const mesure=new Transform({transform(bloc, enc, cb) {
    taille+=bloc.length;
    if (taille>cible.taille) return cb(Object.assign(new Error('taille'),{raison:'invalide'}));
    h.update(bloc);
    const pct=Math.floor(100*taille/cible.taille);
    if (pct!==precedent) { precedent=pct; progres(pct); }
    cb(null,bloc);
  }});
  await pipeline(r.body,mesure,raw.createWriteStream(fichier,{flags:'wx'}),{signal});
  exiger(taille===cible.taille && h.digest('hex')===cible.sha);
}

// Lecture des anciennes archives NSIS sur les PC équipés de 7-Zip.
// -so écrit uniquement le membre demandé dans un fichier dont nous choisissons le nom.
function septZip() {
  const exe=path.join(process.env.ProgramFiles || 'C:\\Program Files','7-Zip','7z.exe');
  exiger(process.platform==='win32' && raw.existsSync(exe),'format');
  return exe;
}
async function extraire(archive,membre,sortie,signal) {
  const proc=spawn(septZip(),['x','-so','-bd','-y',archive,membre],
    {windowsHide:true,stdio:['ignore','pipe','ignore'],signal});
  try {
    const [[code]]=await Promise.all([once(proc,'close'),
      pipeline(proc.stdout,raw.createWriteStream(sortie,{flags:'wx'}),{signal})]);
    exiger(code===0,'extraction');
  } finally { if (proc.exitCode===null) proc.kill(); }
}
async function ancienPaquet(dir, signal) {
  const inter=path.join(dir,'app.7z');
  await extraire(path.join(dir,'source.bin'),'$PLUGINSDIR\\app-64.7z',inter,signal);
  await extraire(inter,'resources\\app.asar',path.join(dir,'jeu.bin'),signal);
}

async function valider(root,fiche) {
  const rapport=await require('./diagnostic')(root,fiche.version).report();
  exiger(!rapport.issues.length && rapport.canal==='stable' && rapport.revision===fiche.revision);
  const contenu=require('node:fs/promises');
  for (const f of ['carte/monde/monde.json','carte/monde/cotes.json','carte/monde/fleuves.json',
                   'lib/three.min.js','lib/d3-delaunay.min.js','lib/peerjs.min.js','lib/polices.css']) {
    exiger((await contenu.stat(path.join(root,f))).size>0);
  }
}

function lanceur({dossier,base,afficher,fetcher=globalThis.fetch,verifier=valider, enLigne=true}) {
  const index=path.join(dossier,'actif.json');
  let actif=base, operation, fermeture=false;
  const etat=(phase,infos={})=>afficher({phase,version:actif.version,...infos});
  const racine=fiche=>path.join(dossier,fiche.nom,fiche.ancien?'jeu':'');
  async function local() {
    let historique=[];
    try {
      const liste=JSON.parse(await fs.readFile(index,'utf8'));
      exiger(Array.isArray(liste));
      historique=liste.slice(0,2).filter(f=>typeof f?.version==='string' && numero.test(f.version)
        && /^[a-f0-9]{40}$/.test(f.revision) && empreinte.test(f.sha)
        && /^[a-f0-9-]{36}\.asar$/.test(f.nom) && typeof f.ancien==='boolean');
    } catch { /* Premier lancement ou index illisible : le jeu livré reste disponible. */ }
    // Seulement les archives du lanceur et les transferts abandonnés, jamais le profil.
    for (const nom of await fs.readdir(dossier).catch(()=>[])) {
      if (/^[a-f0-9-]{36}\.asar$/.test(nom) && !historique.some(f=>f.nom===nom))
        await fs.unlink(path.join(dossier,nom)).catch(()=>{});
      if (/^transfert-[a-zA-Z0-9]{6}$/.test(nom))
        await fs.rm(path.join(dossier,nom),{recursive:true,force:true}).catch(()=>{});
    }
    for (const f of historique) {
      if (comparer(f.version,base.version)<=0) continue;
      try {
        exiger(await hash(path.join(dossier,f.nom))===f.sha);
        const root=racine(f);
        await verifier(root,f);
        actif={version:f.version,root,fiche:f};
        break;
      } catch { /* Essayer l'archive précédente, puis le jeu fourni. */ }
    }
  }
  async function appliquer(cible,annulation) {
    if (cible.ancien) septZip();
    await fs.mkdir(dossier,{recursive:true});
    const dir=await fs.mkdtemp(path.join(dossier,'transfert-'));
    const signal=AbortSignal.any([annulation,AbortSignal.timeout(10*60*1000)]);
    const infos={cible:cible.version,taille:cible.taille};
    try {
      const fichier=path.join(dir,'jeu.bin');
      etat('transfert',{...infos,pct:0});
      await telecharger(fetcher,cible,cible.ancien?path.join(dir,'source.bin'):fichier,
        signal,pct=>etat('transfert',{...infos,pct}));
      etat('controle',infos);
      if (cible.ancien) await ancienPaquet(dir,signal);
      signal.throwIfAborted();
      const fiche={version:cible.version,revision:cible.revision,ancien:cible.ancien,
        sha:await hash(fichier),nom:randomUUID()+'.asar'};
      exiger(cible.ancien || fiche.sha===cible.sha);
      await fs.rename(fichier,path.join(dossier,fiche.nom));
      const root=racine(fiche);
      try { await verifier(root,fiche); }
      catch { exiger(false,'invalide'); }
      signal.throwIfAborted();
      // Validation et bascule sur le même volume. Aucun fichier ouvert du jeu n'est remplacé.
      const tmp=path.join(dir,'nouveau.json');
      await fs.writeFile(tmp,JSON.stringify([fiche,actif.fiche].filter(Boolean)));
      signal.throwIfAborted();
      await fs.rename(tmp,index);
      actif={version:fiche.version,root,fiche};
    } finally { await fs.rm(dir,{recursive:true,force:true,maxRetries:2}).catch(()=>{}); }
  }
  async function controler(signal,initial) {
    try {
      if (initial) await local();
      if (!enLigne) return etat('local');
      etat('recherche');
      const r=await requete(fetcher,derniere,AbortSignal.any([signal,AbortSignal.timeout(8000)]));
      const cible=publication(await r.json(),actif.version);
      signal.throwIfAborted();
      if (!cible) return etat('pret');
      await appliquer(cible,signal);
      etat('installe');
    } catch(e) {
      const code=['ENOSPC','EACCES','EPERM','EROFS','EBUSY'].includes(e.code)?'disque':e.raison;
      etat(signal.aborted?'local':'erreur',{raison:code||'reseau'});
    }
  }
  function rechercher(initial=false) {
    if (fermeture || operation) return operation?.promesse;
    const ctrl=new AbortController();
    operation={ctrl,promesse:controler(ctrl.signal,initial).finally(()=>{operation=null;})};
    return operation.promesse;
  }
  return {rechercher,annuler:()=>operation?.ctrl.abort(),
    async jouer() {
      if (fermeture || operation) return;
      fermeture=true;
      etat('ouverture');
      return actif;
    }};
}
module.exports={lanceur,publication,comparer,valider,ancienPaquet,requete,telecharger};
