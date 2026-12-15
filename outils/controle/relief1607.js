// Contrôle de la caméra oblique et des points d'appui, sans navigateur.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const assert=require('node:assert/strict');
function source(nom){return fs.readFileSync(path.join(__dirname,'../../src',nom),'utf8')}
const bataille=source('bataille/013-bataille-2d.part'),figurines=source('commun/figurines-1607.part');
let actif=false;
const bouton={setAttribute:(k,v)=>{actif=v==='true'},getAttribute:()=>String(actif)};
const scene={cam:{tx:1612,ty:1480,dist:62,yaw:0},host:{clientWidth:1600,clientHeight:900},cv2:{},devicePixelRatio:1,$:()=>bouton};
vm.runInNewContext(bataille.slice(bataille.indexOf('  const TAN='),bataille.indexOf('  // conversions utilisées'))+';this.proj=scr;this.inverse=unscr;',scene);
const proj=()=>scene.proj(1520,1428).join(',');
for(const distance of [60,121,215,410,610,1480]){
  scene.cam.dist=distance;
  for(const yaw of [0,.28,1.45,Math.PI,4.76]){
    scene.cam.yaw=yaw;scene.view();const avant=proj();
    bouton.onclick();assert(actif);
    assert.equal(avant===proj(),distance>=610);
    for(const [x,y] of [[0,0],[45,630],[800,450],[1599,899]]){
      const sol=scene.inverse(x,y),[px,py]=scene.proj(sol.x,sol.y);
      assert(Math.hypot(x-px,y-py)<1e-7)
    }
    bouton.onclick();assert.equal(proj(),avant)
  }
}
vm.runInNewContext(figurines.slice(figurines.indexOf('function appui1607('),figurines.indexOf('function monture1607(')),scene);
const g={canvas:{}};
scene.contactPied1607(g,5,4);assert.equal(g.canvas.appuis,undefined);
scene.contactPied1607(g,5,0);assert.equal(g.canvas.appuis[0].force,1);
for(let i=0;i<32;i++){
  assert([0,.5].some(d=>scene.appui1607(i/32+d,.61).leve===0));
  for(const mode of [0,16,32]){
    const patte=scene.sabot1607(mode+i/2,true,true);
    assert(Number.isFinite(patte.x)&&patte.leve>=0&&patte.leve<=1)
  }
}
console.log('OK · 30 cadrages, 120 points, retour au plan, appuis et 32 phases');
// S'assurer que les grandes poses d'une image encore à afficher sont intactes.
scene.numeroImage1607=1;
let fonds=0;
scene.document={createElement(){fonds++;return {getContext(){return {setTransform(){},clearRect(){}}}}}};
vm.runInNewContext(bataille.slice(bataille.indexOf('  function support1607('),bataille.indexOf('  // L\'équipement d\'un carré')),scene);
const cache=new Map();
function placer(i){
  const im=scene.support1607(cache,true,4);
  assert.equal(im.derniereVue,scene.numeroImage1607);
  cache.set(i,im);return im
}
for(let i=0;i<132;i++)placer(i);
const premiere=cache.get(0),seconde=cache.get(1);
assert.notEqual(placer(132),premiere);
Object.assign(seconde,{appuis:[{}],ruban:{},main1607:{}});
scene.numeroImage1607++;
assert.equal(placer(133),seconde);
assert.equal(seconde.revision,1);
assert(!seconde.appuis&&!seconde.ruban&&!seconde.main1607);
for(let i=134;i<1534;i++){scene.numeroImage1607++;placer(i)}
assert.equal(cache.size,132);assert.equal(fonds,133);
console.log('OK · 1 534 poses, réutilisation des supports et protection des images en cours');
