// Campagne de France, profil Chromium isolé. Contrôler le retour de la caméra à chaque échelle.
function sonderParis(){
  const mesures=window.bancParis={lentes:[],images:0,erreurs:[],tuiles:0,series:{},detail:{},travaux:[]};
  addEventListener('error',e=>mesures.erreurs.push((e.error?.stack||e.message).slice(0,700)));
  for(const nom of ['draw','imageCarte','dessinerProjection','appliquerCadre','dessinerAvecMarge','echelles1607.terrain','echelles1607.mobile','echelles1607.pays','echelles1607.noms','drawLAEA','drawDynamic','vsMask','exDraw','drawTowns','drawStatic','drawVillagesDyn','drawVillagesStatic','fineDetail','littoral19.embouchure','campagne17.riviere','paintRelief','campagne17.bosquets','campagne17.route','campagne17.talus','drawChemins','drawRoads','vie1607','perfTiles','renderTileAt','computeVis','tick','nordGrille','drawSieges','decorsCarte','nomsLointains','drawFleets','flDraw','drawNav','formation','colonne1607','genCard','drawLevel','stepZoom','recadrageCarte','littoral19.houle','horizon20.preparer','horizon20.fin','terres21.air','terres21.sol','campagne17.plan','paysage1607.cite','paysage1607.cultures']){
    const fn=eval(nom);
    const sonde=new Proxy(fn,{apply(f,receveur,args){
      const t=performance.now(),s=view.s;
      if(nom==='imageCarte')mesures.images++;
      if(nom==='renderTileAt')mesures.tuiles++;
      try{return Reflect.apply(f,receveur,args)}
      finally{
        const dt=performance.now()-t;
        if(cameraCarte.rapide&&dt>=.1)mesures.detail[nom]=Math.round(dt*10)/10;
        if(nom==='imageCarte'){
          if(cameraCarte.rapide)mesures.travaux.push({s:+s.toFixed(2),...mesures.detail});
          mesures.detail={}
        }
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
    const m=window.bancParis;
    S.paused=!marche;S.speed=1;
    const calculs=PERF.stats.ms,transferts=PERF.stats.wk;
    const t=performance.now(),depart=m.images,jour=S.day,dt=[],origine=toWorld(cv.clientWidth/2,cv.clientHeight/2);
    let dernier=t,roue=0,err=0,fin=0,gestes=[];
    m.series={};m.lentes=[];m.tuiles=0;m.travaux=[];
    const frame=()=>{
      const now=performance.now();
      if(ZT||roue&&!fin)gestes.push(now-dernier);dt.push(now-dernier);dernier=now;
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
      const rang=(l,q)=>l.length?+l[Math.floor((l.length-1)*q)].toFixed(1):null;
      const arret=dt.slice(dt.length-fin).sort((a,b)=>a-b);
      gestes.sort((a,b)=>a-b);
      const phases={geste:[gestes.length,rang(gestes,.5),rang(gestes,.95),rang(gestes,1)],
        arrivee:[arret.length,rang(arret,.5),rang(arret,.95),rang(arret,1)],
        longues:gestes.filter(ms=>ms>33.4).length};
      const couteuses=m.travaux.sort((a,b)=>(b.imageCarte||0)-(a.imageCarte||0)).slice(0,3);
      const bilan=Object.entries(m.series).filter(([k,a])=>a.pic>8).map(([k,a])=>[k,a.n,Math.round(a.ms),Math.round(a.pic)]);
      const lentes=m.lentes.sort((a,b)=>b[1]-a[1]).slice(0,12);
      resolve({zoom,marche,roue,vue:view.s,pas:m.images-depart,jour:S.day-jour,pivot:err,
        duree:Math.round(now-t),geste:Math.round(Math.max(...gestes,0)),dt:[dt.length,quant(.5),quant(.95),quant(1)],tuiles:m.tuiles,
        reliefSync:Math.round(PERF.stats.ms-calculs),reliefWorker:PERF.stats.wk-transferts,
        bilan,lentes,phases,couteuses,erreurs:m.erreurs.slice(0,3)});
    };
    requestAnimationFrame(frame)
  })
}
function panneParis(){
  return new Promise(resolve=>{
    const origine=S,jour=S.day,cible=55,copie=localStorage.getItem(SAVE);
    const actif=drawLAEA,depart=bancParis.images;
    let pannes=0,dessins=0;
    const panne=new Proxy(actif,{apply(f,obj,args){
      if(pannes++<2)throw Error('Panne de dessin simulée à Paris');
      dessins++;return Reflect.apply(f,obj,args)
    }});
    drawLAEA=panne;reveillerCarte();
    let tours=0;
    function suite(){
      if(++tours<12)return requestAnimationFrame(suite);
      drawLAEA=actif;
      const r={tours,essais:pannes,dessins,images:bancParis.images-depart,
        secours:!!cameraCarte.secours,code:cameraCarte.erreurs||0,jour:S.day,
        partie:S===origine&&S.day===jour&&Math.abs(view.s-cible)<.01,
        sauvegarde:localStorage.getItem(SAVE)===copie,selection:pickTown(cv.clientWidth/2,cv.clientHeight/2)===N[NI.paris]};
      resolve(r)
    }
    requestAnimationFrame(suite)
  })
}
module.exports=async function paris(p,dir){
  const path=require('node:path'),assert=require('node:assert/strict');
  const avant=process.env.REFERENCE_V31==='1';
  const capture=nom=>p.screenshot({path:path.join(dir,'V302-'+nom+(avant?'Avant':'Apres')+'.jpg'),quality:90});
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
      await capture('Incident');
      console.log('INCIDENT PARIS',JSON.stringify(p.errs));
    }
    assert.deepEqual(r.erreurs,[]);
    assert.deepEqual(p.errs,[]);
    assert.ok(r.pivot<1&&r.pas>0&&Math.abs(r.vue-z)<.01);
    if(mouvement)assert.ok(r.jour>0);
    const pose=await p.ev(`new Promise(resolve=>{
      const duree=${z===120?5600:1400},debut=performance.now();
      let dernier=debut,pic=0,complet=null;
      function suite(){
        const now=performance.now();
        pic=Math.max(pic,now-dernier);dernier=now;
        if(complet===null&&!cameraCarte.rapide&&!cameraCarte.incomplete)complet=Math.round(now-debut);
        // Continuer au-delà de la première couverture complète pour inclure
        // le fondu des dernières tuiles et le retour du calcul des ombres.
        if(now-debut<duree||now-debut<6200&&(complet===null||now-debut<complet+500))
          return requestAnimationFrame(suite);
        resolve({pic:Math.round(pic),complet,ombres:terres21.ombresRecues,tuile:Math.round(bancParis.series.renderTileAt?.pic||0),
          sol:Math.round(bancParis.series['terres21.sol']?.pic||0)})
      }
      requestAnimationFrame(suite)
    })`);
    console.log('POSE',z,JSON.stringify(pose));
    if(z===120&&!mouvement){
      if(pose.ombres!=null&&pose.complet!=null&&pose.complet<5000)assert.ok(pose.ombres>0,'Le relief de Paris reçoit ses ombres du worker');
      await capture('Paris')
    }
    if(z===55)await capture('Seine');
    const suite=await p.ev(`({zoom:view.s,erreurs:bancParis.erreurs.slice(-3),jours:S.day,images:bancParis.images,tuiles:TILES.size,reglages:[dpr,cv.width,cv.height]})`);
    console.log('REPOS',JSON.stringify(suite));
    if(!avant){
      assert.ok(await p.ev('!cameraCarte.erreurs&&!cameraCarte.secours'));
      if(z===120){
        assert.ok(await p.ev('(()=>{const {x,y}=N[NI.paris];return terreFerme(x-20,y-20,x+20,y+20)})()'));
        assert.ok(!suite.erreurs.length);
      }
    }
    assert.deepEqual(suite.erreurs,[]);
  }
  assert.deepEqual(p.errs,[]);
  const panne=await p.ev(`(${panneParis})()`);
  console.log('PANNES',JSON.stringify(panne));
  assert.ok(panne.partie&&panne.sauvegarde);
  await p.ev('openMenu();true');
  assert.ok(await p.locator('#mcard').isVisible());
  if(avant){
    assert.ok(panne.images===1&&p.errs.some(e=>e.includes('Panne de dessin simulée')));
    return
  }
  assert.deepEqual(p.errs,[]);
  assert.ok(panne.secours&&panne.images>=10&&panne.essais===2&&panne.code===2&&panne.selection);
  await p.waitForTimeout(250);
  await capture('Menu');
  await p.click('#relancerCarte');
  await p.waitForTimeout(600);
  const relance=await p.ev(`({normal:!cameraCarte.secours&&!cameraCarte.perdu&&!cameraCarte.attendre,
    menu:$('modal').hidden,erreurs:cameraCarte.erreurs,jour:S.day,zoom:view.s,
    selection:pickTown(cv.clientWidth/2,cv.clientHeight/2)===N[NI.paris]})`);
  console.log('COMMANDES',JSON.stringify(relance));
  assert.ok(relance.normal&&relance.menu&&relance.selection&&relance.jour===panne.jour&&
    relance.erreurs===2&&Math.abs(relance.zoom-55)<.01);
  const retour=await p.ev(`(${parcoursParis})(120,true)`);
  assert.ok(retour.jour>0&&retour.vue>119.99&&retour.pas>0);
  assert.ok(await p.ev('cameraCarte.erreurs===2&&!cameraCarte.secours&&bancParis.erreurs.length===0'));
  await p.ev("S.paused=false;cv.dispatchEvent(new Event('contextlost'));true");
  assert.ok(await p.ev('S.paused&&cameraCarte.perdu'));
  await p.ev("cv.dispatchEvent(new Event('contextrestored'));true");
  await p.waitForTimeout(450);
  assert.ok(await p.ev('!cameraCarte.perdu&&S.paused&&cameraCarte.erreurs===2&&pickTown(cv.clientWidth/2,cv.clientHeight/2)===N[NI.paris]'));
  assert.deepEqual(p.errs,[]);
};
