'use strict';
const {ouvrir, ecrire} = require('./campagne.cjs');
const parcours = require('../parcours.json');
function essai(gestes) {
  S.paused=true;
  const paris=N[NI.paris], ordres=[], intervalles=[], vues=[], journal=[];
  centerOn(paris.x,paris.y,.38);
  const debut=performance.now();
  let dernier=debut, prochaine=0, pivot=0, geste, dessine=false;
  const dessin=draw;
  draw=function(...args){const ret=dessin(...args);dessine=true;return ret};
  return new Promise((ok,ko)=>{
    function cadre(){
      try {
        const now=performance.now(), t=now-debut;
        intervalles.push(+(now-dernier).toFixed(2));
        if(dessine)vues.push(+t.toFixed(2));
        dessine=false;dernier=now;
        const [x,y]=toScreen(paris.x,paris.y);
        pivot=Math.max(pivot,Math.hypot(x-800,y-450));
        if(geste){
          // Le jeu plafonne une impulsion à un facteur trois.
          // Prolonger le geste pour réellement atteindre les deux extrêmes.
          if(Math.abs((ZT?.s||view.s)-geste.zoom)>.0001)
            cv.dispatchEvent(new WheelEvent('wheel',{clientX:800,clientY:450,
              deltaY:Math.log((ZT?.s||view.s)/geste.zoom)/.0018,cancelable:true}));
          geste.atteint=view.s;
          if(view.s!==geste.origine&&geste.premier==null)geste.premier=now-geste.a;
          if(!ZT&&!cameraCarte.incomplete&&!cameraCarte.fondu&&!cameraCarte.rapide&&
              !cameraCarte.voileFin&&!cameraCarte.lot&&!cameraCarte.raccord&&!cameraCarte.reprise&&
              Math.abs(view.s-geste.zoom)<.001&&geste.fin==null)geste.fin=now-geste.a;
        }
        if(t>=60000) {
          draw=dessin;S.paused=true;
          return ok({intervalles,vues,journal,ordres,pivot,jour:S.day,secours:!!cameraCarte.secours,
            erreurs:cameraCarte.erreurs||0,positions:ordres.map(o=>{const a=S.armies.find(x=>x.id===o.id);
              return [a.id,a.x,a.y,a.units.reduce((n,u)=>n+u.men,0)]})});
        }
        while(prochaine<gestes.length && t>=gestes[prochaine][0]){
          const [ms,zoom,vitesse]=gestes[prochaine++];
          if(ms===31000||gestes[prochaine-1][3]==='ordre') {
            for(const [de,vers] of [['paris','rouen'],['lyon','paris']]){
              const a=S.armies.find(u=>u.side===ME()&&!u.g&&!u.ship&&u.at===NI[de]),b=N[NI[vers]];
              if(!a||!order(a,b.x,b.y,b.i))throw Error('Ordre impossible '+de);
              ordres.push({id:a.id,nom:a.name,de,vers,ms:t});
            }
            S.nav.storms=[{x:paris.x,y:paris.y,id:1607,r:60,vx:0,vy:0,a:0,t:3}];
          }
          S.speed=vitesse||1;S.paused=!vitesse;
          geste={ms,t,a:now,zoom,origine:view.s,vitesse,jour:S.day};
          journal.push(geste);
          if(zoom!==(ZT?.s||view.s))cv.dispatchEvent(new WheelEvent('wheel',{clientX:800,clientY:450,
            deltaY:Math.log((ZT?.s||view.s)/zoom)/.0018,cancelable:true}));
        }
        requestAnimationFrame(cadre);
      } catch(e){draw=dessin;ko(e)}
    }
    requestAnimationFrame(cadre);
  });
}
ouvrir(async({ev,version,page})=>{
  const init=await ev('JSON.stringify(S,(k,v)=>k.startsWith("_")?undefined:v)');
  ecrire('sauvegarde-test.json',JSON.parse(init));
  const numero=Number(process.env.BNW_PASSAGE||0);
  const essais=numero?Object.entries(require('../parcours-cadences.json')).map(([nom,g])=>[nom+'-',numero,g]):
    [1,2,3].map(n=>['',n,parcours]);
  for(const [prefixe,n,gestes] of essais){
    if(n>1||numero)await ev('S=JSON.parse('+JSON.stringify(init)+');afterLoad();S.paused=true;computeVis();true');
    await page.waitForTimeout(1500);
    const r=await ev('('+essai+')('+JSON.stringify(gestes)+')');
    ecrire('web-'+prefixe+n+'.json',{version,...r});
    console.log(n,r.ordres,r.jour,r.pivot,r.erreurs,r.secours,r.intervalles.length);
    if(r.erreurs||r.secours||r.pivot>=1||(!r.jour&&gestes.some(e=>e[2])))throw Error('Trajet invalide');
  }
}).catch(e=>{console.error(e);process.exitCode=1});
