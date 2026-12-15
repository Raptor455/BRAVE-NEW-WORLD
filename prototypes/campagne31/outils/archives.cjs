'use strict';
// Les archives sont des copies JSON. Aucune recherche de données dans un
// profil du navigateur ou du jeu Windows. Aucun chemin n'est reçu par IPC.
const fs=require('node:fs');
const path=require('node:path');
const {createHash,randomUUID}=require('node:crypto');
const MAX=8*1024*1024;
const SOURCE='Importer.json';
const NOMS={fra:'France',ang:'Angleterre',esp:'Espagne',hol:'Provinces-Unies',por:'Portugal',franc:'Compagnie'};
const empreinte=buf=>createHash('sha256').update(buf).digest('hex');
const racine=path.resolve(__dirname,'..');
const portable=fs.existsSync(path.join(racine,'moteur','monde'));
const dossier=()=>path.resolve(process.env.BNW_ARCHIVES_TEST||path.join(racine,portable?'..':'.','Archives'));
const objet=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
const nombre=Number.isFinite;

class Refus extends Error {}
function exiger(condition,message='Copie de campagne incomplète ou invalide.'){
  if(!condition)throw new Refus(message);
}

function verifierValeurs(s){
  const pile=[[s,0]];
  // La carrière conserve ce préfixe fixe de mise en forme dans son journal.
  // Ne lever le contrôle HTML ni pour les autres champs ni pour la suite du texte.
  const journal=new Set(s.compagnie?s.log:[]);
  let total=0;
  while(pile.length){
    const [v,n]=pile.pop();
    exiger(n<48&&++total<=500000,'Copie trop volumineuse ou trop complexe.');
    if(typeof v==='string'){
      exiger(!/[<>\u0000-\u0008\u000b\u000c\u000e-\u001f]/.test(v),'Texte incompatible dans cette copie.');
    }else if(typeof v==='number')exiger(nombre(v));
    else if(v&&typeof v==='object'){
      for(const [k,x] of Object.entries(v)){
        exiger(!['__proto__','prototype','constructor'].includes(k)&&!/[<>"\u0000-\u001f]/.test(k));
        const texte=k==='t'&&journal.has(v)&&typeof x==='string'?x.replace(/^<b>Compagnie<\/b> · /,''):x;
        pile.push([texte,n+1]);
      }
    }
  }
}

function verifierPartie(s){
  exiger(objet(s)&&s.bnw===1607&&s.monde&&Array.isArray(s.hum)&&
    s.hum.length===1&&typeof s.hum[0]==='string'&&Object.hasOwn(NOMS,s.hum[0])&&!s.mp,
    'Choisissez une campagne en solo sur la carte du monde de 1607.');
  const pays=s.hum[0],capitaine=pays==='franc';
  exiger(capitaine?objet(s.compagnie)&&Number.isSafeInteger(s.compagnie.id)&&Object.hasOwn(NOMS,s.peo)&&s.peo!=='franc':
    s.peo===pays&&!s.compagnie,'Identité de campagne incohérente.');
  if(s.temoin)exiger(pays==='fra'&&s.temoin.k==='quebec'&&s.day>=482&&s.colo?.nd?.some(n=>n?.id==='quebec'));
  exiger(s.diff==null||['facile','normal','difficile'].includes(s.diff),'Difficulté inconnue.');
  exiger(!s.cur&&!s.over,'La copie doit être prise en campagne, hors bataille et avant la fin de partie.');
  exiger(nombre(s.day)&&s.day>=0&&s.day<100000&&Number.isSafeInteger(s.uid)&&s.uid>0);
  exiger(objet(s.gold)&&nombre(s.gold[pays])&&objet(s.own)&&objet(s.q)&&objet(s.siege)&&
    objet(s.fac)&&objet(s.rel)&&objet(s.nav)&&Array.isArray(s.log)&&Array.isArray(s.nav.storms));
  exiger(Array.isArray(s.armies)&&s.armies.length<=8000&&Array.isArray(s.fleets)&&s.fleets.length<=3000);
  exiger(Array.isArray(s.sides)&&s.sides.includes(s.peo)&&s.armies.some(a=>a?.side===pays&&
    (!capitaine||a.franc&&a.id===s.compagnie.id)));
  verifierValeurs(s);
  const ids=new Set(),coord=p=>objet(p)&&nombre(p.x)&&nombre(p.y)&&
    Math.abs(p.x)<=20000&&Math.abs(p.y)<=20000;
  function groupe(a){
    exiger(coord(a)&&Number.isSafeInteger(a.id)&&a.id>0&&a.id<s.uid&&!ids.has(a.id));
    ids.add(a.id);
    exiger(typeof a.side==='string'&&typeof a.name==='string'&&Array.isArray(a.legs)&&a.legs.every(coord));
    exiger(a.at==null||Number.isSafeInteger(a.at)&&a.at>=0);
  }
  for(const a of s.armies){
    groupe(a);
    exiger(Array.isArray(a.units)&&a.units.length<=1000&&a.units.every(u=>
      objet(u)&&typeof u.t==='string'&&nombre(u.men)&&u.men>=0&&u.men<=1e7));
  }
  for(const f of s.fleets){
    groupe(f);
    exiger(objet(f.ships)&&Array.isArray(f.cargo)&&Object.values(f.ships)
      .every(n=>Number.isSafeInteger(n)&&n>=0&&n<100000));
  }
  return s;
}

function decoder(buf){
  exiger(buf.length>0&&buf.length<=MAX,'Taille de copie invalide.');
  let copie,point;
  try{
    copie=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(buf));
    point=copie?.schema===1&&typeof copie.partie==='string';
    if(point)copie=JSON.parse(copie.partie);
  }catch{throw new Refus('La copie doit être un fichier JSON UTF-8 complet.')}
  const s=verifierPartie(copie);
  const pays=s.hum[0];
  const forces=s.armies.filter(a=>a.side===pays&&!a.g&&!a.dead&&!a.bande);
  const hommes=Math.round(forces.reduce((n,a)=>n+a.units.reduce((m,u)=>m+u.men,0),0));
  const navires=s.fleets.filter(a=>a.side===pays).reduce((n,f)=>n+
    Object.values(f.ships).reduce((m,v)=>m+v,0),0);
  return {partie:JSON.stringify(s),archive:{format:point?'Point Godot':'Campagne web',
    empreinte:empreinte(buf),jour:s.day,pays,quebec:s.temoin?.k==='quebec',difficulte:s.diff||'normal',
    or:s.gold[pays],hommes,navires,armees:forces.length}};
}

function repertoire(creer=false){
  const d=dossier();
  if(creer)fs.mkdirSync(d,{recursive:true});
  const info=fs.lstatSync(d,{throwIfNoEntry:false});
  exiger(info?.isDirectory()&&!info.isSymbolicLink(),'Dossier Archives absent ou inaccessible.');
  return d;
}

const NOM=/^(?:France|Angleterre|Espagne|Provinces-Unies|Portugal|Compagnie|Quebec|Avant-import)-1607-J\d{1,10}-[0-9a-f]{8}\.json$/;
function lire(nom=SOURCE){
  exiger(nom===SOURCE||NOM.test(nom));
  const fichier=path.join(repertoire(),nom);
  const info=fs.lstatSync(fichier,{throwIfNoEntry:false});
  exiger(info?.isFile()&&!info.isSymbolicLink(),'Déposez une copie dans Archives/Importer.json.');
  exiger(info.size>0&&info.size<=MAX,'Taille de copie invalide.');
  const fd=fs.openSync(fichier,fs.constants.O_RDONLY|(fs.constants.O_NOFOLLOW||0));
  try{
    const vu=fs.fstatSync(fd);
    exiger(vu.isFile()&&vu.ino===info.ino&&vu.dev===info.dev&&vu.size===info.size);
    const buf=Buffer.alloc(vu.size);
    exiger(fs.readSync(fd,buf,0,buf.length,0)===buf.length);
    return decoder(buf);
  }finally{fs.closeSync(fd)}
}

// La fenêtre de quatre entrées conserve les empreintes, jamais un chemin
// transmis par l'interface. Les fichiers suspects restent intacts sur disque.
function bibliotheque(page){
  if(!fs.existsSync(dossier()))return {page:0,total:0,volumes:[]};
  const d=repertoire();
  const fichiers=fs.readdirSync(d).filter(n=>NOM.test(n)).flatMap(n=>{
    const info=fs.lstatSync(path.join(d,n),{throwIfNoEntry:false});
    return info?.isFile()&&!info.isSymbolicLink()?[{n,t:info.mtimeMs}]:[];
  }).sort((a,b)=>b.t-a.t||a.n.localeCompare(b.n));
  const total=fichiers.length;
  page=Number.isSafeInteger(page)?Math.max(0,Math.min(page,Math.ceil(total/4)-1)):0;
  const volumes=fichiers.slice(page*4,page*4+4).map(({n,t})=>{
    const fiche={fichier:n,secours:n.startsWith('Avant-import'),heure:new Date(t).toTimeString().slice(0,8)};
    try{return {...lire(n).archive,...fiche}}catch{return {...fiche,invalide:true}}
  });
  return {page,total,volumes};
}
async function produire(commander){
  const r=await commander({type:'sauver'});
  exiger(typeof r.partie==='string'&&!r.refus,'Export indisponible en cours de bataille.');
  return decoder(Buffer.from(r.partie,'utf8'));
}
function ecrire(copie,prefixe){
  const nom=prefixe+'-1607-J'+Math.floor(copie.archive.jour)+'-'+randomUUID().slice(0,8)+'.json';
  const chemin=path.join(repertoire(true),nom);
  // Création exclusive, y compris si deux sessions exportent au même instant.
  fs.writeFileSync(chemin,copie.partie,{encoding:'utf8',flag:'wx',flush:true});
  exiger(empreinte(fs.readFileSync(chemin))===copie.archive.empreinte,'Écriture de la copie incomplète.');
  return nom;
}

// Un contexte éphémère indépendant isole les sauvegardes et l'état de
// l'essai sans démarrer un deuxième navigateur pendant la partie.
async function examiner(copie,navigateur){
  const {ouvrir}=require('./campagne.cjs'),{connecter}=require('./simulation.cjs');
  return ouvrir(async api=>{
    const jouer=await connecter(api);
    await api.ev('passerEnGodot();S.paused=true;true');
    const r=await jouer({type:'charger',partie:copie.partie});
    exiger(!r.refus&&!r.combat&&r.scenario===1607&&r.pays===copie.archive.pays&&r.jour===copie.archive.jour&&
      r.or===copie.archive.or&&Array.isArray(r.unites));
    exiger(await api.ev(`S.armies.every(a=>(a.at==null||!!N[a.at])&&
      a.units.every(u=>Object.hasOwn(UT,u.t)))&&S.fleets.every(f=>f.at==null||!!N[f.at])`));
    const e=await produire(jouer);
    exiger(e.archive.hommes===copie.archive.hommes&&e.archive.navires===copie.archive.navires,
      'Le chargement modifierait les effectifs de cette copie.');
    const pas=await jouer({type:'pas',n:1});
    exiger(pas.jour>r.jour||!!pas.bataille,'Impossible de poursuivre cette campagne.');
    return r.date;
  },{godot:true,navigateur});
}

function brancher(commander,navigateur=null){
  let apercu=null,volumes=[];
  return async req=>{
    // L'emplacement du secours est fixé au démarrage par la liaison Godot.
    // Un chemin ou une campagne injectés dans une commande ne sont jamais lus.
    if(req.type==='charger_secours'){
      try{
        const chemin=process.argv[2]+'.bak',info=fs.lstatSync(chemin);
        exiger(info.isFile()&&info.size<=32*1024*1024);
        const p=JSON.parse(fs.readFileSync(chemin,'utf8'));
        exiger(p.schema===1&&typeof p.partie==='string'&&empreinte(p.partie)===req.empreinte);
        JSON.parse(p.partie);
        req={schema:1,type:'charger',partie:p.partie};
      }catch{return {schema:1,refus:'Copie de secours absente ou modifiée. Rouvrez le menu F2.'}}
    }
    if(['depart','charger','reprise'].includes(req.type)){apercu=null;volumes=[]}
    if(!['inspecter','importer','exporter','bibliotheque'].includes(req.type))return commander(req);
    try{
      if(req.type==='bibliotheque'){
        apercu=null;
        volumes=[];
        const rayon=bibliotheque(req.page);
        volumes=rayon.volumes;
        return {schema:1,rayon};
      }
      if(req.type==='exporter'){
        const copie=await produire(commander);
        const nom=copie.archive.quebec?'Quebec':NOMS[copie.archive.pays];
        return {schema:1,archive:{...copie.archive,fichier:ecrire(copie,nom)}};
      }
      if(req.type==='inspecter'){
        apercu=null;
        let fichier=SOURCE;
        const local=Object.hasOwn(req,'rang');
        let choix;
        if(local){
          choix=Number.isInteger(req.rang)?volumes[req.rang]:null;
          exiger(choix&&!choix.invalide&&req.empreinte===choix.empreinte,'Rouvrez la liste des archives.');
          fichier=choix.fichier;
        }
        const copie=lire(fichier);
        if(local)exiger(copie.archive.empreinte===choix.empreinte,'La copie a changé. Rouvrez la liste.');
        const date=await examiner(copie,navigateur);
        apercu={...copie.archive,date,fichier};
        return {schema:1,archive:apercu};
      }
      const vu=apercu;
      apercu=null;
      exiger(vu&&req.empreinte===vu.empreinte,'Vérifiez la copie avant de confirmer.');
      const copie=lire(vu.fichier);
      exiger(copie.archive.empreinte===vu.empreinte,'La copie a changé. Vérifiez-la de nouveau.');
      const precedente=await produire(commander);
      const avant=ecrire(precedente,'Avant-import');
      try{
        const r=await commander({type:'charger',partie:copie.partie});
        exiger(!r.refus&&r.jour===vu.jour&&r.or===vu.or&&r.pays===vu.pays);
        return {...r,archive:{...vu,avant}};
      }catch{
        const retour=await commander({type:'charger',partie:precedente.partie});
        exiger(retour.jour===precedente.archive.jour,'Reprise manuelle requise depuis Archives/'+avant);
        throw new Refus('Import interrompu. Partie précédente rétablie.');
      }
    }catch(e){
      const refus=e instanceof Refus?e.message:e.code?
        'Accès impossible au dossier Archives. Vérifiez les droits et l’espace disponible.':
        'Cette copie ne peut pas être chargée par le moteur 1607.';
      return {schema:1,refus};
    }
  };
}

module.exports={brancher};
