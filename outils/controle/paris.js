// Campagne de France, profil Chromium isolé. Contrôler le retour de la caméra à chaque échelle.
function sonderParis(){
  const mesures=window.bancParis={durees:[],lentes:[],images:0,erreurs:[],tuiles:0,series:{}};
  addEventListener('error',e=>mesures.erreurs.push((e.error?.stack||e.message).slice(0,700)));
  for(const nom of ['draw','imageCarte','drawLAEA','drawDynamic','drawTowns','drawStatic','drawVillagesDyn','drawVillagesStatic','drawChemins','drawRoads','vie1607','perfTiles','renderTileAt','computeVis','tick','nordGrille','drawSieges','decorsCarte','nomsLointains','drawFleets','flDraw','drawNav','formation','colonne1607','genCard','drawLevel','stepZoom','recadrageCarte']){
    const fn=eval(nom);
    const sonde=new Proxy(fn,{apply(f,receveur,args){
      const t=performance.now(),s=view.s;
      if(nom==='imageCarte')mesures.images++;
      if(nom==='renderTileAt')mesures.tuiles++;
      try{return Reflect.apply(f,receveur,args)}
      finally{
        const dt=performance.now()-t;
        const a=mesures.series[nom]??={n:0,ms:0,pic:0};
        a.n++;a.ms+=dt;a.pic=Math.max(a.pic,dt);
        if(dt>55&&mesures.lentes.length<150)mesures.lentes.push([nom,Math.round(dt),+s.toFixed(3),nom==='renderTileAt'?args.join('/'):!!ZT]);
      }
    }});
    eval(nom+'=sonde');
  }
  return {jour:cal(0),carte:[cv.width,cv.height,dpr],pays:ME(),zoom:view.s};
}
function parcoursParis(zoom,marche){
  return new Promise(resolve=>{
    const m=window.bancParis,n=N[NI.paris];
    S.paused=!marche;S.speed=1;
    const t=performance.now(),depart=m.images,jour=S.day,dt=[],origine=toWorld(cv.clientWidth/2,cv.clientHeight/2);
    let dernier=t,roue=0,err=0,fin=0;
    m.series={};m.lentes=[];m.tuiles=0;
    const frame=()=>{
      const now=performance.now();
      dt.push(now-dernier);dernier=now;
      const [x,y]=toScreen(...origine);
      err=Math.max(err,Math.hypot(x-cv.clientWidth/2,y-cv.clientHeight/2));
      const cible=ZT?.s||view.s;
      if(Math.abs(Math.log(cible/zoom))>.003&&roue<120&&dt.length%2){
        const d=Math.log(cible/zoom)/.0018;
        cv.dispatchEvent(new WheelEvent('wheel',{clientX:cv.clientWidth/2,clientY:cv.clientHeight/2,
          deltaY:Math.max(-240,Math.min(240,d)),cancelable:true}));roue++;
      }
      if(!ZT&&Math.abs(Math.log(view.s/zoom))<.004)fin++;
      if(!m.erreurs.length&&fin<12&&dt.length<320&&now-t<30000)return requestAnimationFrame(frame);
      S.paused=true;
      const sorted=dt.slice().sort((a,b)=>a-b),quant=f=>Math.round(sorted[Math.floor((dt.length-1)*f)]*10)/10;
      const bilan=Object.entries(m.series).filter(([k,a])=>a.pic>8).map(([k,a])=>[k,a.n,Math.round(a.ms),Math.round(a.pic)]);
      const lentes=m.lentes.sort((a,b)=>b[1]-a[1]).slice(0,12);
      resolve({zoom,marche,roue,vue:view.s,pas:m.images-depart,jour:S.day-jour,pivot:err,
        duree:Math.round(now-t),dt:[dt.length,quant(.5),quant(.95),quant(1)],tuiles:m.tuiles,
        bilan,lentes,erreurs:m.erreurs.slice(0,3)});
    };
    requestAnimationFrame(frame)
  })
}
module.exports=async function paris(p,dir){
  const path=require('node:path'),assert=require('node:assert/strict');
  const capture=nom=>p.screenshot({path:path.join(dir,'V302-'+nom+'.jpg'),quality:90});
  await p.setViewportSize({width:1920,height:1080});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');
  await p.mouse.move(10,10);
  await p.ev('S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,.38);true');
  await p.waitForTimeout(1700);
  console.log('FRANCE',await p.ev(`(${sonderParis})()`));
  for(const [z,mouvement] of [[120,false],[.24,false],[12,true],[120,true],[1.1,false],[55,false]]){
    const r=await p.ev(`(${parcoursParis})(${z},${mouvement})`);
    console.log('PARIS',JSON.stringify(r));
    if(r.erreurs.length||p.errs.length||Math.abs(r.vue-z)>.01){
      await capture('incident');
      console.log('INCIDENT PARIS',JSON.stringify(p.errs));
    }
    assert.deepEqual(r.erreurs,[]);
    assert.deepEqual(p.errs,[]);
    assert.ok(r.pivot<1&&r.pas>0&&Math.abs(r.vue-z)<.01);
    if(mouvement)assert.ok(r.jour>0);
    await p.waitForTimeout(z===120?5600:1400);
    if(z===120&&!mouvement)await capture('Paris');
    if(z===55)await capture('Seine');
    const suite=await p.ev(`({zoom:view.s,erreurs:bancParis.erreurs.slice(-3),jours:S.day,images:bancParis.images,tuiles:TILES.size,reglages:[dpr,cv.width,cv.height]})`);
    console.log('REPOS',JSON.stringify(suite));assert.deepEqual(suite.erreurs,[]);
  }
  assert.deepEqual(p.errs,[]);
};
