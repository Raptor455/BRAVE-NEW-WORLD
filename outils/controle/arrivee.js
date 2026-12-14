// V30.7 · Retour du détail sur une zone encore absente du cache.
// Aucun encodage JPEG pendant les chronométrages.
function installer(){
  const a=N[NI.paris],b=N[NI.rouen],troupe=S.armies.find(u=>u.side===ME()&&!u.g&&!u.ship&&u.at===a.i);
  S.paused=true;S.speed=1;
  if(!troupe||!order(troupe,b.x,b.y,b.i))throw Error('Ordre impossible');
  horizon20.choisir(9);S.nav.storms=[{x:a.x,y:a.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  centerOn(a.x,a.y,.38);
  return {pays:ME(),date:cal(S.day),armee:troupe.name,destination:b.id}
}
function suivre(cible,captures,marche,limite){
  const depart=performance.now(),a=N[NI.paris],jour=S.day;
  const m={depart:view.s,cible,marche,tuiles:0,pendant:0,ensemble:0,poses:0,
    lots:0,creux:0,fondu:0,apercu:false,ecart:0,pivot:0};
  m.tuileMs=0;m.picTuile=0;m.dessinMs=0;m.picDessin=0;
  let dernier=depart,fin=0,stable=0,n=0,dessine=false,dernierLot;
  const originaux=[imageCarte,renderTileAt,draw],images=[],delais=[];
  const region=typeof perfRegion==='function'?perfRegion:null;
  m.groupes=0;
  if(region)perfRegion=new Proxy(region,{apply(fn,objet,args){
    const avant=PERF.stats.tiles,t=performance.now();
    const r=Reflect.apply(fn,objet,args),n=PERF.stats.tiles-avant;
    if(n){
      const dt=performance.now()-t;
      m.tuileMs+=dt;m.picTuile=Math.max(dt,m.picTuile);
      m.tuiles+=n;m.groupes++;
      if(cameraCarte.rapide)m.pendant+=n;
      if(cameraCarte.lot&&!dessine)m.creux+=n
    }
    return r
  }});
  S.paused=!marche;
  const photo=nom=>{
    const [x,y]=toScreen(a.x,a.y);
    images.push({nom,s:view.s,x,y,jour:S.day,jpeg:cv.toDataURL('image/jpeg',.92)})
  };
  draw=function(){dessine=true;return originaux[2].apply(this,arguments)};
  renderTileAt=function(){
    if(cameraCarte.rapide)m.pendant++;
    if(cameraCarte.lot&&!dessine)m.creux++;
    m.tuiles++;
    const t=performance.now(),r=originaux[1].apply(this,arguments);
    const dt=performance.now()-t;
    m.tuileMs+=dt;m.picTuile=Math.max(dt,m.picTuile);return r
  };
  imageCarte=function(){
    const avant=m.tuiles,demarrage=performance.now();
    const r=originaux[0].apply(this,arguments);
    if(dessine&&!cameraCarte.rapide){
      const dt=performance.now()-demarrage;
      m.dessinMs+=dt;m.picDessin=Math.max(dt,m.picDessin);
      m.poses++;
      if(m.tuiles>avant)m.ensemble++
    }
    dessine=false;
    return r
  };
  return new Promise((resolve,reject)=>{
    function terminer(err){
      [imageCarte,renderTileAt,draw]=originaux;
      if(region)perfRegion=region;
      S.paused=true;
      if(err)return reject(err);
      delais.sort((x,y)=>x-y);
      const q=p=>+(delais[Math.floor((delais.length-1)*p)]||0).toFixed(1);
      resolve({images,r:{...m,s:view.s,jour:S.day-jour,selection:pickTown(800,450)===a,
        arret:[delais.length,delais.filter(v=>v>33.4).length,q(.95),q(1)]}})
    }
    function frame(){
      const c=cameraCarte,t=performance.now(),[x,y]=toScreen(a.x,a.y);
      m.pivot=Math.max(m.pivot,Math.hypot(x-800,y-450));
      if(t-depart>limite||c.erreurs||c.secours)return terminer(Error('Arrivée incomplète '+JSON.stringify(m)));
      const delta=Math.log((ZT?.s||view.s)/cible);
      if(Math.abs(delta)>.0001&&n%2===0){
        cv.dispatchEvent(new WheelEvent('wheel',{clientX:800,clientY:450,
          deltaY:Math.max(-240,Math.min(240,delta/.0018)),cancelable:true}))
      }
      if(!ZT&&!c.rapide&&Math.abs(view.s-cible)<.001){
        if(!fin){
          fin=t;m.geste=Math.round(t-depart);
          if(captures)photo(captures+'Debut')
        }
        if(t-fin<1400)delais.push(t-dernier);
        if(c.lot&&dernierLot!==c.lot){m.lots++;dernierLot=c.lot}
        if(c.panorama?.affiche)m.apercu=true;
        if(c.raccord)m.fondu++;
        if(captures&&images.length===1&&t-fin>=510)photo(captures+'Milieu');
        if(!c.incomplete&&!c.lot&&!c.raccord&&!(c.fondu>0)){
          if(!stable){stable=t;m.ecart=Math.round(t-fin)}
          if(t-stable>300&&t-fin>=1400){
            if(captures)photo(captures+'Fin');
            return terminer()
          }
        }else stable=0
      }
      dernier=t;n++;requestAnimationFrame(frame)
    }
    requestAnimationFrame(frame)
  })
}
module.exports=async function arrivee(p,dir){
  const path=require('node:path'),fs=require('node:fs'),assert=require('node:assert/strict');
  const avant=process.env.REFERENCE_V306==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');await p.mouse.move(10,10);
  console.log('DEPART',JSON.stringify(await p.ev(`(${installer})()`)));
  await p.waitForTimeout(1400);
  for(const [s,nom,marche] of [[64,'Paris',false],[4,'Retour',false],[115,null,false],[1.3,null,false],[22,null,true],[.92,null,true]]){
    const {images,r}=await p.ev(`(${suivre})(${s},${JSON.stringify(nom)},${marche},${avant?30000:13500})`);
    console.log('ARRIVEE',JSON.stringify(r));
    for(const {nom,jpeg,...info} of images){
      console.log('PRISE',nom,JSON.stringify(info));
      const fichier='V307-'+nom+(avant?'Avant':'Apres')+'.jpg';
      fs.writeFileSync(path.join(dir,fichier),Buffer.from(jpeg.split(',')[1],'base64'))
    }
    assert.ok(Math.abs(r.s-s)<.001&&r.pivot<1&&r.selection);
    assert.ok(marche?r.jour>0:r.jour===0);
    assert.equal(r.pendant,0);
    if(!avant&&s===1.3)assert.ok(r.groupes>0&&r.groupes<r.tuiles);
    if(!avant&&s===64){
      assert.ok(r.lots&&r.creux&&r.fondu);
      assert.ok(r.apercu)
    }
  }
  if(!avant){
    // Simuler une arrivée de relief local sur une image régionale prête.
    // Vérifier le report visuel, puis la reprise à une autre échelle.
    const etat=await p.ev(`(()=>{
      const {x,y}=N[NI.paris],k='0/'+Math.floor(x/TS)+'/'+Math.floor(y/TS);
      const t=TILES.get(k);
      if(!tileOK(t))return false;
      mdLoaded(x-1,y-1,x+1,y+1);
      mdFrame();
      const conserve=tileOK(t)&&t.report;
      centerOn(x,y,3.1);mdFrame();
      const differe=conserve&&!tileOK(t)&&!t.report;
      // La dernière image reste disponible uniquement pour la génération
      // qui l'a produite. L'ancienne version sert de témoin comparatif.
      if(!('relais' in t))return differe&&${process.env.REFERENCE_V308==='1'};
      return differe&&t.relais===TGEN
    })()`);
    assert.ok(etat)
  }
  assert.deepEqual(p.errs,[])
};
