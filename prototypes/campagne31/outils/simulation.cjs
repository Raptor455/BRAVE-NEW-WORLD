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
  let godot=false,solo=false;
  window.passerEnGodot=(natif=false,local=false)=>{
    godot=natif;solo=natif&&local;window.bnwNatif55=natif;
    imageCarte=()=>{};drawDynamic=()=>{};
  };
  // Seuls les chefs du joueur solo fournissent des segments au moteur natif.
  // Conserver les références pour détecter une réorientation entre deux pas.
  let origines=new Map(),projets=null,pas=0,natifs=0,replis=0;
  function segments(){
    const liste=[];
    origines=new Map();
    for(const a of S.armies){
      if(!chefs.includes(a.id)||!a.legs.length||a.mut||a.decamp)continue;
      const legs=a.legs.slice(0,8);
      let avant=a;
      const route=legs.map(l=>{
        const v=legSpeed(a,l.type,l.tf,avant.x,avant.y);
        avant=l;
        return [l.x,l.y,v];
      });
      if(!route.every(l=>Number.isFinite(l[2])&&l[2]>0))continue;
      origines.set(a.id,{legs,route,taille:a.legs.length});
      liste.push([a.id,a.x,a.y,route]);
    }
    return liste;
  }
  window.__deplacer53=(a,L,vitesse,budget)=>{
    if(!solo||!origines.has(a.id))return false;
    const avant=origines.get(a.id),position=projets?.[a.id]?.[pas];
    const k=avant.taille-a.legs.length;
    // Le pont, le col, le déclenchement de l'arrivée et le reliquat d'un
    // franchissement sont toujours évalués à l'instant exact dans tick.
    if(position&&position[0]===k&&avant.legs[k]===L&&avant.route[k][2]===vitesse&&
       L.x===avant.route[k][0]&&L.y===avant.route[k][1]){
      const [,x,y]=position,dx=x-a.x,dy=y-a.y,ux=L.x-a.x,uy=L.y-a.y;
      const d=vitesse*budget;
      // Une modification du trajet, du budget ou de l'origine invalide
      // immédiatement la proposition. Aucun saut de position n'est accepté.
      if(Number.isFinite(x)&&Number.isFinite(y)&&dx*ux+dy*uy>=0&&
         Math.abs(dx*uy-dy*ux)<1e-8&&Math.abs(dx*dx+dy*dy-d*d)<1e-10){
        a.x=x;a.y=y;natifs++;
        return true;
      }
    }
    replis++;
    return false;
  };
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
    if(solo)r.segments53=segments();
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
      natifs=replis=0;
      projets=solo&&req.deplacements53?.jour===S.day?req.deplacements53.positions:null;
      const marche=S.armies.filter(a=>chefs.includes(a.id)&&a.legs.length);
      for(let i=0;i<req.n&&!S.cur&&!S.over&&!NAVQ.length;i++){
        S.paused=false;
        pas=i;
        try{tick(1/64)}finally{if(S.cur||S.over)projets=null}
        computeVis();
        if(S.paused||marche.some(a=>!a.legs.length))break;
      }
      S.paused=true;
      projets=null;
    } else throw Error('Commande inconnue');
    const ms=performance.now()-debut;
    const r=etat(false);
    if(solo&&req.type==='pas')Object.assign(r,{natifs53:natifs,replis53:replis});
    return {...r,ms};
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
