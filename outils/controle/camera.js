// V30.4 · Campagne de France, souris réelle Playwright, profil isolé.
function preparerCamera(){
  const ville=N[NI.paris],but=N[NI.rouen];
  const a=S.armies.find(a=>a.side===ME()&&!a.g&&!a.ship&&a.at===ville.i);
  S.paused=true;
  if(!a||!but||!order(a,but.x,but.y,but.i))return false;
  // Conditions reproductibles dans ce profil de test uniquement.
  S.nav.storms=[{x:ville.x,y:ville.y,r:60}];
  horizon20.choisir(9);centerOn(ville.x,ville.y,64);
  const m=window.suivi={commande:null,prises:{},poses:[],actif:false};
  let compte;
  function sonde(nom,fn){
    return function(...args){
      if(compte)compte[nom]++;
      return fn.apply(this,args)
    }
  }
  const initial=imageCarte;
  drawDynamic=sonde('mobiles',drawDynamic);
  horizon20.fin=sonde('meteo',horizon20.fin);
  colonne1607=sonde('colonne',colonne1607);
  renderTileAt=sonde('tuiles',renderTileAt);
  imageCarte=function(...args){
    compte={mobiles:0,meteo:0,colonne:0,tuiles:0};
    const resultat=initial.apply(this,args);
    const [x,y]=toScreen(ville.x,ville.y),mvt=cameraCarte.rapide;
    const r={...compte,mvt,x,y,s:view.s,jour:S.day,panne:cameraCarte.erreurs||0,
      selection:!!a._sq?.some(p=>pickArmy(...p)===a),
      garde:S.armies.some(b=>b.g&&b.at===ville.i&&!!b._p),
      souris:drag?.btn===1,pluie:horizon20.ciel(ville.x,ville.y,view.s).grain};
    if(m.actif&&mvt)m.poses.push(r);
    if(m.commande==='Repos'&&!mvt||m.commande==='Glissement'&&mvt&&r.souris&&Math.abs(x-cv.clientWidth/2-108)<1||
       m.commande==='Zoom'&&mvt&&view.s>69){
      m.prises[m.commande]={r,jpeg:cv.toDataURL('image/jpeg',.92)};
      m.commande=null
    }
    compte=null;return resultat
  };
  return {armee:a.name,id:a.id,jour:S.day,pays:ME(),date:cal(S.day),ordre:but.id}
}
module.exports=async function camera(p,dir){
  const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
  const avant=process.env.REFERENCE_V303==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');await p.mouse.move(10,10);
  const depart=await p.ev(`(${preparerCamera})()`);
  console.log('SCENARIO',JSON.stringify(depart));assert.ok(depart);
  async function photo(nom){
    await p.waitForFunction(n=>!!window.suivi.prises[n],nom,{timeout:5000});
    const {r,jpeg}=await p.ev(`suivi.prises['${nom}']`);
    fs.writeFileSync(path.join(dir,'V304-'+nom+(avant?'Avant':'Apres')+'.jpg'),Buffer.from(jpeg.split(',')[1],'base64'));
    console.log('VUE-CAMERA',nom,JSON.stringify(r));
    return r
  }
  await p.waitForTimeout(5200);
  await p.ev("suivi.commande='Repos';reveillerCarte();true");
  const repos=await photo('Repos');
  await p.mouse.move(560,365);await p.mouse.down({button:'middle'});
  await p.ev("suivi.actif=true;suivi.commande='Glissement';true");
  try{
    await p.mouse.move(668,401,{steps:14});
    const r=await photo('Glissement');
    assert.ok(r.souris&&r.mvt&&Math.abs(r.x-repos.x-108)<1&&Math.abs(r.y-repos.y-36)<1);
    await p.mouse.move(560,365,{steps:14});
  }finally{await p.mouse.up({button:'middle'})}
  await p.waitForTimeout(550);
  await p.mouse.move(800,450);await p.ev("suivi.commande='Zoom';true");
  await p.mouse.wheel(0,-210);
  const zoom=await photo('Zoom');
  await p.waitForTimeout(800);
  await p.mouse.wheel(0,210);
  await p.waitForTimeout(1300);
  const r=await p.ev(`(()=>{
    const f=suivi.poses,manque=k=>f.filter(p=>!p[k]).length;
    return {images:f.length,sansArmee:manque('mobiles'),sansColonne:manque('colonne'),
      sansMeteo:manque('meteo'),sansGarde:manque('garde'),tuiles:f.reduce((n,p)=>n+p.tuiles,0),
      pivot:toScreen(N[NI.paris].x,N[NI.paris].y),s:view.s,jour:S.day,
      incident:!!cameraCarte.erreurs||cameraCarte.secours||false}
  })()`);
  console.log('CONTINUITE',JSON.stringify(r));
  assert.ok(repos.pluie>.9&&repos.meteo&&repos.colonne&&repos.garde);
  assert.ok(zoom.mvt&&r.images>8&&r.jour===depart.jour&&!r.incident&&Math.abs(r.s-64)<.1);
  assert.ok(Math.hypot(r.pivot[0]-repos.x,r.pivot[1]-repos.y)<1);
  if(!avant){
    assert.equal(r.sansArmee+r.sansMeteo+r.sansColonne+r.sansGarde,0);
    assert.equal(r.tuiles,0);
    assert.ok(zoom.selection&&await p.ev('suivi.prises.Glissement.r.selection'))
  }
  assert.deepEqual(p.errs,[])
};
