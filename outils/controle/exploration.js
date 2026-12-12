'use strict';
const assert=require('node:assert/strict'), vm=require('node:vm');
const game=vm.createContext({MW:11400,MH:14700,drawDynamic(){}});
vm.runInContext(require('node:fs').readFileSync(require('node:path').join(__dirname,'../../src/campagne/124-colonisation-exploration.part'),'utf8'),game);
const old=Uint8Array.from({length:565*735},(_,i)=>Number(i%27<9));
const current=new Uint8Array(570*735);
assert.equal(game.exUnpack(game.exPack(old),current),true);
for(let j=0;j<735;j++){
  assert.deepEqual(current.slice(j*570,j*570+565),old.slice(j*565,j*565+565));
  assert.ok(current.slice(j*570+565,j*570+570).every(v=>v===1));
}
const next=new Uint8Array(current.length);
assert.equal(game.exUnpack(game.exPack(current),next),false);
assert.deepEqual(next,current);
console.log('OK · Exploration v233, migration de 735 lignes et seconde lecture');
