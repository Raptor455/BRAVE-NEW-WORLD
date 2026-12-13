// Projection, secteurs de rotation et pente. Ne nécessite pas de navigateur.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const texte=fs.readFileSync(path.join(__dirname,'../../src/bataille/013-bataille-2d.part'),'utf8');
const boutons={
  cRelief:{actif:false,getAttribute(){return String(this.actif)},setAttribute(k,v){this.actif=v==='true'}},
  cAngle:{value:44},valAngle:{},angleVue:{}
};
const scene={
  cam:{tx:1600,ty:1400,dist:120,yaw:0},host:{clientWidth:1600,clientHeight:900},cv2:{},
  devicePixelRatio:1,$:id=>boutons[id],window:{},CAMP:{b:{p:[{t:'piquiers'}]}},T:{piquiers:{pike:true}}
};
function lire(a,b){
  const i=texte.indexOf(a),j=texte.indexOf(b,i);
  assert(i>=0&&j>i);return texte.slice(i,j)
}
vm.runInNewContext(lire('  const TAN=','  // conversions utilisées')+
  lire('  function cap1607(','  const vues1607=')+
  lire('  function assise1607(','  const suite1607=')+
  ';this.proj=scr;this.inverse=unscr;this.coeff=()=>profondeurSol;',scene);
assert(boutons.cRelief.actif);
const secteurs=new Set();
for(let i=-8;i<8;i++){
  const angle=Math.PI*i/8,{vue,face}=scene.cap1607(angle);
  secteurs.add(vue+'|'+face);
  assert(Math.abs(Math.cos(angle)-face*Math.cos(Math.PI*vue/8))<1e-8);
  assert(Math.abs(Math.sin(angle)-Math.sin(Math.PI*vue/8))<1e-8);
  scene.cam.yaw=angle;
  let precedent=0;
  for(const a of [30,44,58,70]){
    boutons.cAngle.value=a;boutons.cAngle.oninput();
    assert(scene.coeff()>precedent);precedent=scene.coeff();
    assert.equal(boutons.valAngle.textContent,a+'°');
    for(const [x,y] of [[0,0],[800,450],[130,760],[1599,899]]){
      const sol=scene.inverse(x,y),[px,py]=scene.proj(sol.x,sol.y);
      assert(Math.hypot(px-x,py-y)<1e-7)
    }
  }
}
assert.equal(secteurs.size,16);
boutons.cRelief.onclick();assert(boutons.angleVue.hidden);assert.equal(scene.coeff(),1);
boutons.cRelief.onclick();assert(!boutons.angleVue.hidden);
scene.cam.dist=720;scene.view();assert.equal(scene.coeff(),1);
scene.height=(x,y)=>x*.18-y*.05;
const u=Object.freeze({x:0,y:0,w:12,ang:0});
assert(Math.abs(scene.assise1607(u,90).pente-.18)<1e-7);
assert(scene.assise1607({...u,ang:Math.PI},90).pente<0);
scene.window.__rgGeo={inMarsh:()=>true};
assert(scene.assise1607(u,90).humide);
console.log('OK · 16 orientations, 4 inclinaisons, 256 points, retour au plan, pente, marais');
