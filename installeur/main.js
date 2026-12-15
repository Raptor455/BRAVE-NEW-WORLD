'use strict';
const {app,BrowserWindow,shell,Menu,session,dialog,protocol,net,ipcMain} = require('electron');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const {lanceur} = require('./maj');

protocol.registerSchemesAsPrivileged([{scheme:'jeu',privileges:{
  standard:true,secure:true,supportFetchAPI:true,corsEnabled:true
}}]);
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
    width:960,height:580,useContentSize:true,minWidth:760,minHeight:490,
    show:false,backgroundColor:'#101e25',title:'Brave New World',icon:icone,autoHideMenuBar:true,
    webPreferences:{...preferences,preload:path.join(__dirname,'lanceur','pont.js')}
  });
  menu.once('ready-to-show',()=>menu.show());
  menu.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  menu.webContents.on('will-navigate',e=>e.preventDefault());
  const base={version:app.getVersion(),root:path.join(__dirname,'jeu')};
  const stable=app.isPackaged && process.platform==='win32' && require('./jeu/build.json').canal==='stable';
  let etat, secours=false;
  const afficher=valeur=>{
    etat=valeur;
    if (!menu.isDestroyed()) menu.webContents.send('bnw:etat',etat);
  };
  const maj=lanceur({base,afficher,enLigne:stable,
    dossier:path.join(app.getPath('userData'),stable?'contenus-v1':'contenus-essai')});
  menu.webContents.on('did-finish-load',()=>{
    if (secours) afficher({phase:'secours',version:base.version});
    else if (etat) afficher(etat);
    else maj.rechercher(true);
  });
  function commande(event,action) {
    if (menu.isDestroyed() || !event.senderFrame || event.sender!==menu.webContents ||
        event.senderFrame!==menu.webContents.mainFrame || event.senderFrame.url!==pathToFileURL(accueil).href) return;
    if (action==='verifier' && etat && !secours) maj.rechercher();
    if (action==='annuler') maj.annuler();
    if (action==='jouer' && etat && etat.phase!=='ouverture') {
      const ouvrir=async()=>{
        const jeu=secours ? base : await maj.jouer();
        if (!jeu || menu.isDestroyed()) return;
        if (secours) afficher({phase:'ouverture',version:jeu.version});
        secours=true;
        await ouvrirJeu(jeu,menu);
      };
      ouvrir().catch(err=>console.error('[jeu]',err.message));
    }
  }
  ipcMain.on('bnw:commande',commande);
  menu.on('closed',()=>{
    ipcMain.removeListener('bnw:commande',commande);
    maj.annuler();
  });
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
