'use strict';
const raw=process.versions.electron ? require('original-fs') : require('node:fs');
const {createHash}=require('node:crypto');
const {pipeline}=require('node:stream/promises');
const {Transform}=require('node:stream');
const numero = /^(?:0|[1-9]\d{0,7})(?:\.(?:0|[1-9]\d{0,7})){2}$/;

function exiger(ok, code='invalide') {
  if (!ok) throw Object.assign(new Error(code), {raison:code});
}
function comparer(a,b) {
  exiger(numero.test(a) && numero.test(b));
  const [x,y,z]=a.split('.').map(Number), [i,j,k]=b.split('.').map(Number);
  return x-i || y-j || z-k;
}
async function requete(fetcher, url, signal) {
  const r=await fetcher(url, {signal, headers:{'User-Agent':'Brave-New-World-Launcher','Cache-Control':'no-cache'}});
  exiger(r.ok && r.body, r.status===403 || r.status===429 ? 'limite' : 'reseau');
  return r;
}
async function telecharger(fetcher, cible, fichier, signal, progres) {
  const r=await requete(fetcher,cible.url,signal);
  const h=createHash('sha256');
  let taille=0, precedent=-1;
  const mesure=new Transform({transform(bloc, enc, cb) {
    taille+=bloc.length;
    if (taille>cible.taille) return cb(Object.assign(new Error('taille'),{raison:'invalide'}));
    h.update(bloc);
    const pct=Math.floor(100*taille/cible.taille);
    if (pct!==precedent) { precedent=pct; progres(pct); }
    cb(null,bloc);
  }});
  await pipeline(r.body,mesure,raw.createWriteStream(fichier,{flags:'wx'}),{signal});
  exiger(taille===cible.taille && h.digest('hex')===cible.sha);
}

module.exports={comparer,requete,telecharger};
