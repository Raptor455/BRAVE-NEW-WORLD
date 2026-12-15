'use strict';
// Uniquement dans le processus principal Electron. L'enfant Node du lot vérifié
// possède le salon et reçoit l'invitation par IPC, jamais par ligne de commande.
const os=require('node:os'),net=require('node:net'),{spawn}=require('node:child_process');
const pays=['fra','ang','esp','hol','por'];
const erreur=raison=>Object.assign(Error('Salon indisponible'),{raison});
function cartes(interfaces=os.networkInterfaces()){
  const reseaux=Object.values(interfaces).flat().filter(i=>!i.internal&&net.isIPv4(i.address)&&
    /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(i.address));
  return [...new Set(reseaux.map(i=>i.address))];
}
function demande(q,reseaux=cartes()){
  if(q?.action==='rejoindre'){
    if(typeof q.code!=='string'||!q.code.trim()||q.code.length>128)throw erreur('invitation');
    return {action:'rejoindre',code:q.code.trim()};
  }
  if(q?.action!=='creer'||!reseaux.includes(q.ip)||typeof q.couronnes!=='boolean')throw erreur('reseauLocal');
  const r={action:'creer',ip:q.ip,couronnes:q.couronnes};
  if(q.reprise===true){
    if(q.couronnes)throw erreur('pointSalon');
    r.reprise=true;
  }
  if(q.couronnes){
    if(!Array.isArray(q.pays)||q.pays.length!==2||q.pays[0]===q.pays[1]||
      !q.pays.every(p=>pays.includes(p)))throw erreur('couronnes');
    r.pays=q.pays.slice();
  }
  return r;
}
function ouvrir(cmd,requete,signal,signaler){
  signal.throwIfAborted();
  return new Promise((resolve,reject)=>{
    let enJeu=false,raison='reseauLocal';
    const proc=spawn(cmd.binaire,cmd.args,cmd.options);
    const annuler=()=>{if(!enJeu)proc.kill()};
    signal.addEventListener('abort',annuler,{once:true});
    proc.on('error',()=>reject(erreur(raison)));
    proc.on('message',m=>{
      if(signal.aborted||enJeu)return;
      if(m?.phase==='invitation'&&/^BNW(?:-[0-9A-Z]{5}){8}$/.test(m.code))signaler({phase:m.phase,code:m.code});
      if(m?.phase==='erreur'&&['expire','invitation','couronnes','pointSalon'].includes(m.raison))raison=m.raison;
      if(m?.phase==='jeu'){
        enJeu=true;
        signaler({phase:'jeu'});
      }
    });
    proc.once('close',code=>{
      signal.removeEventListener('abort',annuler);
      if(code===0&&enJeu)resolve();else reject(erreur(raison));
    });
    proc.once('spawn',()=>{if(!signal.aborted)proc.send(requete)});
  });
}
module.exports={cartes,demande,ouvrir};
