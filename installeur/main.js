// Brave New World : coquille Electron autour des fichiers du jeu (jeu/index.html, bataille.html, naval.html).
// Tirée de celle de Roma Delenda Est, mais c'est une appli séparée (autre appId, autre dossier de données) :
// les deux jeux peuvent être installés côte à côte sans s'écraser.
const { app, BrowserWindow, shell, Menu, session, dialog, protocol, net } = require('electron');
const path = require('path');
const { pathToFileURL } = require('url');

// Les pages sont servies par jeu://app/ plutôt qu'en file:// : la carte du monde charge ses tuiles
// avec fetch() et lit les pixels des images, ce que Chromium refuse en file://.
protocol.registerSchemesAsPrivileged([{ scheme: 'jeu', privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true } }]);
const JEU = path.join(__dirname, 'jeu');
function servirJeu() {
  const diagnostic = require('./diagnostic')(JEU, app.getVersion());
  protocol.handle('jeu', async (req) => {
    const url = new URL(req.url);
    if (url.host !== 'app') return new Response('', { status: 404 });
    if (url.pathname === '/__diagnostic') {
      return Response.json(await diagnostic.report(), { headers: { 'Cache-Control': 'no-store' } });
    }
    let p = decodeURIComponent(url.pathname);
    // Le retour de bataille va à « ./ » (le dossier) : on sert alors index.html.
    if (p === '' || p.endsWith('/')) p += 'index.html';
    const f = path.normalize(path.join(JEU, p));
    if (!f.startsWith(JEU + path.sep)) return new Response('', { status: 404 });
    return diagnostic.observe(path.relative(JEU, f), await net.fetch(pathToFileURL(f).toString()));
  });
}

// Carte graphique puissante sur les PC à deux cartes, pas de frein en arrière-plan.
app.commandLine.appendSwitch('force_high_performance_gpu');
app.commandLine.appendSwitch('disable-renderer-backgrounding');
app.commandLine.appendSwitch('disable-background-timer-throttling');
app.commandLine.appendSwitch('ignore-gpu-blocklist');

// Dossier de données à part : les sauvegardes (localStorage) de Brave New World ne se mélangent
// pas avec celles de Roma Delenda Est (dossier « Bellum »), même si les deux sont installés.
app.setPath('userData', path.join(app.getPath('appData'), 'Brave New World'));

const TITRE = 'Brave New World · v' + app.getVersion();
let misesAJour;

if (!app.requestSingleInstanceLock()) { app.quit(); }

let win;
function creer() {
  win = new BrowserWindow({
    width: 1600, height: 900, minWidth: 1024, minHeight: 640,
    backgroundColor: '#1a140e', show: false, autoHideMenuBar: true,
    title: TITRE,
    icon: path.join(__dirname, 'icone.png'),
    webPreferences: {
      backgroundThrottling: false,
      contextIsolation: true,
      nodeIntegration: false,
      spellcheck: false,
    },
  });
  Menu.setApplicationMenu(null);
  win.on('page-title-updated', (e) => e.preventDefault());
  win.once('ready-to-show', () => { win.maximize(); win.show(); });

  // Liens externes : navigateur du système. Pages du jeu : même fenêtre.
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('file:') || url.startsWith('jeu:')) return { action: 'allow', overrideBrowserWindowOptions: { autoHideMenuBar: true, backgroundColor: '#1a140e' } };
    shell.openExternal(url); return { action: 'deny' };
  });

  // F11 plein écran, F12 outils de développement, Ctrl+R recharger.
  win.webContents.on('before-input-event', (e, i) => {
    if (i.type !== 'keyDown') return;
    if (i.key === 'F10' && misesAJour) { e.preventDefault(); if (!i.isAutoRepeat) misesAJour.verifier(true); }
    else if (i.key === 'F11') { win.setFullScreen(!win.isFullScreen()); e.preventDefault(); }
    else if (i.key === 'F12') { win.webContents.toggleDevTools(); e.preventDefault(); }
    else if ((i.control || i.meta) && i.key.toLowerCase() === 'r') { win.webContents.reload(); e.preventDefault(); }
  });

  // Carte du monde (Europe + Amériques) par défaut : preparer_jeu.py ajoute aussi ?carte=monde
  // quand une page revient à index.html sans paramètre (retour de bataille, rechargement).
  win.loadURL('jeu://app/index.html?carte=monde');
}

app.whenReady().then(() => {
  servirJeu();
  // Micro pour rien, notifications non ; le reste (plein écran, presse-papiers) oui.
  session.defaultSession.setPermissionRequestHandler((wc, perm, cb) => cb(perm !== 'notifications'));
  creer();
  verifierMiseAJour();
});

// Mise à jour automatique : au lancement, l'appli regarde la dernière version publiée
// sur GitHub (Releases de Raptor455/BRAVE-NEW-WORLD, voir « publish » dans package.json),
// la télécharge en fond, puis propose de redémarrer. Sinon elle s'installe à la fermeture du jeu.
// Les sauvegardes (localStorage) ne sont pas touchées.
function verifierMiseAJour() {
  if (!app.isPackaged || process.platform !== 'win32') return;
  const { surveiller } = require('./maj.js');
  let updater;
  try { updater = require('electron-updater').autoUpdater; }
  catch (e) { console.warn('[maj]', e.message); }
  misesAJour = surveiller(updater, TITRE, {
    titre: t => { if (win && !win.isDestroyed()) win.setTitle(t); },
    avertir: options => win && !win.isDestroyed() ? dialog.showMessageBox(win, options) : Promise.resolve({response: 1})
  });
  misesAJour.verifier();
  setInterval(() => misesAJour.verifier(), 2 * 3600 * 1000);
}
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
app.on('window-all-closed', () => app.quit());
