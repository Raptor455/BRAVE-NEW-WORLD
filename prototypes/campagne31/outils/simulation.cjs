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
  // La projection nord conserve les kilomètres de la campagne mondiale.
  const terrain=p=>p[0]>-12350&&p[0]<3900&&p[1]>-3600&&p[1]<11950;
  let villes=[],lieux=[],exploration=null,totalLieux=-1,dernierVoile=-1,precedent='';
  function decouvrir(r,complet){
    const jour=Math.floor(S.day);
    if(!complet&&jour===dernierVoile&&totalLieux===N.length)return;
    dernierVoile=jour;
    const g=exGet(ME());
    const change=complet||exploration!==g||CO_EX[ME()]?.dirty||precedent!==S.colo.ex[ME()];
    if(!change&&totalLieux===N.length)return;
    const avant=lieux.map(n=>n.id).join('/');
    totalLieux=N.length;
    villes=N.filter(n=>!n.col&&terrain(pos(n))&&exKnown(ME(),n.x,n.y));
    lieux=villes.map(n=>({id:n.id,i:n.i,nom:n.n,region:n.reg||'',p:pos(n),km:[n.x,n.y],pays:ownerN(n.i),
      taille:n.size,port:!!n.port,capitale:sidesList().some(f=>capOf(f)===n.i)}));
    if(!complet&&avant!==lieux.map(n=>n.id).join('/'))r.decouvertes=lieux;
    if(change){
      const t=document.createElement('canvas');t.width=exW();t.height=exH();
      const ctx=t.getContext('2d'),im=ctx.createImageData(t.width,t.height);
      for(let i=0;i<g.length;i++)if(g[i])im.data[4*i+3]=255;
      ctx.putImageData(im,0,0);
      r.voile=t.toDataURL().split(',')[1];
      exploration=g;
      coExPack();precedent=S.colo.ex[ME()];
    }
  }
  let chefs=[];
  const reclasser=()=>chefs=S.armies.filter(a=>!a.g&&!a.dead&&!a.ship&&!a.bande&&a.side===ME()&&terrain(pos(a)))
    .map(a=>a.id).sort((a,b)=>a-b);
  reclasser();
  const force=a=>Math.round(a.units.reduce((n,u)=>n+u.men,0));
  let origineEtat=JSON.stringify(S);
  let masques=new Set();
  // La simulation ne fabrique plus d'images de terrain à la demande.
  let godot=false,solo=false;
  window.passerEnGodot=(natif=false,local=false)=>{
    godot=natif;solo=natif&&local;window.bnwNatif55=natif;window.solo130=solo;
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
  const pilote190=()=>solo&&!S.compagnie&&ME()!=='franc'&&S.hum.length===1;
  let bilan190=false,instantane210=null;
  function etat(complet) {
    reclasser();
    if(complet||Math.floor(S.day)!==dernierJour)window.relever170?.();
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
    decouvrir(r,complet);
    r.suivi=window.suivi64?.()||{};
    if(qcOn()&&window.quebec79)r.guide=window.quebec79();
    if(complet)Object.assign(r,{nation:sideName(ME()),difficulte:S.diff,quebec:qcOn(),capitaine:!!S.compagnie,pays:ME(),scenario:S.bnw,lieux,chefs,heure:9,
      secondesParJour:DAY_S,projection:{lon,lat,x:NORD_X,y:NORD_Y},
      compagnies:S.libres||null,contrat:S.compagnie?.contrat||null});
    // Les hameaux et cargaisons signalés appartiennent au joueur courant.
    // Relever aussi les décisions signées à la même date, sans attendre le tick.
    r.postes=etList().filter(v=>etOwner(v)===ME()).map(v=>({
      nom:v.n,p:pos(v),km:[v.x,v.y],population:Math.round(v.pop),alerte:!!(v.famine||etWar(v))
    }));
    r.chariots=(S.conv||[]).filter(c=>c.side===ME()&&c.food>0).map(c=>({
      p:pos(c),rations:Math.round(c.food),origine:N[c.from]?.n||''
    }));
    r.affretements=(S.com?.cv||[]).filter(c=>c.side===ME()&&c.charte).map(c=>({
      id:c.id,nom:c.bn,p:pos(c),km:[c.x,c.y],avancement:Math.round(100*c.t/c.km),
      destination:c.b,escorte:!!c.esc,attente:c.attente!=null
    }));
    if(complet||Math.floor(S.day)!==dernierJour){
      dernierJour=Math.floor(S.day);
      if(solo&&ME()!=='franc'){
        const f=ME();
        r.essor120=Object.fromEntries(villes.filter(n=>ownerN(n.i)===f).map(n=>[n.id,{
          population:conseil30.local(n,f)?.pop||0,
          ordre:Math.round(S.ord?.[n.id]??ordTarget(n)),
          commerce:!!S.intendance113?.[f]?.local[n.id]?.commerce,
          chantier:!!S.marches22?.chantiers?.[n.id]
        }]));
      }
      const liste=N.map(n=>ownerN(n.i)), cle=liste.join('/');
      if(complet||cle!==souverainetes){
        souverainetes=cle;
        r.proprietaires=liste;
      }
    }
    // Le conseil peut ordonner des travaux même à l'arrêt de l'horloge.
    // Seules les villes connues appartenant à la couronne sont transmises.
    r.travauxVilles=Object.entries(S.marches22?.chantiers||{}).flatMap(([id,a])=>{
      const n=N[NI[id]];
      if(!n||n.col||ownerN(n.i)!==ME()||!terrain(pos(n))||!exKnown(ME(),n.x,n.y))return [];
      return [{id,genre:a.g,nom:marches22.travaux[a.g],fin:a.fin}];
    });
    if(solo){
      r.segments53=segments();
      r.alerte130=window.alerte130?.()||'';
    }
    if(pilote190())r.missions200=window.missions200.etat();
    if(pilote190()&&(complet||bilan190)){
      r.europe240=window.europe240.etat();
      r.controle190=instantane210||window.controle190.etat();
      instantane210=null;
      bilan190=false;
    }
    window.flottes40(r,proj,terrain);
    if(window.colonnes35)window.colonnes35(r,complet);
    return r;
  }
  function commande(req){
    instantane210=null;
    const debut=performance.now();
    if(req.schema!==1)throw Error('Format de commande inconnu');
    if(req.type==='depart'){
      const depart=window.depart79(req);
      if(depart.refus)return {schema:1,refus:depart.refus};
      if(depart.creation)return {schema:1,depart};
      origineEtat=JSON.stringify(S);
      masques.clear();
      return {...etat(true),depart};
    }
    if(req.type==='buts'){
      const buts=window.buts64(req);
      return {...etat(false),buts};
    }
    if(req.type==='guide'){
      const guide=window.quebec79(req);
      return {...etat(false),guide};
    }
    if(req.type==='registres'){
      const page=window.registres100(req);
      if(page.fin||page.nouvelle){
        S.paused=true;computeVis();dernierJour=dernierVoile=-1;
        if(page.nouvelle){
          origineEtat=JSON.stringify(S);
          masques.clear();
        }
        return {...etat(!!page.nouvelle),registres:page};
      }
      return {schema:1,registres:page};
    }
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
        if(partie?.bnw!==1607||!partie.monde||!Array.isArray(partie.hum)||partie.hum.length!==1||!['fra','ang','esp','hol','por','franc'].includes(partie.hum[0])||
          !Array.isArray(partie.armies)||partie.cur||!Number.isFinite(partie.day)||
          !partie.armies.some(a=>a.side===partie.hum[0])||!!partie.compagnie!==(partie.hum[0]==='franc'))
          return {schema:1,refus:'Point de reprise incompatible'};
        S=partie;MY=partie.hum[0];CO_EX={};CO_VEIL=null;fixOldSave();afterLoad();S.paused=true;computeVis();
      }
      masques.clear();
      return etat(true);
    }
    if(req.type==='retourCombat'){masques.clear();dernierJour=-1;return etat(false)}
    if(S.cur||S.over||NAVQ.length)return etat(false);
    if(req.type==='mission200'){
      if(!pilote190())return {schema:1,refus:'Mission réservée aux couronnes en solo.'};
      const resultat=window.missions200.action(req,chefs);
      if(resultat.refus)return {schema:1,...resultat};
      return {...etat(false),...resultat};
    }
    if(req.type==='europe240'||req.type==='exercice240'){
      if(!pilote190()||(req.type==='exercice240'&&!window.exercice240))
        return {schema:1,refus:'Atlas réservé aux couronnes en solo.'};
      const message190=req.type==='exercice240'?(window.exercice240(),'Tamise · Kingston occupée'):window.europe240.action(req);
      bilan190=true;
      return {...etat(false),message190};
    }
    if(req.type==='exercice220'&&pilote190()&&window.exercice220){
      window.exercice220();
      bilan190=true;
      return {...etat(false),message190:'Valognes occupée · le Cotentin est coupé'};
    }
    if(req.type==='controle190'||req.type==='exercice190'){
      if(!pilote190()||(req.type==='exercice190'&&!window.exercice190))
        return {schema:1,refus:'Commande territoriale indisponible.'};
      const message190=req.type==='exercice190'?(window.exercice190(),'Exercice en Normandie'):window.controle190.action(req);
      bilan190=true;
      return {...etat(false),message190};
    }
    if(req.type==='couronnes120'){
      if(!solo||ME()==='franc'||S.hum.length!==1||!Number.isInteger(req.volet)||req.volet<111||req.volet>118)
        return {schema:1,refus:'Conseil réservé aux couronnes en solo.'};
      const dossier=req.commandement&&req.volet===116?window.commandement150(req):window.conseil120(req);
      if(req.action&&[112,113,114].includes(req.volet))dernierJour=-1;
      return {...etat(false),dossier};
    }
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
        const jour=Math.floor(S.day);
        try{tick(1/64)}finally{if(S.cur||S.over)projets=null}
        if(pilote190()&&Math.floor(S.day)>jour){
          window.controle190.jour();
          window.europe240.jour();
          if(!S.cur&&!S.over&&!NAVQ.length){
            instantane210=window.controle190.etat();
            window.missions200.jour(instantane210);
          }
          bilan190=true;
        }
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
  await ev(require('./controle190.cjs').source());
  await ev(require('./europe240.cjs').source());
  await ev('('+require('./missions200.cjs').installer+')()');
  await ev('('+installer+')()');
  await ev('('+require('./itineraires.cjs').installer+')()');
  await ev('('+require('./armees.cjs').installerArmees+')()');
  await ev('('+require('./marine.cjs').installerMarine+')()');
  await ev('('+require('./conseil.cjs').installer+')()');
  for(const m of [require('./intendance113.cjs'),require('./expeditions116.cjs'),require('./couronnes120.cjs'),require('./strategie130.cjs'),require('./commandement150.cjs')])
    await ev('('+m.installer+')()');
  for(const m of [require('./buts.cjs'),require('./depart.cjs'),require('./registres.cjs')])
    await ev('('+m.installer+')()');
  const executer=require('./registres.cjs').relier(page,req=>page.evaluate(r=>window.commande31(r),{schema:1,...req}));
  return require('./bataille.cjs').brancher({ev,page},executer);
}
module.exports={connecter};
