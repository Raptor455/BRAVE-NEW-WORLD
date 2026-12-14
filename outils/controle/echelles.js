// Marches et inversions rapides à cheval sur les deux seuils, puis en gros plan.
function inversions(marche){
  return new Promise(resolve=>{
    const debut=S.day,pivot=[cv.clientWidth*.44,cv.clientHeight*.47],point=toWorld(...pivot);
    const pas=[-240,-240,-240,-240,240,240,240,-240,240,240,240,240,240,-240,-240,240,-240,-240];
    const mesures={image:0,terrain:0,decor:0,pivot:0,delai:0,jours:0,stable:false};
    const tuile=renderTileAt,decor=decorsCarte;
    renderTileAt=function(){if(cameraCarte.rapide)mesures.terrain++;return tuile.apply(this,arguments)};
    decorsCarte=function(){if(cameraCarte.rapide)mesures.decor++;return decor.apply(this,arguments)};
    let dernier=performance.now(),i=0;
    S.paused=!marche;S.speed=1;
    function suite(){
      const t=performance.now(),q=toScreen(...point);
      mesures.pivot=Math.max(mesures.pivot,Math.hypot(q[0]-pivot[0],q[1]-pivot[1]));
      mesures.delai=Math.max(mesures.delai,Math.round(t-dernier));dernier=t;
      if(mesures.image++<180){
        if(i<pas.length){
          cv.dispatchEvent(new WheelEvent('wheel',{clientX:pivot[0],clientY:pivot[1],deltaY:pas[i++],cancelable:true}));
          return requestAnimationFrame(suite)
        }
        if(ZT||cameraCarte.rapide)return requestAnimationFrame(suite)
      }
      mesures.stable=!ZT&&!cameraCarte.rapide;
      mesures.jours=S.day-debut;S.paused=true;
      renderTileAt=tuile;decorsCarte=decor;
      resolve(mesures)
    }
    requestAnimationFrame(suite)
  })
}
module.exports=async function echelles(p,dir){
  const path=require('node:path'),assert=require('node:assert/strict');
  const avant=process.env.REFERENCE_V32==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');await p.mouse.move(10,10);
  for(const [nom,s,niveau] of [['Europe',.38,0],['France',1.8,1],['Paris',120,2]]){
    await p.ev(`S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,${s});true`);
    // Deux lectures consécutives sur un cadre complet. La géographie
    // peut arriver entre deux appels et relancer le dessin de la zone.
    let r,stable=0;
    for(let i=0;i<32;i++){
      await p.waitForTimeout(300);
      r=await p.ev(`({jour:S.day,pays:ME(),s:view.s,centre:pickTown(cv.clientWidth/2,cv.clientHeight/2)===N[NI.paris],
      erreurs:cameraCarte.erreurs||0,pret:!cameraCarte.incomplete,niveau:cameraCarte.niveau,
      drapeaux:S.armies.filter(a=>a._p&&a.side===ME()&&pickArmy(...grpScr(a))===a).length})`);
      stable=r.pret?stable+1:0;
      if(i>=5&&stable>=2)break
    }
    console.log('CADRAGE',nom,JSON.stringify(r));
    await p.screenshot({path:path.join(dir,'V303-'+nom+(avant?'Avant':'Apres')+'.jpg'),quality:91});
    assert.ok(r.centre&&Math.abs(r.s-s)<.001&&!r.erreurs);
    if(!avant){
      assert.equal(r.niveau,niveau);
      if(!niveau)assert.ok(r.drapeaux>0);
      if(niveau===2){
        assert.ok(r.pret&&stable>=2,'Le gros plan doit se stabiliser');
        assert.ok(await p.ev('echelles1607.cultures.actif&&!!echelles1607.cultures.motif(1,season())'));
      }
    }
  }
  for(const [s,marche] of [[.62,false],[9,true],[51,false]]){
    await p.ev(`S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,${s});true`);
    await p.waitForTimeout(570);
    const r=await p.ev(`(${inversions})(${marche})`);
    console.log('INVERSIONS',s,JSON.stringify(r));
    assert.ok(r.stable&&r.pivot<1);
    assert.ok(marche?r.jours>0:r.jours===0);
    if(!avant){
      assert.equal(r.terrain,0);assert.equal(r.decor,0);
      assert.ok(await p.ev('!cameraCarte.erreurs&&!cameraCarte.secours'));
    }
  }
  assert.deepEqual(p.errs,[]);
};
