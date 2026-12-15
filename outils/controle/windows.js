// Uniquement sur le compte vierge des machines éphémères du workflow.
const { _electron } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const http = require('node:http');
const {once} = require('node:events');

// Dans la VM jetable, alimenter le vrai lanceur .5 avec le début du candidat.
// Aucune réponse ne peut contenir l'installeur complet.
// Les passages « ancien » et « retour » doivent aussi rester locaux. Sinon la .5
// peut se mettre à jour toute seule en quittant et fausser le contrôle du raccourci.
async function ancien(executablePath,mode) {
  const config = path.join(path.dirname(executablePath),'resources','app-update.yml');
  const original = fs.readFileSync(config);
  const dir = path.resolve('installeur/sortie');
  const file = 'Brave-New-World-installation-'+process.env.BNW_VERSION+'.exe';
  const installer = path.join(dir,file);
  const size = fs.statSync(installer).size;
  const limit = 2*1024*1024;
  assert.ok(size>limit);
  let sent=0, app;
  const server = http.createServer((req,res)=>{
    if(mode!=='coupure') return res.writeHead(404).end();
    const url = new URL(req.url,'http://127.0.0.1');
    if(url.pathname==='/latest.yml') return res.end(fs.readFileSync(path.join(dir,'latest.yml')));
    if(url.pathname!=='/'+file) return res.writeHead(404).end();
    res.writeHead(200,{'Content-Length':size,'Content-Type':'application/octet-stream'});
    const stream=fs.createReadStream(installer,{end:limit-1});
    stream.on('data',chunk=>{sent+=chunk.length});
    stream.pipe(res,{end:false});
  });
  server.listen(0,'127.0.0.1');
  await once(server,'listening');
  try {
    const url='http://127.0.0.1:'+server.address().port+'/';
    fs.writeFileSync(config,JSON.stringify({provider:'generic',url,updaterCacheDirName:'brave-new-world-updater'}));
    if(mode!=='coupure') return await jouerAncien(executablePath,mode);
    app=await _electron.launch({executablePath,timeout:90000});
    const p=await app.firstWindow({timeout:90000});
    await p.waitForSelector('#chgCont',{timeout:90000});
    assert.equal(await app.evaluate(({app})=>app.getVersion()),'233.0.5');
    const title=await app.evaluate(({BrowserWindow})=>BrowserWindow.getAllWindows()[0].getTitle());
    assert.ok(title.includes('Téléchargement') && title.includes(process.env.BNW_VERSION),title);
    assert.equal(sent,limit);
    server.closeAllConnections();
    console.log('Transfert interrompu',sent,'sur',size);
    await p.waitForSelector('#chgNew');
    // La reprise de la partie est contrôlée au redémarrage suivant (mode retour).
  } finally {
    server.close();
    server.closeAllConnections();
    try { if(app) await app.close(); }
    finally { fs.writeFileSync(config,original); }
  }
}
async function main() {
  assert.equal(process.env.GITHUB_ACTIONS, 'true');
  assert.equal(process.env.RUNNER_ENVIRONMENT, 'github-hosted');
  const [executablePath, mode] = process.argv.slice(2);
  if(['ancien','coupure','retour'].includes(mode)) return ancien(executablePath,mode);
  return verifierGodot(executablePath,mode);
}
async function verifierGodot(executablePath,mode){
  const app=await _electron.launch({executablePath,timeout:90000});
  try{
    const p=await app.firstWindow({timeout:90000});
    await p.waitForSelector('#godot:enabled');
    assert.equal(await p.locator('#jouer').count(),0);
    assert.equal(await p.locator('#coop').isEnabled(),true);
    assert.equal(await app.evaluate(({app})=>app.getVersion()),process.env.BNW_VERSION);
    // Examiner l'artefact installé depuis Node, hors de la page et du contexte Playwright.
    const {createRequire}=require('node:module');
    const depuisInstallateur=createRequire(path.resolve('installeur/package.json'));
    const asar=depuisInstallateur('@electron/asar');
    const racine=await app.evaluate(({app})=>app.getAppPath());
    const fichiers=asar.listPackage(racine).map(n=>n.replaceAll('\\','/'));
    assert(!fichiers.some(n=>n.endsWith('/jeu/index.html') || n.endsWith('/maj.js')));
    const lot=JSON.parse(asar.extractFile(racine,'lanceur/edition.json'));
    assert.equal(lot.canal,'essai');
    const {verifier}=require('../../installeur/godot');
    await verifier(path.join(path.dirname(racine),'BNW-Godot'),AbortSignal.timeout(120000),()=>{},lot.godot);
    await p.click('#options');
    assert.equal(await p.getByRole('dialog',{name:'Sauvegardes et installation',exact:true}).isVisible(),true);
    assert.equal(await p.locator('#salon').isVisible(),false);
    if(mode==='reprise'){
      // Lecture du profil hérité sur une page vide de la VM, sans inclure le jeu historique.
      const prev=JSON.parse(fs.readFileSync(path.join(process.env.RUNNER_TEMP,'campagne.json'),'utf8'));
      const now=await app.evaluate(async({BrowserWindow,protocol})=>{
        protocol.handle('jeu',()=>new Response('<!doctype html>',{headers:{'Content-Type':'text/html'}}));
        const w=new BrowserWindow({show:false,webPreferences:{sandbox:true}});
        try{
          await w.loadURL('jeu://app/verification');
          return await w.webContents.executeJavaScript("JSON.parse(localStorage.getItem('bnw.monde.v1'))");
        }finally{w.destroy();protocol.unhandle('jeu');}
      });
      for(const key of ['day','gold','peo','started'])assert.deepEqual(now[key],prev[key],key);
    }
    console.log('Godot vérifié hors ligne',lot.godot.numero,mode);
  }finally{await app.close();}
}

async function jouerAncien(executablePath,mode) {
  const backup = path.join(process.env.RUNNER_TEMP, 'campagne.json');
  const app = await _electron.launch({executablePath, timeout: 90000});
  try {
    let p = await app.firstWindow({timeout: 90000});
    p.setDefaultTimeout(90000);
    await p.waitForSelector('#chgNew');
    assert.equal(await app.evaluate(({app}) => app.getVersion()), '233.0.5');
    const lire = () => p.evaluate(()=>JSON.parse(localStorage.getItem('bnw.monde.v1')));
    if (mode==='reprise'||mode==='retour') {
      const prev = JSON.parse(fs.readFileSync(backup,'utf8'));
      const now = await lire();
      for(const key of ['day','gold','peo','started']) assert.deepEqual(now[key],prev[key],key);
      await p.click('#chgCont');
    } else {
      await p.click('#chgNew');
      await p.click('#stPeo [data-peo=fra]');
      await p.click('#stGo');
      await p.click('#mGo');
      await p.click('#bPause');
      await p.waitForFunction(()=>JSON.parse(localStorage.getItem('bnw.monde.v1'))?.day >= 1);
      await p.click('#bPause');
    }
    await p.click('[data-g=mer]');
    await p.click('[data-nv=bAtlantique]');
    await p.waitForSelector('#atlA');
    await p.waitForFunction(()=>JSON.parse(localStorage.getItem('bnw.monde.v1'))?.started);
    const save = await lire();
    assert.ok(save.gold && Number.isFinite(save.day));
    fs.writeFileSync(backup,JSON.stringify(save));
    console.log('Campagne et Compagnie vérifiées',mode,save.day);
  } finally { await app.close(); }
}
main().catch(e=>{console.error(e);process.exitCode=1});
