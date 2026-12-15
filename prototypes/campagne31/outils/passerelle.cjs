'use strict';
// Deux ordinateurs de jeu, sur demande explicite par Reseau.cmd. Le moteur,
// les fichiers de campagne et les droits de l'hôte restent sur le premier.
// L'invité ne récupère jamais les clés des tubes nommés de cette machine.
const tls=require('node:tls'),net=require('node:net'),os=require('node:os');
const {randomBytes}=require('node:crypto');
const {once}=require('node:events');
const {Transform}=require('node:stream');
const {spawn}=require('node:child_process');
const {createInterface}=require('node:readline/promises');
const path=require('node:path');
const {coordonner}=require('./synchro.cjs');
const local=id=>'\\\\.\\pipe\\bnw39-'+id;
const alea=n=>randomBytes(n).toString('hex');
const protocole={minVersion:'TLSv1.2',maxVersion:'TLSv1.2',ciphers:'DHE-PSK-AES256-GCM-SHA384'};
const prive=ip=>net.isIPv4(ip)&&/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|127\.0\.0\.1$)/.test(ip);
const delai=120000;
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
  const minuteur=setTimeout(()=>ouverture.reject(Error('Invitation expirée.')),delai);
  const fermer=()=>{
    clearTimeout(minuteur);if(serveur.listening)serveur.close();
    visiteur?.destroy();for(const a of actifs)a.destroy();
  };
  return {code,connexion:ouverture.promise,fermer};
}
async function rejoindre(code){
  const [host,port,identity,secret,...suite]=code.trim().split('/');
  if(!prive(host)||!/^\d{1,5}$/.test(port)||+port<1024||+port>65535||
      !['duo100','cours100'].includes(identity)||!/^[0-9a-f]{32}$/.test(secret)||suite.length)
    throw Error('Invitation incorrecte. Recopiez le code en entier.');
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
async function heberger(ip,couronnes,afficher,hote){
  const table=await salon(ip,couronnes?'cours100':'duo100');
  try{
    afficher(table.code);
    const s=await table.connexion;
    await coordonner(async envs=>{
      connecter(s,poste(envs.invite));
      await hote(envs.hote);
    },{couronnes});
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
if(require.main===module)menu().catch(()=>{process.exitCode=1});
module.exports={salon,rejoindre,heberger,recevoir,poste,connecter};
