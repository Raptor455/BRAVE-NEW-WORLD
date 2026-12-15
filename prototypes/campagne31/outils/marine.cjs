'use strict';
// Pont des flottes du jeu. Aucune seconde horloge, aucune copie des comptes.
// Les coordonnées des commandes sont celles de la vue nord centrée sur Paris.
function installerMarine(){
  const refus=refus=>({schema:1,refus});
  const [lon,lat]=laeaI(N[NI.paris].x,N[NI.paris].y);
  const position=p=>laeaF(lon+p[0]/NORD_X,lat-p[1]/NORD_Y);
  const escales=n=>n&&!n.col&&n.port&&n.anch&&exKnown(ME(),n.x,n.y);
  const mienne=f=>f&&f.side===ME()&&shipsN(f)>0;
  const visible=f=>mienne(f)?2:f.inG?0:visAt(f.x,f.y);
  const cible=f=>!mienne(f)&&!f.inG&&f.at==null&&visible(f)>=1&&hostileSides(ME(),f.side);
  const acces=a=>!a.dead&&!a.g&&!a.ship&&a.side===ME()&&!lgLand(a);
  let secteur;
  window.flottes40=(r,proj,terrain)=>{
    secteur=terrain;
    const p=o=>proj(o.x,o.y);
    const flottes=[];
    for(const f of S.fleets){
      if(!terrain(p(f)))continue;
      const v=visible(f);
      if(v<1)continue;
      const moi=mienne(f);
      const e={id:f.id,p:p(f),moi,nom:v===2?f.name:'Voiles inconnues',
        nombre:v===2?shipsN(f):null,hostile:cible(f),pays:v===2?f.side:null};
      if(moi)Object.assign(e,{
        km:[f.x,f.y],port:N[f.at]?.id||'',destination:N[f.dest]?.id||'',
        abri:!!f.inG,composition:shipsTxt(f.ships,'  ·  ',false),
        route:f.legs.map(p),mode:f.mode,jours:legsDays(f,f.legs),vitesse:fSpeed(f),
        mission:f.chase?'poursuite':f.task?.k||'',
        eau:f.water,vivres:f.food??FL.food,zone:ZONES[zoneOf(f.x,f.y)].n,
        capacite:fCap(f),charge:fUsed(f),heures:lgBusy(f)?Math.ceil((f.busy.t1-S.day)*24):0,
        bord:f.cargo.map(id=>S.armies.find(a=>a.id===id)?.name).filter(Boolean),
        disponibles:S.armies.filter(a=>acces(a)&&canBoard(a,f)).map(a=>({id:a.id,nom:a.name,places:armyPlaces(a)})),
        debarquer:!!(f.cargo.length&&!lgBusy(f)&&!f.legs.length&&landingSpot(f)),
        refuge:!!(f.inG||!f.legs.length&&f.at!=null&&ownerN(f.at)===ME()),
        patrouille:warN(f)>0
      });
      flottes.push(e);
    }
    for(const b of S.nav?.bands||[]){
      if(!terrain(p(b))||visAt(b.x,b.y)<1)continue;
      flottes.push({id:b.id,p:p(b),moi:false,pirate:true,hostile:true,
        nom:PIRD[b.k]?.n||'Voiles pirates',nombre:null});
    }
    r.flottes=flottes;
    r.chantiers=Object.entries(S.fq||{}).filter(([,q])=>q.side===ME()).map(([ville,q])=>({
      ville,nom:shipsTxt({[q.t]:q.n},', ',false),jours:q.d
    }));
  };
  function panneau(selection,action){
    const ancienne=sel;
    try{
      sel=selection;
      renderSide();
      return action($('side'));
    }finally{sel=ancienne;renderSide()}
  }
  function chantier(req,etat,proj){
    const n=N[NI[req.port]];
    if(!escales(n)||!secteur(proj(n.x,n.y))||ownerN(n.i)!==ME())return refus('Choisissez un port de la Couronne.');
    return panneau({n:n.i},el=>{
      const boutons=Array.from(el.querySelectorAll('[data-ship]')).filter(b=>+b.dataset.n===n.i);
      if(req.ordre==='construire'){
        const b=boutons.find(x=>x.dataset.ship===req.navire);
        if(S.fq[n.id]||!b||b.disabled)return refus('Commande indisponible dans ce port.');
        b.click();
        if(S.fq[n.id]?.t!==req.navire)return refus('Le chantier a refusé la commande.');
        return {...etat(false),avisMer:n.n+'  ·  Construction lancée pour '+S.fq[n.id].d+' jours.'};
      }
      const tarifs=boutons.map(b=>{
        const k=b.dataset.ship,s=SHIP[k];
        return {id:k,nom:BATCH+' '+shipNom(k,BATCH),jours:s.d,cout:s.cost*BATCH,
          besoin:resTxt(RES_SHIP[k]),refus:b.disabled?b.title||'Fonds insuffisants':''};
      });
      return {...etat(false),arsenal:{port:n.id,tarifs}};
    });
  }
  function accesCible(req){
    if(req.port){
      const n=N[NI[req.port]];
      if(escales(n))return {n,x:n.x,y:n.y,nom:n.n};
    }else if(req.pirate!=null){
      const b=S.nav?.bands.find(o=>o.id===req.pirate&&visAt(o.x,o.y)>=1);
      if(b)return {b,x:b.x,y:b.y,nom:PIRD[b.k]?.n||'Flottille pirate'};
    }else if(req.cible!=null){
      const f=S.fleets.find(o=>o.id===req.cible&&cible(o));
      if(f)return {f,x:f.x,y:f.y,nom:visible(f)===2?f.name:'Voiles inconnues'};
    }else if(Array.isArray(req.p)&&req.p.length===2&&req.p.every(Number.isFinite)&&secteur(req.p)){
      const [x,y]=position(req.p);
      return {x,y,nom:'Point en mer'};
    }
    return null;
  }
  function trajet(f,req,etat,proj){
    const cible=accesCible(req);
    if(!cible||!secteur(proj(cible.x,cible.y)))return refus('Destination hors du secteur ou hors de vue.');
    if(cible.n&&f.at===cible.n.i&&!f.legs.length)return refus('La flotte est déjà au port.');
    // Remplacer uniquement la sélection à l'écran, désormais assurée par
    // Godot. L'original garde l'accrochage en mer, le tracé, la sortie du
    // port et la poursuite, y compris les surcharges navales de la campagne.
    const avant=[pickTown,pickFleet,pickBand,view.s];
    try{
      pickTown=()=>cible.n||null;
      pickFleet=()=>cible.f||null;
      pickBand=()=>cible.b||null;
      view.s=64;
      const ecran=toScreen(cible.x,cible.y);
      const t=fleetTarget(...ecran);
      if(!t)return refus('Visez un port ou un point en mer.');
      const route=fleetLegsTo(f,t.x,t.y);
      if(!route?.length)return refus('Aucune route maritime praticable.');
      if(req.ordre==='apercu'){
        let km=0,o=f;
        for(const u of route){km+=Math.hypot(u.x-o.x,u.y-o.y);o=u}
        const voyage={id:f.id,nom:cible.nom,km,jours:legsDays(f,route),route:route.map(l=>proj(l.x,l.y)),
          poursuite:!!(cible.f||cible.b)};
        return {...etat(false),voyage};
      }
      if(!orderFleet(f,...ecran))return refus('La flotte ne peut pas prendre ce cap.');
      computeVis();
      return {...etat(false),avisMer:f.name+'  ·  '+cible.nom};
    }finally{[pickTown,pickFleet,pickBand,view.s]=avant}
  }
  window.marine40=(req,etat,proj)=>{
    if(!secteur||S.cur||S.over||NAVQ.length||MP.role)return refus('Navigation indisponible.');
    if(['chantier','construire'].includes(req.ordre))return chantier(req,etat,proj);
    const f=S.fleets.find(o=>o.id===req.id&&mienne(o));
    if(!f||!secteur(proj(f.x,f.y)))return refus('Flotte indisponible.');
    if(['apercu','cap'].includes(req.ordre))return trajet(f,req,etat,proj);
    if(req.ordre==='embarquer'){
      const a=S.armies.find(o=>o.id===req.general&&acces(o));
      if(!a||!canBoard(a,f)||lgBusy(f))return refus('Embarquement impossible.');
      board(a,f);
    }else{
      const actions={abri:'fGar',cote:'fCote',large:'fLarge',halte:f.chase?'nvStop':'fHalt',patrouille:'fPatrol',
        chasse:'nvHunt',debarquer:'fUnload'};
      if(!Object.hasOwn(actions,req.ordre))return refus('Ordre naval inconnu.');
      if(req.ordre==='debarquer'&&(!f.cargo.length||f.legs.length||!landingSpot(f)||lgBusy(f)))return refus('Débarquement impossible.');
      if(req.ordre==='abri'&&(f.cargo.length||lgBusy(f)))return refus('Débarquez les troupes avant la mise à l’abri.');
      const ok=panneau({f},el=>{
        const b=el.querySelector('#'+actions[req.ordre]);
        if(!b||b.disabled)return false;
        b.click();return true;
      });
      if(!ok)return refus('Ordre indisponible actuellement.');
    }
    computeVis();
    return etat(false);
  };
}
module.exports={installerMarine};
