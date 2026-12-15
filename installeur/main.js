'use strict';
const {app,BrowserWindow,shell,Menu,session,dialog,protocol,net,ipcMain} = require('electron');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const {lanceur} = require('./maj');
const {godot} = require('./godot');
const {spawn}=require('node:child_process');
const {once}=require('node:events');

protocol.registerSchemesAsPrivileged([{scheme:'jeu',privileges:{
  standard:true,secure:true,supportFetchAPI:true,corsEnabled:true
}}]);
const verification=app.commandLine.hasSwitch('verifier-lanceur');
if(verification){
  const dossier=require('node:fs').mkdtempSync(path.join(app.getPath('temp'),'bnw-controle-'));
  app.setPath('appData',dossier);
  app.setPath('sessionData',dossier);
}
// Garder l'origine et le profil du jeu installé pour retrouver les sauvegardes.
app.setPath('userData',path.join(app.getPath('appData'),'Brave New World'));
for (const option of ['force_high_performance_gpu','disable-renderer-backgrounding',
                      'disable-background-timer-throttling','ignore-gpu-blocklist'])
  app.commandLine.appendSwitch(option);

const icone=path.join(__dirname,'icone.png');
const accueil=path.join(__dirname,'lanceur','index.html');
const preferences={contextIsolation:true,nodeIntegration:false,sandbox:true,spellcheck:false};
let fenetre;

function servirJeu({root,version}) {
  const diagnostic=require('./diagnostic')(root,app.getVersion(),version);
  protocol.handle('jeu', async req=>{
    const url=new URL(req.url);
    if (url.host!=='app') return new Response('',{status:404});
    if (url.pathname==='/__diagnostic')
      return Response.json(await diagnostic.report(),{headers:{'Cache-Control':'no-store'}});
    let p=decodeURIComponent(url.pathname);
    if (p.endsWith('/')) p+='index.html';
    const f=path.normalize(path.join(root,p));
    if (!f.startsWith(root+path.sep)) return new Response('',{status:404});
    return diagnostic.observe(path.relative(root,f),await net.fetch(pathToFileURL(f).href));
  });
}

