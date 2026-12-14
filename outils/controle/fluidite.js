// Même profil Chromium jetable pour chaque édition. Les sondes ne sont installées que dans le navigateur de test.
function instrumenter(){
  const noms=['draw','drawLAEA','drawDynamic','drawTowns','drawVillagesDyn','vie1607','perfTiles','renderTileAt','computeVis','tick','nordGrille','drawSieges','nomsLointains','drawRoads','drawFleets','drawRegionLabels','flDraw','drawNav','formation','colonne1607','genCard'];
  const courbes=window.mesures={};
  for(const nom of noms){
    const fn=eval(nom);
    const sonde=new Proxy(fn,{apply(f,arg,args){
      const debut=performance.now();
      try{return Reflect.apply(f,arg,args)}
      finally{(courbes[nom]??=[]).push(performance.now()-debut)}
    }});
    eval(nom+'=sonde');
  }
  return {nord:NORD,pays:ME(),date:cal(Math.floor(S.day)),pause:S.paused,armee:S.armies.filter(a=>a.side===ME()&&!a.g).map(a=>[a.id,a.name,N[a.at]?.id,a.units.length])};
}
function mesurer(mode){
  return new Promise(ok=>{
    const m=window.mesures;
    for(const k of Object.keys(m))m[k]=[];
    const max=mode==='zoom'?56:48;
    let t=performance.now(),start=t,dt=[],avant=S.day;
    const pivot=toWorld(743,398);
    let ecart=0;
    const boucle=()=>{
      const now=performance.now();
      dt.push(now-t);t=now;
      if(mode==='zoom'){
        const [x,y]=toScreen(...pivot);
        ecart=Math.max(ecart,Math.hypot(x-743,y-398));
        if(dt.length<=36&&dt.length%3===1)cv.dispatchEvent(new WheelEvent('wheel',{clientX:743,clientY:398,deltaY:(dt.length<19?-1:1)*120,cancelable:true}));
      }
      if(dt.length<max||mode==='zoom'&&ZT&&dt.length<130)return requestAnimationFrame(boucle);
      const bilan=a=>{
        const s=a.slice().sort((a,b)=>a-b),p=q=>+s[Math.floor(q*(s.length-1))].toFixed(2);
        return [s.length,p(.5),p(.95),p(1),+s.reduce((a,b)=>a+b,0).toFixed(2)];
      };
      const profil=Object.fromEntries(Object.entries(m).filter(([,v])=>v.length).map(([k,v])=>[k,bilan(v)]));
      ok({mode,dt:bilan(dt),ms:Math.round(now-start),ecart,s:view.s,jours:S.day-avant,profil});
    };
    requestAnimationFrame(boucle);
  });
}
module.exports=async function fluidite(p,dir){
  const assert=require('node:assert/strict'),path=require('node:path');
  const avant=process.env.REFERENCE_V30==='1',etape=avant?'Avant':'Apres';
  const shot=async nom=>p.screenshot({path:path.join(dir,'V301-'+nom+etape+'.jpg'),quality:89});
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=esp]');
  await p.ev(`(()=>{
    const original=Math.random;
    let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try { $('stGo').click(); } finally { Math.random=original; }
  })()`);
  await p.click('#mGo');
  await p.ev('S.paused=true;centerOn(N[NI.milan].x,N[NI.milan].y,MAXS);true');
  await p.mouse.move(600,15);
  await p.waitForTimeout(8500);
  console.log('SCENE',etape,JSON.stringify(await p.ev(`(${instrumenter})()`)));
  const test=async mode=>{
    const r=await p.ev(`(${mesurer})('${mode}')`);
    console.log('MESURE',etape,JSON.stringify(r));
    assert.ok(r.ecart<1,'Point sous le curseur');
    if(mode==='marche')assert.ok(r.jours>0);
    else assert.equal(r.jours,0);
    return r;
  };
  const repos=await test('pause');
  if(!avant)assert.ok((repos.profil.draw?.[0]||0)<repos.dt[0],'La pause laisse respirer le navigateur');
  await shot('Milan120');
  await p.ev('centerOn(N[NI.milan].x,N[NI.milan].y,40);true');
  await p.waitForTimeout(4800);
  await shot('Milan40');
  await test('zoom');
  console.log('VUE',JSON.stringify(await p.ev(`({vue:[cv.width,cv.height],tampon:[drawLAEA.buffer?.width,drawLAEA.buffer?.height],faces:nordGrille.cache?.faces?.length})`)));
  const depart=await p.ev(`(()=>{
    const n=N[NI.milan],destination=N[NI.cremone];
    const a=S.armies.filter(a=>a.side===ME()&&!a.g&&!a.ship&&a.units.length)
      .sort((a,b)=>Math.hypot(a.x-n.x,a.y-n.y)-Math.hypot(b.x-n.x,b.y-n.y))[0];
    if(!a)return false;
    window.colonneTest=a;
    const but=Math.hypot(n.x-a.x,n.y-a.y)<5?destination:n;
    if(!order(a,but.x,but.y,but.i))return false;
    centerOn(a.x,a.y,MAXS);
    return [a.id,a.name,a.units.length,but.id,a.legs.length];
  })()`);
  console.log('ORDRE',JSON.stringify(depart));
  assert.ok(depart);
  await p.waitForTimeout(4400);
  await p.ev('S.speed=1;S.paused=false;true');
  const marche=await test('marche');
  console.log('PROJECTION',JSON.stringify(await p.ev(`({tampon:[drawLAEA.buffer.width,drawLAEA.buffer.height],
    local:!!nordGrille.cache?.local,inachevee:typeof cameraCarte==='undefined'?null:cameraCarte.incomplete})`)));
  const position=await p.ev(`(()=>{
    const a=window.colonneTest;
    // Point de comparaison après exactement une demi-journée de marche.
    while(S.day<.5-1e-8){tick(Math.min(.01,.5-S.day));updTrail(a,dispPos(a))}
    S.paused=true;computeVis();renderTop();
    centerOn(...dispPos(a),MAXS);
    return [a.x,a.y,S.day,cal(Math.floor(S.day)),a.legs.length];
  })()`);
  console.log('MARCHE',JSON.stringify(position));
  await p.waitForTimeout(3500);
  await shot('Route');
  if(!avant){
    assert.ok(marche.profil.colonne1607?.[0]>0);
    assert.ok(await p.ev('window.colonneTest._sq?.some(q=>pickArmy(...q)===window.colonneTest)'));
    assert.ok(await p.ev(`[.55,1,4,9,21,40,64,120].every(s=>{
      const n=N[NI.milan],v={k:'bourg'};
      return Math.abs(paysage1607.rayon(n,s)/s-paysage1607.rayon(n,1))<1e-8&&
        Math.abs(paysage1607.echelleVillage(v,s)/s-paysage1607.echelleVillage(v,1))<1e-8
    })`));
  }
  if(avant)await p.ev('openWorkshop();true');
  else{
    await p.ev('S.simple=1;nvBuild();true');
    await p.click('#nvBar [data-g="arm"]');
    await p.click('#nvDrop [data-nv="bWork"]');
  }
  await p.waitForTimeout(600);
  if(!avant){
    await p.click('[data-page=collection]');
    assert.equal(await p.locator('[data-patron]').count(),8);
    await shot('Bibliotheque');
    await p.click('[data-patron="3"]');
    await p.click('[data-page=livrees]');
    await p.click('#wVarier');
    assert.equal(await p.ev('wsD.base'),'arquebuse');
    await p.click('[data-page=collection]');
    await p.click('[data-patron="3"]');
    await p.click('[data-page=livrees]');
    await p.click('[data-livree="7"]');
    await p.waitForTimeout(250);
    await shot('Atelier');
    await p.click('#wSave');
    const id=await p.ev('wsD.id');
    assert.ok(id);
    await p.click('#wClose');
    await p.ev('openWorkshop('+id+');true');
    assert.deepEqual(await p.ev('[wsD.base,wsD.pattern,wsD.veste,wsD.coiffe]'),['arquebuse','chevron','#126172','haut']);
    await p.click('[data-page=drapeau]');
    await p.click('[data-opt=quatre]');
    await p.click('[data-opt=ancre]');
    await shot('Heraldique');
    await p.click('#wClose');
    await p.ev('centerOn(N[NI.milan].x,N[NI.milan].y,2);true');
    await p.waitForTimeout(7500);
    await shot('Lombardie');
    // Zoom et dézoom à temps actif, puis choix de la ville au pointeur.
    await p.ev('S.paused=false;centerOn(N[NI.milan].x,N[NI.milan].y,60);true');
    const r=await p.ev(`(${mesurer})('zoom')`);
    console.log('CAMERA EN MARCHE',JSON.stringify(r));
    assert.ok(r.jours>0&&r.ecart<1);
    await p.ev('S.paused=true;centerOn(N[NI.milan].x,N[NI.milan].y,120);true');
    await p.waitForTimeout(500);
    assert.ok(await p.ev('pickTown(...toScreen(N[NI.milan].x,N[NI.milan].y))===N[NI.milan]'));
    await p.setViewportSize({width:1024,height:720});
    await p.waitForTimeout(650);
    assert.ok(await p.ev('cv.width>0&&cv.clientWidth===1024'));
  }else await shot('Atelier');
  assert.deepEqual(p.errs,[]);
};
