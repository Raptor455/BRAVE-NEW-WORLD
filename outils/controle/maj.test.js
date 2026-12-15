'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs/promises');
const os=require('node:os');
const path=require('node:path');
const {createHash}=require('node:crypto');
const {lanceur,publication,comparer}=require('../../installeur/maj');

const base={version:'233.0.9',root:'embarque'};
const octets=Buffer.from('archive de contrôle');
function release(version='233.0.10') {
  return {draft:false,prerelease:false,tag_name:'v'+version,target_commitish:'b'.repeat(40),
    assets:[{name:'BNW-jeu-v1.asar',state:'uploaded',size:octets.length,
      digest:'sha256:'+createHash('sha256').update(octets).digest('hex')}]};
}
async function banc(t) {
  const dossier=await fs.mkdtemp(path.join(os.tmpdir(),'bnw-maj-'));
  t.after(()=>fs.rm(dossier,{recursive:true,force:true}));
  const etats=[];
  const b={dossier,etats,publication:release(),reponse:()=>new Response(octets),lectures:0};
  b.demarrer=(options={})=>lanceur({base,dossier,afficher:e=>etats.push(e),
    verifier:async root=>assert.deepEqual(await fs.readFile(root),octets),
    fetcher:async (url,opt)=>{
      b.lectures++;
      if (url.endsWith('/latest')) return Response.json(b.publication);
      assert.match(url,/^https:\/\/github.com\/Raptor455\/BRAVE-NEW-WORLD\/releases\/download\/v[\d.]+\/BNW-jeu-v1\.asar$/);
      return b.reponse(opt.signal);
    },...options});
  b.etat=()=>etats.at(-1);
  return b;
}
test('comparaison numérique et aucun retour à une version antérieure',()=>{
  assert.ok(comparer('233.0.10','233.0.9')>0);
  for (const v of ['233.0.8','233.0.9','232.9.99'])
    assert.equal(publication(release(v),base.version),null);
});
test('ni brouillon, ni préversion, ni chemin ou empreinte libres',()=>{
  for (const modif of [{draft:true},{prerelease:true},{tag_name:'v233.0.10-rc.1'},
    {target_commitish:'main'},{tag_name:'v../../x'},{assets:[]}]){
    assert.throws(()=>publication({...release(),...modif},base.version));
  }
  for (const modif of [{digest:null},{size:1e10},{size:0},{state:'uploading'}]){
    const r=release();Object.assign(r.assets[0],modif);
    assert.throws(()=>publication(r,base.version));
  }
});
test('priorité au contenu, sans repli vers une autre archive si le format est incompatible',()=>{
  const r=release(),a={...r.assets[0],name:'Brave-New-World-installation-233.0.10.exe'};
  r.assets.unshift(a);assert.equal(publication(r,base.version).ancien,false);
  r.assets[1].name='BNW-jeu-v2.asar';assert.throws(()=>publication(r,base.version));
  r.assets.pop();assert.equal(publication(r,base.version).ancien,true);
});
test('une vérification à la fois, pas de jeu pendant la copie et ouverture unique',async t=>{
  const b=await banc(t),m=b.demarrer();
  const p=m.rechercher(true);
  assert.equal(m.rechercher(),p);
  assert.equal(await m.jouer(),undefined);
  await p;
  assert.equal(b.lectures,2);assert.equal(b.etat().phase,'installe');
  assert.ok(b.etats.some(e=>e.phase==='transfert' && e.pct===100));
  const jeu=await m.jouer();
  assert.equal(jeu.version,'233.0.10');assert.equal(await m.jouer(),undefined);
  await m.rechercher();assert.equal(b.lectures,2);
  const reprise=b.demarrer();
  await reprise.rechercher(true);
  assert.equal(b.lectures,3);assert.equal(b.etat().phase,'pret');
  assert.equal((await reprise.jouer()).root,jeu.root);
});
test('hors ligne puis nouvelle tentative sans perdre le contenu vérifié',async t=>{
  const b=await banc(t);
  await b.demarrer().rechercher(true);
  const suivant=b.demarrer({fetcher:async()=>{throw Error('hors ligne')}});
  await suivant.rechercher(true);
  assert.equal(b.etat().raison,'reseau');
  assert.equal((await suivant.jouer()).version,'233.0.10');
});
test('archive tronquée, trop longue ou falsifiée et contrôle métier en échec',async t=>{
  const b=await banc(t);
  for (const donnees of [octets.subarray(1),Buffer.concat([octets,octets]),Buffer.alloc(octets.length)]){
    b.reponse=()=>new Response(donnees);
    const m=b.demarrer();await m.rechercher(true);
    assert.equal(b.etat().phase,'erreur');assert.deepEqual(await m.jouer(),base);
    assert.deepEqual(await fs.readdir(b.dossier),[]);
  }
  b.reponse=()=>new Response(octets);
  const invalide=b.demarrer({verifier:async()=>{throw Error('manifeste absent')}});
  await invalide.rechercher(true);
  assert.deepEqual(await invalide.jouer(),base);
  await assert.rejects(fs.stat(path.join(b.dossier,'actif.json')),{code:'ENOENT'});
});
test('annuler un téléchargement, rester hors ligne puis réessayer',async t=>{
  const b=await banc(t),m=b.demarrer();
  let debloquer;
  const debut=new Promise(ok=>{debloquer=ok;});
  b.reponse=signal=>new Promise((ok,ko)=>{
    signal.addEventListener('abort',()=>ko(signal.reason),{once:true});debloquer();
  });
  const essai=m.rechercher(true);await debut;m.annuler();await essai;
  assert.equal(b.etat().phase,'local');
  assert.deepEqual(await fs.readdir(b.dossier),[]);
  b.reponse=()=>new Response(octets);
  await m.rechercher();assert.equal((await m.jouer()).version,'233.0.10');
});
test('revenir au dernier contenu intact puis au jeu fourni en cas de corruption locale', async t=>{
  const b=await banc(t),m=b.demarrer();
  await m.rechercher(true);b.publication=release('233.0.11');await m.rechercher();
  const dernier=await m.jouer();
  await fs.writeFile(dernier.root,'corrompu');
  const secours=b.demarrer({enLigne:false});await secours.rechercher(true);
  const precedent=await secours.jouer();
  assert.equal(precedent.version,'233.0.10');
  await fs.unlink(precedent.root);
  const local=b.demarrer({enLigne:false});await local.rechercher(true);
  assert.deepEqual(await local.jouer(),base);
});

