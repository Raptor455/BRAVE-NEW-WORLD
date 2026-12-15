// V30.10 · À cadrage fixe, comparer les pixels de la surface composée.
// Cette mesure visuelle est volontairement séparée des chronométrages.
function preparer(){
  const a=N[NI.paris],b=N[NI.rouen];
  const u=S.armies.find(x=>x.side===ME()&&!x.g&&!x.ship&&x.at===a.i);
  S.paused=true;S.speed=1;
  if(!u||!order(u,b.x,b.y,b.i))throw Error('Ordre vers Rouen impossible');
  S.nav.storms=[{x:a.x,y:a.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
  horizon20.choisir(9);
  const suivre=window.continuite={};
  const afficher=imageCarte,pas=stepZoom;
  stepZoom=function(dt){if(!suivre.fige)return pas(suivre.photo?1/60:dt)};
  imageCarte=function(...args){
    if(suivre.fige)return;
    const r=afficher.apply(this,args);
    if(suivre.photo&&cameraCarte.arrivee){
      suivre.fige=true;suivre.photo=false
    }
    return r
  };
  return {date:cal(S.day),nation:ME(),troupe:u.name,ordre:b.id}
}
function tester(cible,vitesse,retour){
  const a=N[NI.paris],c=cameraCarte,jour=S.day;
  const r={depart:view.s,cible,vitesse,retour,pic:0,somme:0,brut:0,voile:0,sol:0,
    variations:0,erreur:0,attente:0,tuiles:0,final:0,details:0,ecarts:[]};
  const sol=renderTileAt;
  renderTileAt=function(){if(c.rapide)r.tuiles++;return sol.apply(this,arguments)};
  let debut,precedent,arrivee,stable,dernier,calque,alpha=1,entrees=0,ecarts=[];
  const ecran=(s)=>cv.dispatchEvent(new WheelEvent('wheel',{clientX:800,clientY:450,
    deltaY:Math.log((ZT?.s||view.s)/s)/.0018,cancelable:true}));
  return new Promise((resolve,reject)=>{
    function fin(e){
      S.paused=true;renderTileAt=sol;
      if(e)return reject(Error(e+' '+JSON.stringify(r)));
      const [x,y]=toScreen(a.x,a.y);
      r.selection=pickTown(x,y)===a;r.jours=S.day-jour;
      r.calques=!!(c.visible||c.precedente||c.voileFin||c.reprise);
      r.intervalles=[ecarts.length,ecarts.filter(x=>x>33.4).length,Math.round(Math.max(0,...ecarts))];
      resolve(r)
    }
    function image(){
      const now=performance.now();
      if(!debut){
        debut=dernier=now;S.speed=vitesse||1;S.paused=!vitesse;
        ecran(cible);return requestAnimationFrame(image)
      }
      if(now-debut>15000||c.erreurs||c.secours)return fin('Arrivée invalide');
      const [x,y]=toScreen(a.x,a.y);
      r.erreur=Math.max(r.erreur,Math.hypot(x-800,y-450));
      if(vitesse)ecarts.push(now-dernier);
      dernier=now;
      if(!ZT&&Math.abs(view.s-cible)<.001){
        if(!arrivee){arrivee=now;r.attente=Math.round(now-debut)}
        if(!vitesse){
          const pixels=capturerCarte(true);
          if(precedent){
            let d=0;
            for(let i=0;i<pixels.length;i+=4)
              d+=Math.abs(pixels[i]-precedent[i])+Math.abs(pixels[i+1]-precedent[i+1])+Math.abs(pixels[i+2]-precedent[i+2]);
            d=4*d/(3*pixels.length);
            if(c.arrivee)r.brut=+d.toFixed(3);
            r.pic=Math.max(r.pic,+d.toFixed(3));
            r.somme+=d;
            if(d>.01){r.variations++;if(r.ecarts.length<24)r.ecarts.push(+d.toFixed(2))}
          }
          precedent=pixels;
        }
        if(c.voileFin){
          const im=c.voileFin.im;
          if(calque!==c.voileFin){calque=c.voileFin;alpha=1}
          if(c.voileFin.detail)r.details++;
          if(!im.isConnected||getComputedStyle(im).pointerEvents!=='none'||+im.style.opacity>alpha+.001)
            return fin('Calque interactif ou non monotone');
          alpha=+im.style.opacity;r.voile++
        }
        if(c.reprise)r.sol++;
        if(retour&&!entrees&&c.arrivee){
          entrees++;cible=r.depart;r.cible=cible;arrivee=stable=precedent=null;alpha=1;
          ecran(cible);return requestAnimationFrame(image)
        }
        if(!c.rapide&&!c.voileFin&&!c.reprise&&!c.raccord&&!c.lot&&!c.incomplete&&!c.fondu){
          if(!stable)stable=now;
          if(now-stable>250){
            r.somme=+r.somme.toFixed(3);
            r.final=Math.round(stable-arrivee);
            return fin()
          }
        }else stable=0
      }
      requestAnimationFrame(image)
    }
    requestAnimationFrame(image)
  })
}
function interrompre(action){
  const c=cameraCarte;
  const point=toWorld(683,422),ancienne=sel;
  const t=performance.now();
  cv.dispatchEvent(new WheelEvent('wheel',{clientX:683,clientY:422,deltaY:-120,cancelable:true}));
  return new Promise(resolve=>{
    let im;
    function frame(){
      if(performance.now()-t>5000||c.erreurs)return resolve(false);
      if(!im){
        if(!c.voileFin)return requestAnimationFrame(frame);
        const [u,v]=toScreen(...point);
        if(Math.hypot(u-683,v-422)>1)return resolve(false);
        im=c.voileFin.im;
        if(action==='selection')sel={n:NI.paris};
        if(action==='centrage')centerOn(N[NI.rouen].x,N[NI.rouen].y,4);
        if(action==='reprise')S.paused=false;
        return requestAnimationFrame(frame)
      }
      sel=ancienne;S.paused=true;reveillerCarte();
      resolve(!c.voileFin&&!im.isConnected&&(!c.reprise||!S.paused))
    }
    requestAnimationFrame(frame)
  })
}
module.exports=async function continuite(p,dir){
  const assert=require('node:assert/strict'),path=require('node:path');
  const avant=process.env.REFERENCE_V309==='1';
  await p.setViewportSize({width:1600,height:900});
  await p.click('#chgNew');await p.click('#stPeo [data-peo=fra]');
  await p.ev("(()=>{const orig=Math.random;let graine=16070301;Math.random=()=>((graine=(Math.imul(1664525,graine)+1013904223)>>>0)/4294967296);try{$('stGo').click()}finally{Math.random=orig}})()");
  await p.click('#mGo');await p.mouse.move(10,10);
  console.log('CONTEXTE',JSON.stringify(await p.ev('('+preparer+')()')));
  async function placer(s){
    await p.ev('S.paused=true;centerOn(N[NI.paris].x,N[NI.paris].y,'+s+');reveillerCarte();true');
    await p.waitForTimeout(850);
    await p.waitForFunction(()=>window.__ev('!cameraCarte.incomplete&&!cameraCarte.lot&&!cameraCarte.raccord&&!cameraCarte.rapide&&!cameraCarte.fondu&&!cameraCarte.voileFin&&!cameraCarte.reprise'),null,{timeout:21000})
  }
  const photo=nom=>p.screenshot({path:path.join(dir,'V3010-'+nom+(avant?'Avant':'Apres')+'.jpg'),quality:92});
  for(const [s,nom] of [[.45,'Europe'],[.78,'Region'],[12.5,'Ville'],[64,'Paris']]){
    await placer(s);
    await photo(nom)
  }
  await placer(64/Math.exp(.216));
  await p.ev('continuite.photo=true;true');
  await p.mouse.move(800,450);await p.mouse.wheel(0,-120);
  await p.waitForFunction(()=>window.continuite.fige);
  const [s,x,y]=await p.ev('[view.s,...toScreen(N[NI.paris].x,N[NI.paris].y)]');
  assert.ok(Math.abs(s-64)<.01&&Math.hypot(x-800,y-450)<1);
  await photo('Arret');
  await p.ev('continuite.fige=false;true');
  await p.mouse.move(10,10);await p.waitForTimeout(700);
  let actifs=0;
  for(const [a,b,v=0,retour=false] of [[.38,.48],[.48,.38],[.61,.86],[.86,.61],[4,5],[5,4],[9.76,13.76],[13.76,9.76],
    [51,64],[64,51],[4,5,0,true],[10,13,0,true],[4,5,1],[5,4,1],[51,64,1],[.61,.86,10],[.86,.61,10]]){
    await placer(a);
    const r=await p.ev('('+tester+')('+[b,v,retour]+')');
    console.log('CONTINU',JSON.stringify(r));
    assert.ok(!r.calques&&r.selection&&r.erreur<1&&!r.tuiles&&(v?r.jours>0:r.jours===0));
    if(!avant&&!v)assert.ok(r.voile&&r.brut<.05,'Le premier rendu fixe doit conserver le cadre affiché');
    if(v&&r.sol)actifs++
  }
  if(!avant){
    assert.ok(actifs>=2,'Les mobiles avancent sur le décor en transition');
    // Interrompre au premier rendu fixe et vérifier le retrait immédiat
    // de l'image précédente pour un ordre ou un déplacement de caméra.
    for(const action of ['selection','centrage','reprise']){
      await placer(4);
      const ok=await p.ev('('+interrompre+')('+JSON.stringify(action)+')');
      console.log('INTERRUPTION',action,ok);assert.ok(ok)
    }
  }
  assert.deepEqual(p.errs,[])
};
