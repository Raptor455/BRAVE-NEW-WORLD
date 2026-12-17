'use strict';
// Deux ordinateurs de jeu, sur demande explicite depuis le lanceur ou Reseau.cmd. Le moteur,
// les fichiers de campagne et les droits de l'hôte restent sur le premier.
// L'invité ne récupère jamais les clés des tubes nommés de cette machine.
const tls=require('node:tls'),net=require('node:net'),os=require('node:os');
const {randomBytes,createHash}=require('node:crypto');
const {once}=require('node:events');
const {Transform}=require('node:stream');
const {spawn,execFile}=require('node:child_process');
const fs=require('node:fs');
const executer=require('node:util').promisify(execFile);
const {createInterface}=require('node:readline/promises');
const path=require('node:path');
const {coordonner}=require('./synchro.cjs');
const local=id=>'\\\\.\\pipe\\bnw39-'+id;
const alea=n=>randomBytes(n).toString('hex');
const protocole={minVersion:'TLSv1.2',maxVersion:'TLSv1.2',ciphers:'DHE-PSK-AES256-GCM-SHA384'};
const prive=ip=>net.isIPv4(ip)&&/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|127\.0\.0\.1$)/.test(ip);
const delai=120000;
const liste=['fra','ang','esp','hol','por'];
const alphabet='0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const erreur=raison=>Object.assign(Error('Salon indisponible.'),{raison});
const somme=b=>createHash('sha256').update(b).digest().subarray(0,2);
// Les 128 bits du secret restent intacts. Les deux octets de contrôle
// détectent une faute de copie, sans se substituer à l'authentification TLS.
function decoder(code){
  if(typeof code!=='string'||code.length>128)throw erreur('invitation');
  let brut=code.trim();
  if(/^BNW/i.test(brut)){
    const suite=brut.slice(3).toUpperCase().replace(/[\s-]/g,'').replace(/[IL]/g,'1').replace(/O/g,'0');
    if(suite.length!==40||[...suite].some(c=>!alphabet.includes(c)))throw erreur('invitation');
    const bits=[...suite].map(c=>alphabet.indexOf(c).toString(2).padStart(5,'0')).join('');
    const b=Buffer.from(bits.match(/.{8}/g).map(v=>parseInt(v,2)));
    if(!somme(b.subarray(0,23)).equals(b.subarray(23))||b[6]>1)throw erreur('invitation');
    brut=[b.subarray(0,4).join('.'),b.readUInt16BE(4),b[6]?'cours100':'duo100',b.subarray(7,23).toString('hex')].join('/');
  }
  const [host,port,identity,secret,...suite]=brut.split('/');
  if(!prive(host)||!/^\d{1,5}$/.test(port)||+port<1024||+port>65535||
      !['duo100','cours100'].includes(identity)||!/^[0-9a-f]{32}$/.test(secret)||suite.length)
    throw erreur('invitation');
  return {host,port:+port,identity,secret};
}
function grouper(code){
  const {host,port,identity,secret}=decoder(code);
  const b=Buffer.from([...host.split('.').map(Number),port>>8,port&255,+('cours100'===identity),...Buffer.from(secret,'hex')]);
  const bits=[...b,...somme(b)].map(x=>x.toString(2).padStart(8,'0')).join('');
  return 'BNW-'+bits.match(/.{5}/g).map(x=>alphabet[parseInt(x,2)]).join('').match(/.{5}/g).join('-');
}
function limiter(){
  let taille=0;
  return new Transform({transform(bloc,_,suite){
    for(const octet of bloc){
      if(octet===10)taille=0;
      else if(++taille>4096)return suite(new Error('Commande de jeu trop longue.'));
    }
    suite(null,bloc);
  }});
}
function connecter(a,b){
  const couper=()=>{a.destroy();b.destroy()};
  for(const s of [a,b]){s.on('error',couper);s.once('close',couper)}
  a.pipe(limiter().on('error',couper)).pipe(b);
  b.pipe(a);
}
async function salon(ip,identite){
  if(!prive(ip))throw Error('Choisissez une adresse du réseau local.');
  const psk=randomBytes(16),ouverture=Promise.withResolvers();
  const serveur=tls.createServer({...protocole,dhparam:'auto',handshakeTimeout:8000,
    pskCallback:(_s,id)=>id===identite?psk:null});
  const actifs=new Set();
  let visiteur;
  serveur.maxConnections=4;
  serveur.on('connection',s=>{actifs.add(s);s.on('error',()=>s.destroy());s.once('close',()=>actifs.delete(s))});
  serveur.on('tlsClientError',()=>{});
  serveur.on('secureConnection',s=>{
    if(visiteur||!prive(s.remoteAddress)){s.destroy();return}
    visiteur=s;
    s.setNoDelay(true);s.on('error',()=>s.destroy());
    serveur.close();ouverture.resolve(s);
  });
  serveur.listen({host:ip,port:0,exclusive:true});
  await once(serveur,'listening');
  const code=[ip,serveur.address().port,identite,psk.toString('hex')].join('/');
  const minuteur=setTimeout(()=>ouverture.reject(erreur('expire')),delai);
  const fermer=()=>{
    clearTimeout(minuteur);if(serveur.listening)serveur.close();
    visiteur?.destroy();for(const a of actifs)a.destroy();
  };
  return {code,connexion:ouverture.promise,fermer};
}
async function rejoindre(code){
  const {host,port,identity,secret}=decoder(code);
  // La seule suite autorisée authentifie les deux postes avec la clé
  // éphémère. Aucune négociation par certificat ou en clair en repli.
  const socket=tls.connect({...protocole,host,port:+port,rejectUnauthorized:false,
    pskCallback:()=>({identity,psk:Buffer.from(secret,'hex')})});
  socket.setTimeout(10000,()=>socket.destroy(Error('Hôte injoignable.')));
  try{await once(socket,'secureConnect')}catch(e){socket.destroy();throw e}
  socket.on('error',()=>socket.destroy());socket.setNoDelay(true);socket.setTimeout(0);
  return socket;
}
async function lancer(env){
  const dossier=path.resolve(__dirname,'..');
  const enfant=spawn(path.join(dossier,'moteur','godot.exe'),['--path',dossier],{env,stdio:'ignore'});
  const [code]=await once(enfant,'exit');
  if(code!==0)throw Error('Fermeture imprévue du poste de campagne.');
}
function poste(env){
  const tube=net.createConnection(local(env.BNW_COOP_CANAL));
  tube.on('error',()=>tube.destroy());
  // Préfixer avant qu'un ordre déjà en mémoire puisse partir dans le tube.
  tube.write(env.BNW_COOP_CLE+'\n');
  return tube;
}
async function recevoir(s,invite){
  const env={...process.env,BNW_COOP:'invite',BNW_COOP_CANAL:alea(24),BNW_COOP_CLE:alea(24)};
  let utilise=false;
  const serveur=net.createServer(tube=>{
    tube.on('error',()=>tube.destroy());
    let debut='';
    function identifier(bloc){
      debut+=bloc.toString('utf8');
      if(!debut.includes('\n')&&debut.length<=48)return;
      if(utilise||!debut.startsWith(env.BNW_COOP_CLE+'\n')){tube.destroy();return}
      utilise=true;serveur.close();tube.pause();tube.off('data',identifier);
      const suite=debut.slice(49);
      if(suite)tube.unshift(Buffer.from(suite));
      connecter(tube,s);
    }
    tube.on('data',identifier);
  });
  serveur.listen(local(env.BNW_COOP_CANAL));
  try{await once(serveur,'listening');await invite(env)}
  finally{if(serveur.listening)serveur.close();s.destroy()}
}
// Aucun chemin ne vient du lanceur ou d'un autre poste. Comparer la copie
// lue au sceau contrôlé par la même routine Godot que F9, sans la réécrire.
async function lirePoint(){
  try{
    const racine=path.resolve(__dirname,'..'),profil=path.join(process.env.APPDATA,'BNW-Campagne-Godot-1607');
    const fichier=path.join(profil,'essai-1607-v1.json');
    const dossier=await fs.promises.lstat(profil),stat=await fs.promises.lstat(fichier);
    if(!dossier.isDirectory()||dossier.isSymbolicLink()||!stat.isFile()||stat.isSymbolicLink()||
       stat.size>32*1024*1024)throw erreur('pointSalon');
    const p=JSON.parse(await fs.promises.readFile(fichier,'utf8'));
    if(p.revision!==104||typeof p.partie!=='string'||!p.sceau)throw erreur('pointSalon');
    const s=JSON.parse(p.partie);
    if(s.bnw!==1607||!s.monde||s.peo!=='fra'||s.mp||s.mpP||s.cur||s.over||s.compagnie||
       !Array.isArray(s.hum)||s.hum.length!==1||s.hum[0]!=='fra')throw erreur('pointSalon');
    const sha=createHash('sha256').update(p.partie).digest('hex');
    const godot=path.join(racine,'moteur','godot.exe');
    const exe=process.env.BNW_PROFIL_ISOLE==='oui'&&!fs.existsSync(godot)?process.env.GODOT:godot;
    await executer(exe,['--headless','--path',racine,'--script','res://reprise119.gd','--',sha],
      {timeout:25000,windowsHide:true});
    return p.partie;
  }catch{throw erreur('pointSalon')}
}
async function heberger(ip,couronnes,afficher,hote,pays,partie){
  if(partie){
    return coordonner(async envs=>{
      const table=await salon(ip,'duo100');
      try{
        afficher(table.code);
        connecter(await table.connexion,poste(envs.invite));
        await hote(envs.hote);
      }finally{table.fermer()}
    },{partie});
  }
  const table=await salon(ip,couronnes?'cours100':'duo100');
  try{
    afficher(table.code);
    const s=await table.connexion;
    await coordonner(async envs=>{
      connecter(s,poste(envs.invite));
      await hote(envs.hote);
    },{couronnes,pays});
  }finally{table.fermer()}
}
async function menu(){
  const ecran=createInterface({input:process.stdin,output:process.stdout});
  try{
    console.log('\nBRAVE NEW WORLD    /    Deux joueurs    /    Réseau local\n');
    console.log('1   Accueillir une partie France et Angleterre');
    console.log('2   Accueillir une coopération française');
    console.log('3   Rejoindre une invitation');
    const choix=(await ecran.question('\nVotre choix  ')).trim();
    if(choix==='3'){
      const s=await rejoindre(await ecran.question('Code de votre partenaire  '));
      return await recevoir(s,lancer);
    }
    if(!['1','2'].includes(choix))return;
    const cartes=Object.values(os.networkInterfaces()).flat().filter(i=>!i.internal&&prive(i.address));
    if(!cartes.length)throw Error('Aucune adresse privée disponible sur ce réseau.');
    let ip=cartes[0].address;
    if(cartes.length>1){
      cartes.forEach((c,i)=>console.log(i+1,' ',c.address));
      const i=Number(await ecran.question('Numéro de votre réseau local  '))-1;
      if(!cartes[i])return;
      ip=cartes[i].address;
    }
    await heberger(ip,choix==='1',code=>{
      console.log('\nInvitation valable deux minutes. Donnez-la seulement à votre partenaire.\n\n'+code+'\n');
      console.log('Sur le deuxième PC, ouvrir Reseau.cmd puis choisir 3. Gardez cette fenêtre ouverte.');
    },lancer);
  }catch{
    console.error('La partie n’a pas pu continuer. Vérifiez le réseau local et la validité de l’invitation.');
    await ecran.question('Entrée pour fermer. ');
  }finally{ecran.close()}
}
// Le lancement vérifié ne fait passer aucun code par les arguments, les
// journaux ou l'environnement des enfants. Le premier message est à usage unique.
async function lancerSalon(q,notifier,demarrer=lancer){
  const ouvrir=env=>{notifier({phase:'jeu'});return demarrer(env)};
  if(q?.action==='rejoindre'){
    const s=await rejoindre(q.code);
    return recevoir(s,ouvrir);
  }
  if(q?.action!=='creer'||!prive(q.ip)||typeof q.couronnes!=='boolean')throw erreur('reseauLocal');
  const pays=q.couronnes?q.pays:undefined;
  if(q.couronnes&&(!Array.isArray(pays)||pays.length!==2||pays[0]===pays[1]||
    !pays.every(p=>liste.includes(p))))throw erreur('couronnes');
  if(q.reprise&&q.couronnes)throw erreur('pointSalon');
  const partie=q.reprise===true?await lirePoint():null;
  return heberger(q.ip,q.couronnes,code=>notifier({phase:'invitation',code:grouper(code)}),ouvrir,pays,partie);
}
if(require.main===module){
  if(process.argv[2]==='--salon119'&&process.send){
    let ouvert=false;
    process.once('disconnect',()=>{if(!ouvert)process.exit(0)});
    process.once('message',q=>{
      const poster=m=>{if(process.connected)process.send(m)};
      lancerSalon(q,m=>{ouvert=m.phase==='jeu';poster(m)}).catch(e=>{
        poster({phase:'erreur',raison:e.raison||'reseauLocal'});process.exitCode=1;
      }).finally(()=>{if(process.connected)process.disconnect()});
    });
  }else menu().catch(()=>{process.exitCode=1});
}
module.exports={salon,rejoindre,heberger,recevoir,poste,connecter,grouper,decoder,lancerSalon};