// Paquet optionnel du lanceur V41. Ces contrôles ne lancent aucun binaire.
const natif=require('../../installeur/godot');
function stableGodot(){
  const fiche=release();
  fiche.assets.push({name:natif.edition.nom+'.zip',state:'uploaded',size:natif.edition.taille,
    digest:'sha256:'+natif.edition.sha,browser_download_url:'https://example.invalid/fichier'});
  return fiche;
}
test('le paquet Godot validé et le contenu classique coexistent sur la même publication',()=>{
  const fiche=stableGodot();
  assert.equal(publication(fiche,base.version).version,'233.0.10');
  const cible=natif.publication(fiche);
  assert.equal(cible.url,'https://github.com/Raptor455/BRAVE-NEW-WORLD/releases/download/v233.0.10/BNW-V40-Godot.zip');
  assert.equal(cible.taille,natif.edition.taille);
});
test('Godot refuse les préversions, les archives ambiguës et toute autre empreinte',()=>{
  for(const changer of [
    r=>r.draft=true, r=>r.prerelease=true, r=>r.tag_name='v1.2.3/ailleurs',
    r=>r.assets.pop(),r=>r.assets.push(r.assets[1]),r=>r.assets[1].size++,
    r=>r.assets[1].state='new',r=>r.assets[1].digest='sha256:'+'1'.repeat(64)
  ]){
    const r=stableGodot();changer(r);assert.throws(()=>natif.publication(r));
  }
});
test('Godot lance directement les exécutables prévus et isole les commandes du duo',()=>{
  const racine=path.resolve('répertoire de test & espaces');
  const profil=path.join(racine,'parties');
  const solo=natif.commande(racine,false,profil), duo=natif.commande(racine,true,profil);
  assert.equal(solo.options.shell,false);
  assert.equal(solo.options.env.BNW_ARCHIVES_TEST,profil);
  assert.equal(solo.options.env.NODE_OPTIONS,undefined);
  assert.equal(solo.options.env.BNW_COOP,undefined);
  assert.equal(solo.binaire,path.join(racine,'Campagne','moteur','godot.exe'));
  assert.deepEqual(solo.args,['--path',path.join(racine,'Campagne')]);
  assert.equal(duo.binaire,path.join(racine,'Campagne','moteur','node.exe'));
  assert.deepEqual(duo.args,[path.join(racine,'Campagne','outils','synchro.cjs'),'--duo',solo.binaire,solo.options.cwd]);
});
test('un ZIP tronqué ou une annulation laisse les profils, la version active et les archives intacts',async t=>{
  const {dossier}=await banc(t);
  const signal=new AbortController().signal;
  const stock=path.join(dossier,'godot-v1');
  await fs.mkdir(stock);
  const index=path.join(stock,'actif.json');
  await fs.writeFile(index,'index témoin');
  const moteur=natif.godot({profil:dossier,ressources:dossier,fetcher:async url=>
    url.endsWith('/latest')?Response.json(stableGodot()):new Response(octets)});
  const sauvegarde=path.join(await moteur.dossier(),'Importer.json');
  await fs.writeFile(sauvegarde,'copie témoin');
  const etat=()=>{};
  await assert.rejects(moteur.installer({source:sauvegarde,signal,etat}),{raison:'invalide'});
  await assert.rejects(moteur.installer({signal,etat}),{raison:'invalide'});
  const ctrl=new AbortController();
  await assert.rejects(moteur.installer({signal:ctrl.signal,etat:phase=>{
    if(phase==='recherche')ctrl.abort();
  }}),{name:'AbortError'});
  assert.equal(await fs.readFile(sauvegarde,'utf8'),'copie témoin');
  assert.equal(await fs.readFile(index,'utf8'),'index témoin');
  assert.deepEqual(await fs.readdir(stock),['actif.json']);
});
test('un manifeste remplacé bloque le lancement, même si le dossier existe',async t=>{
  const {dossier}=await banc(t);
  const moteur=natif.godot({profil:dossier,ressources:dossier});
  const signal=new AbortController().signal;
  await assert.rejects(moteur.preparer(false,signal,()=>{}),{raison:'absent'});
  const copie=path.join(dossier,natif.edition.nom);
  await fs.mkdir(copie);
  await fs.writeFile(path.join(copie,'empreintes.json'),'{}');
  await assert.rejects(moteur.preparer(true,signal,()=>{}),{raison:'invalide'});
});
