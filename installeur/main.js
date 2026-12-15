'use strict';
const {app,BrowserWindow,shell,Menu,session,dialog,ipcMain}=require('electron');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {godot}=require('./godot');
const salons=require('./lanceur/salon');
const {spawn}=require('node:child_process');
const {once}=require('node:events');

// La VM de mise à niveau lit l'ancien profil sur une page vide sous son origine historique.
if(process.env.GITHUB_ACTIONS==='true' && process.env.BNW_CANAL==='essai'){
  require('electron').protocol.registerSchemesAsPrivileged([{scheme:'jeu',privileges:{standard:true,secure:true}}]);
}
const verification=app.commandLine.hasSwitch('verifier-lanceur');
if(verification){
  const dossier=require('node:fs').mkdtempSync(path.join(app.getPath('temp'),'bnw-controle-'));
  app.setPath('appData',dossier);
  app.setPath('sessionData',dossier);
}
app.setPath('userData',path.join(app.getPath('appData'),'Brave New World'));
const accueil=path.join(__dirname,'lanceur','index.html');
let fenetre;

function ouvrirLanceur(){
  Menu.setApplicationMenu(null);
  session.defaultSession.setPermissionRequestHandler((_wc,_perm,cb)=>cb(false));
  const menu=fenetre=new BrowserWindow({
    width:960,height:580,useContentSize:true,minWidth:760,minHeight:525,
    show:false,backgroundColor:'#101e25',title:'Brave New World · Godot',icon:path.join(__dirname,'icone.png'),
    webPreferences:{contextIsolation:true,nodeIntegration:false,sandbox:true,spellcheck:false,
      offscreen:verification,preload:path.join(__dirname,'lanceur','pont.js')}
  });
  if(!verification)menu.once('ready-to-show',()=>menu.show());
  menu.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  menu.webContents.on('will-navigate',e=>e.preventDefault());
  const livraison=app.isPackaged ? require('./lanceur/edition.json') : {canal:'local'};
  const enLigne=!verification && ['stable','portable'].includes(livraison.canal);
  const moteur=godot({profil:app.getPath('userData'),ressources:process.resourcesPath,incluse:livraison.godot});
  const portable=livraison.canal==='portable';
  let operation,etat={phase:'initial',present:false};
  function rendre(){
    if(!menu.isDestroyed())menu.webContents.send('bnw:etat',{...etat,enLigne,portable});
  }
  function indiquer(phase,pct,cible){
    etat={...etat,phase,pct,cible};
    rendre();
  }
  async function actualiser(phase='local',raison){
    const local=await moteur.statut().catch(()=>({present:false}));
    etat={...local,phase,raison};
    rendre();
  }
  menu.webContents.on('did-finish-load',async()=>{
    if(etat.phase!=='initial')return rendre();
    await actualiser();
    if(enLigne && etat.present && !etat.pause && !operation && !menu.isDestroyed())void agir('verifier');
  });
  async function agir(action,parametres){
    const ctrl=operation=new AbortController();
    const signal=ctrl.signal;
    try{
      if(action==='raccourci' && portable){
        // Le chemin et la cible viennent de Windows, jamais du contenu affiché.
        const fichier=path.join(app.getPath('desktop'),'Brave New World - Godot.lnk');
        const existe=require('node:fs').lstatSync(fichier,{throwIfNoEntry:false});
        if(existe){
          if(existe.isFile() && shell.readShortcutLink(fichier).target===process.execPath){
            return await actualiser('raccourci');
          }
          return await actualiser('erreur','conflit');
        }
        const ok=shell.writeShortcutLink(fichier,'create',{target:process.execPath,
          cwd:path.dirname(process.execPath),description:'Brave New World · Godot'});
        return await actualiser(ok?'raccourci':'erreur',ok?undefined:'disque');
      }
      if(action==='archives'){
        const erreur=await shell.openPath(await moteur.dossier());
        if(erreur)throw Object.assign(Error('Dossier'),{raison:'disque'});
        return;
      }
      if(action==='retour'){
        indiquer('controle',0);
        await moteur.retour(signal,indiquer);
        return await actualiser('pause');
      }
      if(['verifier','importer','telecharger'].includes(action)){
        let source;
        if(action==='importer'){
          indiquer('choix');
          const choix=await dialog.showOpenDialog(menu,{title:'Choisir le ZIP de Godot V40',
            properties:['openFile'],filters:[{name:'BNW-V40-Godot.zip',extensions:['zip']}]});
          if(choix.canceled || !choix.filePaths[0])return await actualiser();
          source=choix.filePaths[0];
        }
        const phase=await moteur.installer({source,signal,etat:indiquer,automatique:action==='verifier'});
        await actualiser(phase);
        return;
      }
      if(action==='salon'){
        const requete=salons.demande(parametres);
        indiquer('controle',0);
        const cmd=await moteur.preparer('salon',signal,indiquer);
        indiquer('connexion');
        await salons.ouvrir(cmd,requete,signal,message=>{
          if(menu.isDestroyed())return;
          etat={...etat,phase:message.phase};
          rendre();
          if(message.phase==='jeu')menu.hide();
          else menu.webContents.send('bnw:invitation',message.code);
        });
        await actualiser('retour');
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
      const raison=e.raison || (action==='raccourci'?'disque':['EACCES','EPERM','ENOSPC','EROFS'].includes(e.code)?'disque':
        ['verifier','telecharger'].includes(action)?'reseau':action==='importer'?'invalide':'demarrage');
      const phase=signal.aborted?'annule':action==='verifier' && raison==='absent'?'local':'erreur';
      await actualiser(phase,raison);
    }finally{
      operation=null;
      if(!menu.isDestroyed() && !menu.isVisible() && !verification)menu.show();
    }
  }
  function commande(event,action,parametres){
    if(verification || menu.isDestroyed() || !event.senderFrame || event.sender!==menu.webContents ||
        event.senderFrame!==menu.webContents.mainFrame || event.senderFrame.url!==pathToFileURL(accueil).href)return;
    if(action==='arreter' && operation && !['jeu','ouverture'].includes(etat.phase))return operation.abort();
    if(operation || etat.phase==='initial')return;
    if(action==='reseaux'){
      let cartes=[];
      try{cartes=salons.cartes()}catch{}
      menu.webContents.send('bnw:reseaux',cartes);
      return;
    }
    if(action==='salon')return void agir(action,parametres);
    if(['verifier','telecharger'].includes(action) && !enLigne)return;
    if(['godot','coop','importer','telecharger','archives','retour','verifier','raccourci'].includes(action))void agir(action);
  }
  ipcMain.on('bnw:commande',commande);
  menu.on('closed',()=>{
    ipcMain.removeListener('bnw:commande',commande);
    operation?.abort();
  });
  if(verification){
    const limite=setTimeout(()=>app.exit(2),120000);
    menu.webContents.once('did-finish-load',async()=>{
      try{
        const ok=await menu.webContents.executeJavaScript(`new Promise(resolve=>{
          const pret=()=>{
            if(document.querySelector('#godot:enabled') && document.querySelector('#coop:enabled')){
              resolve(!document.querySelector('#campagne').hidden && !document.querySelector('#jouer'));
            }else if(!document.querySelector('#installer').hidden)resolve(false);
            else setTimeout(pret,50);
          };
          pret();
        })`);
        if(!ok)throw Error('Campagne absente');
        await moteur.preparer(false,AbortSignal.timeout(100000),()=>{});
        clearTimeout(limite);
        app.exit(0);
      }catch{app.exit(1);}
    });
  }
  menu.loadFile(accueil);
}

if(!app.requestSingleInstanceLock())app.quit();
else{
  app.whenReady().then(ouvrirLanceur);
  app.on('second-instance',()=>{
    if(!fenetre || fenetre.isDestroyed())return;
    if(fenetre.isMinimized())fenetre.restore();
    fenetre.focus();
  });
  app.on('window-all-closed',()=>app.quit());
}
