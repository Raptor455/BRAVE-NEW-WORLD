// Transitions graphiques indépendantes du pas de simulation.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const assert=require('node:assert/strict');
const s=fs.readFileSync(path.join(__dirname,'../../src/bataille/013-bataille-2d.part'),'utf8');
const scene={time:0};
vm.runInNewContext(s.slice(s.indexOf('function allure1607('),s.indexOf('function air1607(')),scene);
const r={impact:-99};
function observer(cible,dt=.05){return scene.attitude1607(r,0,cible,dt).niveau}
const serie=Array.from({length:10},()=>observer(1));
assert.equal(serie.at(-1),1);
assert.equal(new Set(serie).size,5);
assert(serie.every((v,i)=>!i||v>=serie[i-1]));
const avant=JSON.stringify(r);
observer(3,0);assert.equal(JSON.stringify(r),avant);
const peur=Array.from({length:12},()=>observer(2));
assert(peur.includes(0)&&peur.at(-1)===1);
assert.equal(r.attitudes[0].humeur,2);
assert.equal(scene.attitude1607(r,1,0,.1).niveau,0);
const u=Object.freeze({T:{speed:4},moving:true,v:1});
scene.allure1607(u,r,.05,true);
const initial=r.cadence;
scene.allure1607({...u,chargeT:1},r,.05,true);
assert(r.cadence>initial&&r.cadence<1.66);
console.log('OK · paliers, passage au neutre, pause, individus et accélération');
