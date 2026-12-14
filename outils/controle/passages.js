// V30.6 · Même départ de Paris pour les deux seuils. Les captures sont
// faites hors chronométrage. Aucun changement de rythme dans les mesures.
function instrumenter(){
  const a=N[NI.paris],b=N[NI.rouen],troupe=S.armies.find(u=>u.side===ME()&&!u.g&&!u.ship&&u.at===a.i);
  S.paused=true;S.speed=1;
  if(!troupe||!order(troupe,b.x,b.y,b.i))throw Error('Départ de Paris impossible');
  horizon20.choisir(9);S.nav.storms=[{x:a.x,y:a.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  const suivi=window.traverse={};
  const initial=draw,tuile=renderTileAt,vise=perfWant;
  draw=function(...args){
    if(suivi.actif&&cameraCarte.rapide)suivi.actif.dessins++;
    return initial.apply(this,args)
  };
  renderTileAt=function(...args){
    if(suivi.actif&&cameraCarte.rapide)suivi.actif.tuiles++;
    return tuile.apply(this,args)
  };
  perfWant=function(liste){
    if(suivi.actif&&cameraCarte.rapide&&liste.length)suivi.actif.demandes++;
    return vise.apply(this,arguments)
  };
  const pas=stepZoom,dessiner=imageCarte;
  stepZoom=function(dt){if(suivi.fige)return;return pas(suivi.cliche?1/60:dt)};
  imageCarte=function(...args){
    if(suivi.fige)return;
    const avant=cameraCarte.niveau;
    const r=dessiner.apply(this,args);
    if(suivi.cliche&&cameraCarte.rapide&&avant!==cameraCarte.niveau){
      const [x,y]=toScreen(a.x,a.y);
      suivi.photo={x,y,s:view.s,avant,apres:cameraCarte.niveau,
        passage:!!cameraCarte.passage,jpeg:capturerCarte()};
      suivi.cliche=false;suivi.fige=true
    }
    if(suivi.fin&&!ZT&&cameraCarte.rapide&&cameraCarte.niveau===1){
      const [x,y]=toScreen(a.x,a.y);
      suivi.fond={x,y,s:view.s,passage:!!cameraCarte.passage,jpeg:capturerCarte()};
      suivi.fin=false
    }
    return r
  };
  return {pays:ME(),date:cal(S.day),armee:troupe.name,ordre:b.id}
}
function franchir(cible,marche){
  const x=cv.clientWidth*.46,y=cv.clientHeight*.54;
  const point=toWorld(x,y),jour=S.day;
  S.paused=!marche;
  const m=traverse.actif={depart:view.s,cible,marche,dessins:0,tuiles:0,demandes:0,erreur:0,passage:0,changements:0};
  const delais=[],suite=[];
  let dernier,debut,niveau=cameraCarte.niveau;
  return new Promise((resolve,reject)=>{
    function image(){
      const t=performance.now();
      if(!debut){
        debut=dernier=t;
        cv.dispatchEvent(new WheelEvent('wheel',{clientX:x,clientY:y,deltaY:Math.log(view.s/cible)/.0018,cancelable:true}));
        return requestAnimationFrame(image)
      }
      const [X,Y]=toScreen(...point);
      m.erreur=Math.max(m.erreur,Math.hypot(X-x,Y-y));
      if(niveau!==cameraCarte.niveau){niveau=cameraCarte.niveau;m.changements++}
      if(cameraCarte.passage)m.passage++;
      if(ZT||cameraCarte.rapide)delais.push(t-dernier);
      else suite.push(t-dernier);
      dernier=t;
      if(t-debut>9000)return reject(Error('Caméra instable'));
      if(suite.length<12)return requestAnimationFrame(image);
      const q=a=>{a.sort((x,y)=>x-y);return [a.length,a.filter(x=>x>33.4).length,
        +a[Math.floor((a.length-1)*.95)].toFixed(1),+a.at(-1).toFixed(1)]};
      S.paused=true;traverse.actif=null;
      resolve({...m,s:view.s,niveau,jours:S.day-jour,geste:q(delais),arret:q(suite),
        fini:!ZT&&!cameraCarte.passage&&!cameraCarte.secours&&!cameraCarte.erreurs})
    }
    requestAnimationFrame(image)
  })
}
module.exports=async function passages(p,dir){
  const path=require('node:path'),fs=require('node:fs'),assert=require('node:assert/strict');
  const avant=process.env.REFERENCE_V305==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');await p.mouse.move(10,10);
  console.log('ITINERAIRE',JSON.stringify(await p.ev(`(${instrumenter})()`)));
  async function placer(s){
    await p.ev(`S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,${s});true`);
    await p.waitForTimeout(1100);
    for(let i=0;i<45&&await p.ev('cameraCarte.incomplete||performance.now()<cameraCarte.finTuiles');i++)await p.waitForTimeout(200)
  }
  function photo(nom,{jpeg,...r}){
    console.log('PLAN',nom,JSON.stringify(r));
    const fichier='V306-'+nom+(avant?'Avant':'Apres')+'.jpg';
    fs.writeFileSync(path.join(dir,fichier),Buffer.from(jpeg.split(',')[1],'base64'))
  }
  for(const [nom,s,sens] of [['Strategie',.655,-120],['Terrain',10.48,-120],['Recul',12.72,120]]){
    await placer(s);
    await p.mouse.move(800,450);
    await p.ev(`traverse.photo=null;traverse.cliche=true;traverse.fin=${nom==='Strategie'};true`);
    await p.mouse.wheel(0,sens);
    await p.waitForFunction(()=>!!window.traverse.photo,null,{timeout:4500});
    const r=await p.ev('traverse.photo');photo(nom,r);
    if(nom==='Terrain'){
      // Capture de la composition réelle dans la fenêtre de jeu.
      const avant308=process.env.REFERENCE_V308==='1';
      await p.screenshot({path:path.join(dir,'V309-Passage'+(avant308?'Avant':'Apres')+'.jpg'),quality:92});
      if(!avant308){
        const couches=await p.ev(`[cameraCarte.visible,cameraCarte.precedente].every(c=>c?.isConnected&&getComputedStyle(c).pointerEvents==='none')`);
        assert.ok(couches)
      }
    }
    await p.ev('traverse.fige=false;true');
    assert.ok(Math.hypot(r.x-800,r.y-450)<1);
    if(!avant)assert.ok(r.passage);
    await p.waitForFunction(()=>!window.traverse.cliche&&!window.traverse.fin);
    if(nom==='Strategie'){
      const fond=await p.ev('traverse.fond');
      assert.ok(!fond.passage&&Math.hypot(fond.x-800,fond.y-450)<1);
      photo('Fond',fond)
    }
    await p.waitForTimeout(800);
    assert.ok(await p.ev('!cameraCarte.visible&&!cameraCarte.precedente'))
  }
  // Échantillonner le fond seul, sans villes ni tuiles. L'intérieur
  // de la France ne doit pas reprendre les couleurs de la Manche.
  const fond=await p.ev(`(()=>{
    const tampon=document.createElement('canvas');tampon.width=5;tampon.height=1;
    const g=tampon.getContext('2d');
    [[2.35,48.86],[2.1,47.65],[3.8,47.55],[.7,47.6],[-2,50]].forEach(([lon,lat],i)=>{
      const [x,y]=laeaF(lon,lat);
      g.drawImage(relief.c,Math.floor(x*relief.R)-2,Math.floor(y*relief.R)-2,5,5,i,0,1,1)
    });
    const d=g.getImageData(0,0,5,1).data;
    return Array.from({length:5},(_,i)=>Array.from(d.slice(4*i,4*i+3)))
  })()`);
  console.log('FOND',JSON.stringify(fond));
  if(!avant){
    assert.ok(fond.slice(0,4).every(([r,g,b])=>g>b));
    assert.ok(fond[4][2]>fond[4][0]);
    // Seuls les bords doivent disparaître au recul. Vérifier que
    // l'opération de composition conserve le centre et les côtés voisins.
    const masque=await p.ev(`(()=>{
      const c=document.createElement('canvas');c.width=c.height=100;
      const g=c.getContext('2d');g.fillRect(0,0,100,100);
      estomperBords(c,.2,[0,1,0,1]);
      const a=(x,y)=>g.getImageData(x,y,1,1).data[3];
      return [a(50,50),a(0,50),a(10,50),a(50,0),a(99,99)]
    })()`);
    assert.ok(masque[0]===255&&masque[1]<15&&masque[2]>100&&masque[2]<160&&masque[3]<15&&masque[4]===255)
  }
  await placer(64);
  photo('Paris',await p.ev(`({s:view.s,jour:S.day,jpeg:capturerCarte()})`));
  for(const facteur of [1,16]){
    const a=facteur*.61,b=facteur*.86;
    await placer(a);
    for(const marche of [false,true]){
      for(const cible of [b,a,b,a]){
        const r=await p.ev(`(${franchir})(${cible},${marche})`);
        console.log('PASSAGE',JSON.stringify(r));
        assert.ok(r.fini&&Math.abs(r.s-cible)<.001&&r.erreur<1);
        assert.ok(r.changements===1&&r.geste[0]>2&&r.tuiles===0);
        assert.ok(marche?r.jours>0:r.jours===0);
        if(!avant&&!marche)assert.ok(r.passage>=1)
      }
    }
  }
  // Sur plusieurs changements de jour, vérifier les deux sens à ×10.
  await placer(.61);
  await p.ev('S.speed=10;true');
  let duree=0;
  for(const cible of [.86,.61,.86,.61,.86,.61]){
    const r=await p.ev(`(${franchir})(${cible},true)`);
    console.log('ACCELERE',JSON.stringify(r));
    duree+=r.jours;
    assert.ok(r.fini&&r.changements===1&&r.tuiles===0&&r.erreur<1&&r.jours>0);
  }
  assert.ok(duree>1);
  assert.deepEqual(p.errs,[])
};
