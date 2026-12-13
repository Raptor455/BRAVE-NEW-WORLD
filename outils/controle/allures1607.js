// Contrôle du rendu hors navigateur, sans modifier les unités.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const assert=require('node:assert/strict');
const scene={window:{__ps:{WIND:{x:2,y:0}}},M:[1,0,0,1],s2:1,time:0};
function charger(nom,a,b){
  const s=fs.readFileSync(path.join(__dirname,'../../src',nom),'utf8');
  vm.runInNewContext(s.slice(s.indexOf('function '+a+'('),s.indexOf('function '+b+'(')),scene)
}
charger('commun/figurines-1607.part','appui1607','monture1607');
charger('bataille/013-bataille-2d.part','allure1607','figure1607');
for(const mode of [0,16,32]){
  let suspension=false;
  for(let i=0;i<16;i++){
    const pieds=[0,1,2,3].map(j=>scene.sabot1607(mode+i,j>1,!!(j%2)));
    for(const p of pieds)assert(Math.abs(p.x)<=1&&p.leve>=0&&p.leve<=1);
    const appuis=pieds.filter(p=>p.leve===0).length;
    if(!appuis)suspension=true;
    if(mode===32)assert(appuis>=2);
    if(mode===0){assert.deepEqual(pieds[0],pieds[3]);assert.deepEqual(pieds[1],pieds[2])}
  }
  if(mode===16)assert(suspension)
}
for(let i=0;i<16;i++)assert([0,.5].some(d=>scene.appui1607(i/16+d,.61).leve===0));
const r={impact:-99},u=Object.freeze({T:{speed:4},ang:0,moving:true,v:4});
function avance(dt,opts={}){
  scene.time+=dt;
  scene.allure1607(Object.freeze({...u,...opts}),r,dt,true)
}
avance(.1,{v:1});assert.equal(r.mode,32);
avance(.1);assert.equal(r.mode,0);
avance(.1,{chargeT:1});assert.equal(r.mode,16);
for(let i=0;i<120;i++)avance(.5,{underFire:1});
assert(r.effort>.7&&r.peur>.55);
const pause={...r};avance(0,{underFire:1});assert.deepEqual(r,pause);
for(let i=0;i<80;i++)avance(.5,{moving:false});
assert(r.effort===0&&r.peur<.001);
assert(scene.air1607(u).lateral<0);
assert(scene.air1607({...u,moving:false}).lateral>0);
scene.M[0]=-1;assert(scene.air1607(u).lateral>0);
console.log('OK · appuis, diagonales, suspension, cadence, effort, récupération, alarme, pause et vent relatif');
