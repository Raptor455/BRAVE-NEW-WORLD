// V30.5 · Campagne de France, souris réelle Playwright, profil isolé.
function preparerCamera(){
  const ville=N[NI.paris],but=N[NI.rouen];
  const a=S.armies.find(a=>a.side===ME()&&!a.g&&!a.ship&&a.at===ville.i);
  S.paused=true;
  if(!a||!but||!order(a,but.x,but.y,but.i))return false;
  // Conditions reproductibles dans ce profil de test uniquement.
  S.nav.storms=[{x:ville.x,y:ville.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  horizon20.choisir(9);centerOn(ville.x,ville.y,64);
  const m=window.suivi={commande:null,prises:{},poses:[],actif:false};
  let compte,source;
  // Un zoom en pause peut reprendre des pixels du dernier dessin complet.
  // Dans ce cas vérifier son contenu et les sélections du cadre actuel.
  const recadrer=recadrageCarte;
  recadrageCarte=function(...args){
    const repris=recadrer.apply(this,args);
    if(compte&&repris){
      compte.repris=true;
      if(source)for(const k of ['mobiles','colonne','meteo'])compte[k]=source[k]
    }
    return repris
  };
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
    if(!compte.repris&&compte.mobiles)source=compte;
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
function courbeCamera(){
  const original=view,precedent=ZT;
  try{
    view={...view};ZT=null;
    const x=570,y=320,origine=toWorld(x,y);
    const sens=[];
    let erreur=0;
    for(const deltaY of [-120,120]){
      const signe=-Math.sign(deltaY),debut=view.s;
      const chemin=[];
      zoomSmooth(x,y,Math.exp(-deltaY*.0018));
      for(let i=0;i<75&&ZT;i++){
        const s=view.s;
        stepZoom(1/60);
        const [a,b]=toScreen(...origine);
        erreur=Math.max(erreur,Math.hypot(a-x,b-y));
        chemin.push(signe*Math.log(view.s/s))
      }
      sens.push({debut,fin:view.s,premier:chemin[0],pic:Math.max(...chemin),minimum:Math.min(...chemin),images:chemin.length})
    }
    return {sens,erreur,retour:Math.abs(view.s-original.s)}
  }finally{ZT=precedent;view=original}
}
// Une série courte sans capture JPEG dans la boucle de mesure.
function cransParis(){
  suivi.actif=false;
  const centre=N[NI.paris],origine=toScreen(centre.x,centre.y);
  const cible=[-120,120,-120,120,-120,120],dt=[],traces=[];
  return new Promise((resolve,reject)=>{
    let dernier=0,indice=0,erreur=0;
    function suite(t){
      if(dernier){
        dt.push(t-dernier);
        const xy=toScreen(centre.x,centre.y);
        erreur=Math.max(erreur,Math.hypot(xy[0]-origine[0],xy[1]-origine[1]));
        if(dt.length>500)return reject(Error('Molette toujours active'))
      }
      if(!ZT){
        traces.push(view.s);
        if(indice===cible.length){
          dt.sort((a,b)=>a-b);
          resolve({images:dt.length,mediane:dt[Math.floor(dt.length*.5)],p95:dt[Math.floor(dt.length*.95)],
            pic:dt.at(-1),erreur,depart:traces[0],retour:traces.at(-1)});
          return
        }
        cv.dispatchEvent(new WheelEvent('wheel',{clientX:origine[0],clientY:origine[1],deltaY:cible[indice++],cancelable:true}))
      }
      dernier=t;
      requestAnimationFrame(suite)
    }
    requestAnimationFrame(suite)
  })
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
    fs.writeFileSync(path.join(dir,'V305-'+nom+(process.env.REFERENCE_V304==='1'||avant?'Avant':'Apres')+'.jpg'),Buffer.from(jpeg.split(',')[1],'base64'));
    console.log('VUE-CAMERA',nom,JSON.stringify(r));
    return r
  }
  await p.waitForTimeout(5200);
  const courbe=await p.ev(`(${courbeCamera})()`);
  console.log('COURBE',JSON.stringify(courbe));
  assert.ok(courbe.erreur<1&&courbe.retour<1e-6);
  if(!avant)for(const s of courbe.sens){
    assert.ok(s.premier<s.pic&&s.pic<.04&&s.minimum>=0&&s.images<40)
  }
  await p.ev("suivi.commande='Repos';reveillerCarte();true");
  const repos=await photo('Repos');
  // Simuler une projection réduite sur un écran à haute densité.
  if(!avant)assert.ok(await p.ev(`(()=>{
    const r=dpr,ancien=cameraCarte.resTuiles;
    try{
      dpr=.61;cameraCarte.resTuiles=1.5;
      const prepare=perfTileP(6,2429,711);
      dpr=cameraCarte.resTuiles;
      const demande=perfRP(64,-2429*TS,-711*TS,TS,TS);
      return prepare.key===demande.key&&prepare.W===demande.W&&prepare.pk===demande.pk
    }finally{dpr=r;cameraCarte.resTuiles=ancien}
  })()`));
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
    return {images:f.length,repris:f.filter(p=>p.repris).length,sansArmee:manque('mobiles'),sansColonne:manque('colonne'),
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
    assert.ok(await p.ev("suivi.poses.filter(r=>r.souris).every(r=>!r.repris&&r.meteo&&r.colonne)"));
    assert.equal(r.tuiles,0);
    assert.ok(zoom.selection&&await p.ev('suivi.prises.Glissement.r.selection'))
  }
  const crans=await p.ev(`(${cransParis})()`);
  console.log('CRANS',JSON.stringify(crans));
  assert.ok(crans.images>6&&crans.erreur<1&&Math.abs(crans.depart-crans.retour)<.01);
  // Comparer les mêmes villes de part et d'autre du fleuve à échelle fixe.
  await p.ev('S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,1.1);true');
  await p.waitForTimeout(3500);
  const region=await p.ev(`(()=>{
    const [x,y]=toScreen(N[NI.paris].x,N[NI.paris].y);
    const verif=typeof exCadreConnu==='function';
    let masque=null,nom=false;
    if(verif){
      const g=new Uint8Array(exW()*exH()).fill(1);
      const vue=()=>exCadreConnu(g,10*EX_G,10*EX_G,15*EX_G,15*EX_G);
      masque=[vue()];g[13*exW()+12]=0;masque.push(vue());g[13*exW()+12]=1;
      g[8*exW()+10]=0;masque.push(vue());
      masque.push(exCadreConnu(g,-1,0,30,30));
      nom=!!etiquettesVilles.obtenir(N[NI.paris],16)
    }
    const ville=N[NI.paris],region=terroirs1607.region(ville.lon,ville.lat);
    const logis=echelles1607.cultures.logisPrets?.(region)??null;
    return {x,y,s:view.s,masque,nom,logis,centre:pickTown(x,y)===N[NI.paris],
      defaut:!!cameraCarte.erreurs||!!cameraCarte.secours,jpeg:cv.toDataURL('image/jpeg',.92)}
  })()`);
  const {jpeg,...etat}=region;
  console.log('REGION',JSON.stringify(etat));
  fs.writeFileSync(path.join(dir,'V305-Region'+(process.env.REFERENCE_V304==='1'?'Avant':'Apres')+'.jpg'),Buffer.from(jpeg.split(',')[1],'base64'));
  assert.ok(region.centre&&!region.defaut&&Math.abs(region.s-1.1)<1e-5);
  if(!avant&&process.env.REFERENCE_V304!=='1'){
    assert.deepEqual(region.masque,[true,false,false,false]);
    assert.ok(region.logis,'Maisons de la région de Paris préparées hors écran');
    assert.ok(region.nom,'Libellé de Paris disponible')
  }
  assert.deepEqual(p.errs,[])
};
