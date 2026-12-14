// V30.9 · Deux marches simultanées à caméra fixe.
// Mesurer de vrais intervalles entre rappels du navigateur, sans capture.
function departs(){
  S.paused=true;S.speed=1;
  const ordres=[];
  for(const [de,vers] of [['paris','rouen'],['lyon','paris']]){
    const a=N[NI[de]],b=N[NI[vers]];
    const u=S.armies.find(u=>u.side===ME()&&!u.g&&!u.ship&&u.at===a.i);
    if(!u||!order(u,b.x,b.y,b.i)||!u.legs.length)throw Error('Marche impossible depuis '+de);
    ordres.push({id:u.id,nom:u.name,de,vers})
  }
  const a=N[NI.paris];
  horizon20.choisir(9);S.nav.storms=[{x:a.x,y:a.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  // Même instant de campagne pour toutes les vues de comparaison.
  tick(.12);computeVis();
  return {pays:ME(),date:cal(S.day),ordres,effectif:S.armies.length}
}
function mesurer(ids,vitesse){
  const armees=ids.map(id=>S.armies.find(a=>a.id===id)),positions=armees.map(a=>[a.x,a.y]);
  const origine=S.day,intervalles=[],totaux={},pics={},nombres={};
  const garder=[tick,computeVis,imageCarte,dessinerProjection,drawLAEA,drawDynamic,decorsCarte,renderTop,daily,save,draw];
  const livraisons=[];let derniereImage,pret=false;
  const chrono=(fn,nom)=>new Proxy(fn,{apply(f,o,args){
    const t=performance.now(),r=Reflect.apply(f,o,args),dt=performance.now()-t;
    if(nom==='dessin')pret=true;
    totaux[nom]=(totaux[nom]||0)+dt;
    pics[nom]=Math.max(pics[nom]||0,dt);nombres[nom]=(nombres[nom]||0)+1;
    return r
  }});
  return new Promise(resolve=>{
    let dernier,debut;
    function frame(){
      const t=performance.now();
      if(!debut){
        debut=dernier=derniereImage=t;
        [tick,computeVis,imageCarte,dessinerProjection,drawLAEA,drawDynamic,decorsCarte,renderTop,daily,save,draw]=
          garder.map((fn,i)=>chrono(fn,['tick','vision','carte','projection','couches','mobiles','decors','interface','jour','sauvegarde','dessin'][i]));
        S.speed=vitesse;S.paused=false;
        return requestAnimationFrame(frame)
      }
      // Un rafraîchissement doit correspondre à un nouveau dessin.
      if(pret){
        livraisons.push(t-derniereImage);
        derniereImage=t;pret=false
      }
      intervalles.push(t-dernier);dernier=t;
      if(t-debut<2200&&!S.paused&&!cameraCarte.erreurs)return requestAnimationFrame(frame);
      S.paused=true;
      [tick,computeVis,imageCarte,dessinerProjection,drawLAEA,drawDynamic,decorsCarte,renderTop,daily,save,draw]=garder;
      const duree=t-debut,n=intervalles.length;
      const distance=armees.map((a,i)=>Math.hypot(a.x-positions[i][0],a.y-positions[i][1]));
      intervalles.sort((a,b)=>a-b);
      const q=p=>+intervalles[Math.floor((n-1)*p)].toFixed(1);
      const faces=nordGrille.cache?.faces||[],panneaux=faces.filter(f=>!f.path);
      const cout={};
      for(const k of Object.keys(totaux))cout[k]=[nombres[k],+(totaux[k]/nombres[k]).toFixed(2),+pics[k].toFixed(2)];
      livraisons.sort((a,b)=>a-b);
      const presentes=[livraisons.length,livraisons.filter(t=>t>33.4).length,
        ...[.5,.95,1].map(p=>+(livraisons[Math.floor((livraisons.length-1)*p)]||0).toFixed(1))];
      resolve({presentes,zoom:view.s,vitesse,jour:S.day-origine,duree:Math.round(duree),n,lents:intervalles.filter(v=>v>33.4).length,
        p50:q(.5),p95:q(.95),pic:q(1),distance,cout,faces:faces.length,panneaux:panneaux.length,
        erreur:Math.max(0,...panneaux.map(f=>f.erreur)),meteo:S.nav.storms.some(o=>o.id===1607&&Number.isFinite(o.x+o.y+o.a)),
        secours:!!cameraCarte.secours,erreurs:cameraCarte.erreurs||0})
    }
    requestAnimationFrame(frame)
  })
}
// Les changements de jour sont plus rares que les images de la marche.
// Les mesurer à part, sur trois jours, sans modifier la vitesse du jeu.
function calendrier(){
  const cles=['daily','save','visDaily','intelDaily','seaSupplied','popSnap','popSettle','bridgesDaily','cleanArmy','villagesDaily','fleetsDaily','depotsDaily','convoysDaily','raidsDaily','agDaily','qhDaily','navDaily','vigDaily','exhDaily','blockDaily','aiRaidsDaily','ecoDaily','peuDaily','comDaily','caraDaily','depSweep','eqStaffAll','exDaily','coExPack','capSync','iacQueue','iacSweep','trDaily','goodsDaily','ftDaily','coGrowth','indInit','dvReqDaily','dvPromDaily','renderAll','renderTop','renderSide'];
  const anciens={},bilan=[];
  let cumuls={};
  try{
    for(const k of cles){
      const fn=eval(k);anciens[k]=fn;
      const sonde=new Proxy(fn,{apply(f,o,args){
        const t=performance.now();
        try{return Reflect.apply(f,o,args)}
        finally{cumuls[k]=(cumuls[k]||0)+performance.now()-t}
      }});
      eval(k+'=sonde')
    }
    for(let i=0;i<3;i++){
      cumuls={};
      const d=Math.floor(S.day);
      for(let j=0;j<5&&Math.floor(S.day)===d&&!S.cur;j++)tick(.25);
      bilan.push(Object.fromEntries(Object.entries(cumuls).filter(([k,v])=>v>=.3).sort((a,b)=>b[1]-a[1]).map(([k,v])=>[k,+v.toFixed(2)])))
    }
    return {bilan,jour:S.day}
  }finally{
    for(const k in anciens)eval(k+'=anciens[k]')
  }
}
module.exports=async function rythme(p,dir){
  const path=require('node:path'),fs=require('node:fs'),assert=require('node:assert/strict');
  const avant=process.env.REFERENCE_V308==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev(`(()=>{
    const original=Math.random;let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try{$('stGo').click()}finally{Math.random=original}
  })()`);
  await p.click('#mGo');await p.mouse.move(10,10);
  const depart=await p.ev(`(${departs})()`);
  console.log('MARCHES',JSON.stringify(depart));
  const ids=depart.ordres.map(o=>o.id);
  async function placer(s){
    await p.ev(`S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,${s});true`);
    await p.waitForTimeout(950);
    await p.waitForFunction(()=>window.__ev('!cameraCarte.incomplete&&!cameraCarte.lot&&!cameraCarte.raccord&&!cameraCarte.rapide&&!cameraCarte.fondu'),null,{timeout:22000})
  }
  for(const [s,nom] of [[.61,'Europe'],[1.3,'France'],[64,'Paris']]){
    await placer(s);
    const {jpeg,...r}=await p.ev(`(()=>{
      const [x,y]=toScreen(N[NI.paris].x,N[NI.paris].y);
      return {x,y,s:view.s,jour:S.day,jpeg:cv.toDataURL('image/jpeg',.92)}
    })()`);
    console.log('VUE',nom,JSON.stringify(r));
    if(nom==='Paris'){
      // Rendu de marche au même instant pour contrôler la définition
      // du tampon Auto. Hors mesures et sans avancer le calendrier.
      const marche=await p.ev(`(()=>{
        S.paused=false;
        try{imageCarte(performance.now(),true);return cv.toDataURL('image/jpeg',.92)}
        finally{S.paused=true;reveillerCarte()}
      })()`);
      fs.writeFileSync(path.join(dir,'V309-Marche'+(avant?'Avant':'Apres')+'.jpg'),Buffer.from(marche.split(',')[1],'base64'))
    }
    assert.ok(Math.hypot(r.x-800,r.y-450)<1&&Math.abs(r.s-s)<.001);
    fs.writeFileSync(path.join(dir,'V309-'+nom+(avant?'Avant':'Apres')+'.jpg'),Buffer.from(jpeg.split(',')[1],'base64'))
  }
  for(const [s,v] of [[.61,1],[.86,1],[4,1],[14,1],[64,1],[1.3,4]]){
    await placer(s);
    const r=await p.ev(`(${mesurer})(${JSON.stringify(ids)},${v})`);
    console.log('RYTHME',JSON.stringify(r));
    assert.ok(r.meteo&&r.jour>0&&r.distance.every(d=>d>0)&&r.n>=5&&!r.erreurs&&!r.secours);
    assert.ok(r.cout.mobiles[0]>=r.n-1&&r.cout.tick[0]>=r.n-1&&r.presentes[0]===r.n);
    if(!avant){
      assert.ok(r.erreur<=.85);
      if(s===4)assert.ok(r.panneaux>0)
    }
  }
  console.log('CALENDRIER',JSON.stringify(await p.ev(`(${calendrier})()`)));
  assert.deepEqual(p.errs,[])
};
