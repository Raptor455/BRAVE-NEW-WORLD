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
  const terrain=p=>Math.abs(p[0])<2100 && Math.abs(p[1])<1180;
  const villes=N.filter(n=>!n.col&&terrain(pos(n))&&exKnown(ME(),n.x,n.y));
  const lieux=villes.map(n=>({id:n.id,nom:n.n,p:pos(n),km:[n.x,n.y],pays:ownerN(n.i),
    taille:n.size,port:!!n.port,capitale:sidesList().some(f=>capOf(f)===n.i)}));
  const chefs=['paris','lyon'].map(id=>S.armies.find(a=>a.at===NI[id]&&!a.g&&!a.ship&&a.side===ME()).id);
  const force=a=>Math.round(a.units.reduce((n,u)=>n+u.men,0));
  const origineEtat=JSON.stringify(S);
  let masques=new Set();
  // La caméra reste réactive pendant la préparation d'un secteur absent de l'atlas.
  // Le rendu d'appoint ne s'active que sur demande de la liaison.
  let secteur=null;
  const image=imageCarte;
  function demander(req){
    if(!Number.isFinite(req.x)||!Number.isFinite(req.y)||!Number.isFinite(req.zoom)||
       !terrain([req.x,req.y])||req.zoom<.7||req.zoom>64)throw Error('Secteur hors carte');
    const [x,y]=laeaF(lon+req.x/NORD_X,lat-req.y/NORD_Y);
    centerOn(x,y,req.zoom);
    reveillerCarte();
    secteur={p:[req.x,req.y],s:req.zoom,debut:performance.now()};
    return {schema:1,calcul:true};
  }
  window.passerEnGodot=()=>{
    drawDynamic=()=>{};dessinerNomsVilles=()=>{};nomsVillages=()=>{};
    horizon20.pluie=()=>{};nomsLointains=()=>{};echelles1607.capitales=()=>{};
    echelles1607.noms=()=>{};
    imageCarte=function(...args){
      if(!secteur||secteur.jpg||secteur.erreur)return;
      const c=cameraCarte,t=performance.now();
      if(c.erreurs||c.secours||t-secteur.debut>12000){secteur.erreur=true;return}
      image(...args);
      if(c.rapide||c.incomplete||c.fondu||c.lot||c.raccord||c.voileFin||MD_DIRTY.length)
        secteur.pret=0;
      else if(!secteur.pret)secteur.pret=t;
      else if(t-secteur.pret>320&&t-secteur.debut>600){
        draw();
        secteur.jpg=cv.toDataURL('image/jpeg',.93).split(',')[1];
      }
    };
  };
  const trajet=legs=>legs.map(pos);
  const date=j=>{const c=cal(Math.floor(j));return (c.dm===1?'1er':c.dm)+' '+MONTHS[c.mo]+' '+c.year};
  const orage=()=>({x:origine.x,y:origine.y,id:1607,r:60,vx:0,vy:0,a:0,t:3});
  function etat(complet) {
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
      if(moi)Object.assign(u,{route:trajet(a.legs),vers:N[a.target]?.id||'',lieu:N[a.at]?.id||'',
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
    const r={schema:1,jour:S.day,date:date(S.day),or:S.gold[ME()],unites,vision,
      meteo:S.nav.storms.filter(o=>terrain(pos(o))).map(o=>({p:pos(o),r:o.r})),
      commission:S.libres?.marches.find(j=>j.pays===ME())||null,
      arret:!!(S.cur||S.over||S.day>=40)};
    if(complet)Object.assign(r,{pays:ME(),scenario:S.bnw,lieux,chefs,heure:9,
      secondesParJour:DAY_S,projection:{lon,lat,x:NORD_X,y:NORD_Y},
      compagnies:S.libres||null,contrat:S.compagnie?.contrat||null});
    return r;
  }
  function commande(req){
    const debut=performance.now();
    if(req.schema!==1)throw Error('Format de commande inconnu');
    if(req.type==='secteur')return demander(req);
    if(req.type==='sonde'){
      if(secteur&&!secteur.jpg&&!secteur.erreur)return {schema:1,calcul:true};
      const sol=secteur;
      secteur=null;
      return {schema:1,sol};
    }
    if(req.type==='sauver'){
      // Uniquement le stockage éphémère de cette page de test.
      save();
      const partie=load();
      if(!partie||partie.day!==S.day)throw Error('Sauvegarde de test impossible');
      return {schema:1,partie:JSON.stringify(partie)};
    }
    if(['init','reprise','charger'].includes(req.type)){
      secteur=null;
      if(req.type!=='init'){
        const partie=JSON.parse(req.type==='charger'?req.partie:origineEtat);
        if(partie?.bnw!==1607||!partie.monde||!Array.isArray(partie.hum)||!partie.hum.includes('fra')||
          !Array.isArray(partie.armies)||partie.cur||!Number.isFinite(partie.day)||
          !chefs.every(id=>partie.armies.some(a=>a.id===id&&a.side==='fra')))
          return {schema:1,refus:'Point de reprise incompatible'};
        S=partie;fixOldSave();afterLoad();S.paused=true;computeVis();
      }
      masques.clear();
      return etat(true);
    }
    if(S.cur||S.over||S.day>=40)return etat(false);
    if(req.type==='marche'||req.type==='signer'){
      const b=S.armies.find(a=>a.id===req.id);
      if(!b||!chefs.includes(b.id)||!isMine(b))return {schema:1,refus:'Général indisponible'};
      if(!S.libres){libres.demarrer();computeVis()}
      if(req.type==='signer'){
        const a=S.armies.find(a=>a.id===req.bande&&a.bande);
        if(!a||!libres.signer(a,b,30,'fixe'))return {schema:1,refus:'Commission indisponible'};
      }
      const offres=S.armies.filter(a=>a.bande&&!a.dead&&!libres.emploi(a)&&
        libres.generaux(a).includes(b)).map(a=>{
          const devis=carriere3.termes(a,b,30,libres.prix(a,30),'fixe');
          return {nom:a.name,id:a.id,hommes:force(a),lieu:N[a.at]?.n||'En route',
            cout:devis.prime,km:Math.round(Math.hypot(a.x-b.x,a.y-b.y))};
        }).sort((a,b)=>a.km-b.km);
      return {...etat(false),offres};
    }
    if(req.type==='ordre'||req.type==='apercu'){
      const a=S.armies.find(u=>u.id===req.id), b=villes.find(n=>n.id===req.vers);
      const refus=motif=>({schema:1,refus:motif});
      if(!a||!chefs.includes(a.id)||a.dead||a.ship||!isMine(a))return refus('Commandement indisponible');
      if(!b||ownerN(b.i)!==ME())return refus('Choisissez une ville française du secteur.');
      if(a.at===b.i&&!a.legs.length)return refus('Cette armée est déjà sur place.');
      const chemin=plan(a,b.x,b.y,b.i);
      if(!chemin||!chemin.legs.length)return refus('Aucun passage ouvert.');
      const prevu={id:a.id,vers:b.id,route:trajet(chemin.legs),jours:chemin.days,
        arrivee:date(S.day+chemin.days),jour:S.day};
      if(req.type==='apercu')return {schema:1,prevu};
      if(!order(a,b.x,b.y,b.i))return refus('La route a été fermée.');
      return {...etat(false),ordre:prevu,ms:performance.now()-debut};
    }
    if(req.type==='pluie'){
      S.nav.storms=S.nav.storms.filter(o=>o.id!==1607);
      if(req.active)S.nav.storms.push(orage());
    } else if(req.type==='pas'){
      if(!Number.isInteger(req.n)||req.n<1||req.n>64)throw Error('Pas invalide');
      const marche=S.armies.filter(a=>chefs.includes(a.id)&&a.legs.length);
      for(let i=0;i<req.n&&!S.cur&&!S.over&&S.day<40;i++){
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
  return req=>page.evaluate(r=>window.commande31(r),{schema:1,...req});
}
module.exports={connecter};
