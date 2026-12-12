'use strict';
const {test}=require('node:test'),assert=require('node:assert/strict'),{EventEmitter}=require('node:events');
const {surveiller}=require('../../installeur/maj');
function banc(){
  const u=new EventEmitter(),messages=[],titres=[];
  let n=0,restarts=0;
  u.checkForUpdates=async()=>{n++;return u.reponse()};
  u.quitAndInstall=()=>restarts++;
  const {verifier}=surveiller(u,'Jeu v233.0.3',{titre:t=>titres.push(t),avertir:m=>{messages.push(m);return {response:u.reponseUI??1}}});
  return {u,messages,titres,verifier,n:()=>n,restarts:()=>restarts}
}
test('recherche silencieuse puis état à la demande',async()=>{
  const b=banc();
  b.u.reponse=()=>b.u.emit('update-not-available');
  await b.verifier();assert.equal(b.messages.length,0);
  await b.verifier(true);assert.match(b.messages[0].detail,/233.0.3/);
});
test('une recherche en vol, version intégrale, redémarrage seulement sur choix',async()=>{
  const b=banc();let finir;
  b.u.reponse=()=>new Promise(ok=>finir=ok);
  const attente=b.verifier();await b.verifier(true);assert.equal(b.n(),1);
  const info={version:'233.0.4'};
  b.u.emit('update-available',info);b.u.emit('download-progress',{percent:42});
  assert.match(b.titres.at(-1),/233.0.4 · 42 %/);
  b.u.emit('update-downloaded',info);finir();await attente;await b.verifier();
  assert.equal(b.restarts(),0);assert.equal(b.n(),1);assert.equal(b.u.autoInstallOnAppQuit,true);
  b.u.reponseUI=0;await b.verifier(true);assert.equal(b.restarts(),1)
});
test('réseau indisponible, échec double puis nouvelle tentative',async()=>{
  const b=banc();b.u.reponse=()=>{b.u.emit('error',Error());throw Error()};
  await b.verifier(true);assert.equal(b.messages.length,1);
  b.u.reponse=()=>b.u.emit('update-not-available');await b.verifier();
  assert.match(b.titres.at(-1),/À jour/)
});
test('téléchargement interrompu',async()=>{
  const b=banc();b.u.reponse=()=>{b.u.emit('update-available',{version:'234.0.1'});return {downloadPromise:Promise.reject(Error())}};
  await b.verifier();assert.match(b.titres.at(-1),/impossible/);assert.equal(b.restarts(),0)
});
