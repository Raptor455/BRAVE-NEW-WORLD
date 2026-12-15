'use strict';
// Cette fonction s'exécute dans la fermeture de la campagne hors ligne.
// La géographie, les chemins et le temps sont ceux du jeu, en km LAEA et en jours.
function installer() {
  const origine=N[NI.paris], [lon,lat]=laeaI(origine.x,origine.y);
  const proj=(x,y)=>{
    const [l,p]=laeaI(x,y);
    return [(l-lon)*NORD_X,(lat-p)*NORD_Y];
  };
  const pos=o=>proj(o.x,o.y);
  const terrain=p=>p[0]>-2600 && p[0]<3150 && p[1]>-2200 && p[1]<2050;
  const villes=N.filter(n=>!n.col&&terrain(pos(n))&&exKnown(ME(),n.x,n.y));
  const lieux=villes.map(n=>({id:n.id,i:n.i,nom:n.n,region:n.reg||'',p:pos(n),km:[n.x,n.y],pays:ownerN(n.i),
    taille:n.size,port:!!n.port,capitale:sidesList().some(f=>capOf(f)===n.i)}));
  let chefs=[];
  const reclasser=()=>chefs=S.armies.filter(a=>!a.g&&!a.dead&&!a.ship&&!a.bande&&a.side===ME()&&terrain(pos(a)))
    .map(a=>a.id).sort((a,b)=>a-b);
  reclasser();
  const force=a=>Math.round(a.units.reduce((n,u)=>n+u.men,0));
  const origineEtat=JSON.stringify(S);
  let masques=new Set();
  // La simulation ne fabrique plus d'images de terrain à la demande.
  let godot=false;
  window.passerEnGodot=(natif=false)=>{godot=natif;imageCarte=()=>{};drawDynamic=()=>{}};
  const trajet=legs=>legs.map(pos);
  const date=j=>{const c=cal(Math.floor(j));return (c.dm===1?'1er':c.dm)+' '+MONTHS[c.mo]+' '+c.year};
  const orage=()=>({x:origine.x,y:origine.y,id:1607,r:60,vx:0,vy:0,a:0,t:3});
  let souverainetes='',dernierJour=-1;
  function etat(complet) {
    reclasser();
    const unites=[];
    for(const a of S.armies) {
      if(a.dead||a.ship||!terrain(pos(a))||a.g&&!a.legs.length)continue;
      const moi=a.side===ME();
      if(!moi&&a.inG)continue;
      const v=visOfArmy(a);
      if(!v)continue;
      if(v!==2){unites.push({p:pos(a),incertain:true});continue}
      const u={id:a.id,nom:a.name,p:pos(a),km:[a.x,a.y],hommes:force(a),
        pays:a.side,compagnie:!!a.bande,regiments:a.units.length};
      if(moi)Object.assign(u,{route:trajet(a.legs),vers:a.legs.length?N[a.target]?.id||'':'',lieu:N[a.at]?.id||'',
        fatigue:a.fat||0,moral:a.mor??null,allure:a.pace||'norm',
        camp:a.camp?(a.camp.ok?'pret':'travaux'):!a.legs.length&&!a.ship&&!a.inG&&
          (a.at==null||ownerN(a.at)!==a.side||N[a.at].col)?'possible':'',
        vivres:Math.round(foodDays(a)*10)/10,commandable:chefs.includes(a.id)});
      unites.push(u);
    }
    const presents=new Set();
    const vision=SRC.filter(q=>terrain(proj(q[0],q[1]))).map(q=>{
      const v=vsOf(q), p=proj(q[0],q[1]), cle=[v.x,v.y,v.R1,q[3]].join('/');
      const m={p,cle,axeX:proj(q[0]+v.R1,q[1]),axeY:proj(q[0],q[1]+v.R1)};
      if(!masques.has(cle))m.png=vsMask(v).toDataURL().split(',')[1];
      presents.add(cle);
      return m;
    });
    masques=presents;
    const r={schema:1,chefs,jour:S.day,date:godot?undefined:date(S.day),or:S.gold[ME()],unites,vision,
      meteo:S.nav.storms.filter(o=>terrain(pos(o))).map(o=>({p:pos(o),r:o.r})),
      commission:S.libres?.marches.find(j=>j.pays===ME())||null,
      pontsCoupes:Object.keys(S.pont||{}),combat:!!(S.cur||NAVQ.length),arret:!!(S.cur||S.over||NAVQ.length)};
    if(complet)Object.assign(r,{pays:ME(),scenario:S.bnw,lieux,chefs,heure:9,
      secondesParJour:DAY_S,projection:{lon,lat,x:NORD_X,y:NORD_Y},
      compagnies:S.libres||null,contrat:S.compagnie?.contrat||null});
    if(complet||Math.floor(S.day)!==dernierJour){
      dernierJour=Math.floor(S.day);
      const liste=N.map(n=>ownerN(n.i)), cle=liste.join('/');
      if(complet||cle!==souverainetes){
        souverainetes=cle;
        r.proprietaires=liste;
      }
    }
    window.flottes40(r,proj,terrain);
    if(window.colonnes35)window.colonnes35(r,complet);
    return r;
  }
  function commande(req){
    const debut=performance.now();
    if(req.schema!==1)throw Error('Format de commande inconnu');
    if(req.type==='sauver'){
      // Uniquement le stockage éphémère de cette page de test.
      save();
      const partie=load();
      if(!partie||partie.day!==S.day)throw Error('Sauvegarde de test impossible');
      return {schema:1,partie:JSON.stringify(partie)};
    }
    if(['init','reprise','charger'].includes(req.type)){
      if(req.type!=='init'){
        const partie=JSON.parse(req.type==='charger'?req.partie:origineEtat);
        if(partie?.bnw!==1607||!partie.monde||!Array.isArray(partie.hum)||!partie.hum.includes('fra')||
          !Array.isArray(partie.armies)||partie.cur||!Number.isFinite(partie.day)||
          !partie.armies.some(a=>a.side==='fra'))
          return {schema:1,refus:'Point de reprise incompatible'};
        S=partie;fixOldSave();afterLoad();S.paused=true;computeVis();
      }
      masques.clear();
      return etat(true);
    }
    if(req.type==='retourCombat'){masques.clear();dernierJour=-1;return etat(false)}
    if(S.cur||S.over||NAVQ.length)return etat(false);
    if(req.type==='marine')return window.marine40(req,etat,proj);
    if(req.type==='conseil'){
      const conseil=window.conseil37(req);
      return {...etat(false),conseil};
    }
    if(['atelier','modele','lever','marche','signer','rompre'].includes(req.type))
      return window.armees35(req,etat,chefs,proj);
    if(['ordre','apercu','halte','allure','camp'].includes(req.type))
      return {...window.itineraire36(req,{chefs,villes,proj,date,etat,lon,lat,terrain,godot}),ms:performance.now()-debut};
    if(req.type==='pluie'){
      S.nav.storms=S.nav.storms.filter(o=>o.id!==1607);
      if(req.active)S.nav.storms.push(orage());
    } else if(req.type==='pas'){
      if(!Number.isInteger(req.n)||req.n<1||req.n>64)throw Error('Pas invalide');
      const marche=S.armies.filter(a=>chefs.includes(a.id)&&a.legs.length);
      for(let i=0;i<req.n&&!S.cur&&!S.over&&!NAVQ.length;i++){
        S.paused=false;
        tick(1/64);
        computeVis();
        if(S.paused||marche.some(a=>!a.legs.length))break;
      }
      S.paused=true;
    } else throw Error('Commande inconnue');
    const ms=performance.now()-debut;
    return {...etat(false),ms};
  }
  window.commande31=commande;
}
async function connecter({ev,page}){
  await ev('('+installer+')()');
  await ev('('+require('./itineraires.cjs').installer+')()');
  await ev('('+require('./armees.cjs').installerArmees+')()');
  await ev('('+require('./marine.cjs').installerMarine+')()');
  await ev('('+require('./conseil.cjs').installer+')()');
  const executer=req=>page.evaluate(r=>window.commande31(r),{schema:1,...req});
  return require('./bataille.cjs').brancher({ev,page},executer);
}
module.exports={connecter};