async function ouvrirJeu(jeu,menu) {
  servirJeu(jeu);
  const win=new BrowserWindow({
    width:1600,height:900,minWidth:1024,minHeight:640,backgroundColor:'#1a140e',
    show:false,autoHideMenuBar:true,title:'Brave New World · v'+jeu.version,icon:icone,
    webPreferences:{...preferences,backgroundThrottling:false}
  });
  win.on('page-title-updated',e=>e.preventDefault());
  win.webContents.setWindowOpenHandler(({url})=>{
    if (url.startsWith('jeu://app/')) return {action:'allow',
      overrideBrowserWindowOptions:{autoHideMenuBar:true,backgroundColor:'#1a140e',webPreferences:preferences}};
    if (/^https?:\/\//.test(url)) shell.openExternal(url);
    return {action:'deny'};
  });
  win.webContents.on('before-input-event',(e,i)=>{
    if (i.type!=='keyDown') return;
    if (i.key==='F10') {
      e.preventDefault();
      if (!i.isAutoRepeat) dialog.showMessageBox(win,{type:'info',message:'Brave New World · v'+jeu.version,
        detail:'Les mises à jour se font dans le lanceur. Sauvegardez puis quittez le jeu pour en rechercher une au prochain démarrage.'});
    } else if (i.key==='F11') {win.setFullScreen(!win.isFullScreen());e.preventDefault();}
    else if (i.key==='F12') {win.webContents.toggleDevTools();e.preventDefault();}
    else if ((i.control||i.meta) && i.key.toLowerCase()==='r') {win.webContents.reload();e.preventDefault();}
  });
  try {
    await win.loadURL('jeu://app/index.html?carte=monde');
    if (menu.isDestroyed()) return win.destroy();
    fenetre=win;
    win.maximize();
    win.show();
    menu.close();
  } catch {
    win.destroy();
    protocol.unhandle('jeu');
    if (!menu.isDestroyed()) {
      const livre=jeu.root===path.join(__dirname,'jeu');
      await dialog.showMessageBox(menu,{type:'error',message:'Impossible d’ouvrir cette version.',
        detail:livre?'L’installation doit être réparée.':'Vous pouvez réessayer avec la version fournie.'});
      if (!menu.isDestroyed()) {
        if (livre) menu.close();
        else menu.webContents.reload();
      }
    }
  }
}

function ouvrirLanceur() {
  Menu.setApplicationMenu(null);
  session.defaultSession.setPermissionRequestHandler((wc,perm,cb)=>cb(perm!=='notifications'));
  const menu=fenetre=new BrowserWindow({
    width:960,height:580,useContentSize:true,minWidth:760,minHeight:525,
    show:false,backgroundColor:'#101e25',title:'Brave New World',icon:icone,autoHideMenuBar:true,
    webPreferences:{...preferences,offscreen:verification,preload:path.join(__dirname,'lanceur','pont.js')}
  });
  if(!verification)menu.once('ready-to-show',()=>menu.show());
  menu.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  menu.webContents.on('will-navigate',e=>e.preventDefault());
  const base={version:app.getVersion(),root:path.join(__dirname,'jeu')};
  const canal=app.isPackaged && process.platform==='win32' ? require('./jeu/build.json').canal : 'local';
  const stable=canal==='stable'||canal==='portable';
  const profil=app.getPath('userData');
  const moteur=godot({profil,ressources:process.resourcesPath});
  let etat, secours=false, operation, ouverture=false;
  let natif={phase:'initial',present:false};
  const rendre=()=>{
    const portable=canal==='portable' && etat?.version===base.version;
    if (etat && !menu.isDestroyed()) menu.webContents.send('bnw:etat',{...etat,stable,portable,godot:natif});
  };
  const afficher=valeur=>{etat=valeur;rendre();};
  const maj=lanceur({base,afficher,enLigne:stable && !verification,
    dossier:path.join(profil,stable?'contenus-v1':'contenus-essai')});
  function indiquer(phase,pct,raison){
    natif={...natif,phase,pct,raison};
    rendre();
  }
  async function actualiser(phase='local',raison){
    natif.present=await moteur.present().catch(()=>false);
    indiquer(phase,undefined,raison);
  }
  menu.webContents.on('did-finish-load',()=>{
    if (secours) {
      ouverture=false;
      afficher({phase:'secours',version:base.version});
    } else if (etat) rendre();
    else {
      actualiser();
      maj.rechercher(true);
    }
  });
  async function actionGodot(action){
    const ctrl=operation=new AbortController();
    const signal=ctrl.signal;
    try{
      if(action==='archives'){
        const erreur=await shell.openPath(await moteur.dossier());
        if(erreur)throw new Error('Dossier inaccessible');
        return;
      }
      if(action==='importer'||action==='telecharger'){
        let source;
        if(action==='importer'){
          indiquer('choix');
          const choix=await dialog.showOpenDialog(menu,{title:'Choisir le ZIP de Godot V40',
            properties:['openFile'],filters:[{name:'BNW-V40-Godot.zip',extensions:['zip']}]});
          if(choix.canceled || !choix.filePaths[0])return await actualiser();
          source=choix.filePaths[0];
        }
        await moteur.installer({source,signal,etat:indiquer});
        await actualiser('installe');
        return;
      }
      const duo=action==='coop';
      indiquer('controle',0);
      const cmd=await moteur.preparer(duo,signal,indiquer);
      signal.throwIfAborted();
      if(menu.isDestroyed())return;
      indiquer('ouverture');
      const proc=spawn(cmd.binaire,cmd.args,cmd.options);
      proc.once('spawn',()=>{
        indiquer('jeu');
        if(!menu.isDestroyed())menu.hide();
      });
      const [code]=await once(proc,'close');
      if(code!==0)throw Object.assign(new Error('Godot'),{raison:'demarrage'});
      await actualiser('retour');
    }catch(e){
      const raison=e.raison || (['EACCES','EPERM','ENOSPC','EROFS'].includes(e.code)?'disque':
        action==='telecharger'?'reseau':action==='importer'?'invalide':'demarrage');
      await actualiser(signal.aborted?'local':'erreur',raison);
    }finally{
      operation=null;
      if(!menu.isDestroyed() && !menu.isVisible())menu.show();
    }
  }
  function commande(event,action) {
    if (menu.isDestroyed() || !event.senderFrame || event.sender!==menu.webContents ||
        event.senderFrame!==menu.webContents.mainFrame || event.senderFrame.url!==pathToFileURL(accueil).href) return;
    if(verification)return;
    if(action==='annuler')return maj.annuler();
    if(action==='arreter' && operation && !['jeu','ouverture'].includes(natif.phase))return operation.abort();
    if(!etat || ouverture || operation || etat.phase==='ouverture')return;
    if(action==='verifier' && !secours && stable)return maj.rechercher();
    if(['godot','coop','importer','telecharger','archives'].includes(action)){
      if(natif.phase==='initial')return;
      return actionGodot(action);
    }
    if(action==='jouer'){
      if(['recherche','transfert','controle'].includes(etat.phase))return;
      ouverture=true;
      const ouvrir=async()=>{
        const jeu=secours ? base : await maj.jouer();
        if (!jeu || menu.isDestroyed()) {ouverture=false;return;}
        if (secours) afficher({phase:'ouverture',version:jeu.version});
        secours=true;
        await ouvrirJeu(jeu,menu);
      };
      ouvrir().catch(err=>{ouverture=false;console.error('[jeu]',err.message);});
    }
  }
  ipcMain.on('bnw:commande',commande);
  menu.on('closed',()=>{
    ipcMain.removeListener('bnw:commande',commande);
    maj.annuler();
    operation?.abort();
  });
  if(verification){
    // Ouverture directe hors ligne, sans accéder au profil habituel ni lancer une partie.
    const limite=setTimeout(()=>app.exit(2),90000);
    menu.webContents.once('did-finish-load',async()=>{
      try{
        const ok=await menu.webContents.executeJavaScript(`new Promise(resolve=>{
          const pret=()=>{
            const bouton=document.querySelector('#godot');
            if(bouton&&!bouton.disabled && document.querySelector('#jouer:enabled')){
              resolve(!document.querySelector('#campagne').hidden);
            }else setTimeout(pret,50);
          };
          pret();
        })`);
        const rapport=await require('./diagnostic')(base.root,base.version).report();
        if(!ok||rapport.issues.length)throw Error('Contenu incomplet');
        await moteur.preparer(false,AbortSignal.timeout(60000),()=>{});
        clearTimeout(limite);
        app.exit(0);
      }catch{app.exit(1);}
    });
  }
  menu.loadFile(accueil);
}

if (!app.requestSingleInstanceLock()) app.quit();
else {
  app.whenReady().then(ouvrirLanceur);
  app.on('second-instance',()=>{
    if (!fenetre || fenetre.isDestroyed()) return;
    if (fenetre.isMinimized()) fenetre.restore();
    fenetre.focus();
  });
  app.on('window-all-closed',()=>app.quit());
}
