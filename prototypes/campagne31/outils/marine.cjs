'use strict';
// Pont des flottes du jeu. Aucune seconde horloge, aucune copie des comptes.
// Les coordonnées des commandes sont celles de la vue nord centrée sur Paris.
function installerMarine(){
  const refus=refus=>({schema:1,refus});
  const [lon,lat]=laeaI(N[NI.paris].x,N[NI.paris].y);
  const position=p=>laeaF(lon+p[0]/NORD_X,lat-p[1]/NORD_Y);
  const escales=n=>n&&!n.col&&n.port&&n.anch&&exKnown(ME(),n.x,n.y);
  const mienne=f=>f&&f.side===ME()&&shipsN(f)>0;
  // Garder le nom de sauvegarde et corriger l'élision dans la vue française.
  const nomFlotte=f=>(f.name||'Escadre').replace(/^Convoi de Escadre (du |des |de |d[’'])/,'Convoi $1')
    .replace(/^Convoi de Escadre /,'Convoi de l’escadre ');
  const visible=f=>mienne(f)?2:f.inG?0:visAt(f.x,f.y);
  const cible=f=>!mienne(f)&&!f.inG&&f.at==null&&visible(f)>=1&&hostileSides(ME(),f.side);
  const acces=a=>!a.dead&&!a.g&&!a.ship&&a.side===ME()&&!lgLand(a);
  let secteur;
  // Un détachement ne doit pas supprimer le dernier navire d'une escorte
  // suivie ou rendre un embarquement impossible. La composition et le nombre
  // de navires restent validés par le panneau de flotte du moteur.
  function rapides(f,proj){
    if(!S.nav||f.vig||f.inG||lgBusy(f)||!secteur(proj(f.x+1.5,f.y-1)))return 0;
    const garde=f.cargo.length||S.fleets.some(o=>o.follow===f.id);
    return Math.max(0,Math.min(3,f.ships[SHIP_FAST]||0,shipsN(f)-(garde?1:0)));
  }
  const enVigie=f=>!!(S.nav&&f.vig&&!f.inG&&!lgBusy(f)&&f.task?.k!=='vline');
  window.flottes40=(r,proj,terrain)=>{
    secteur=terrain;
    const p=o=>proj(o.x,o.y);
    const flottes=[];
    for(const f of S.fleets){
      if(!terrain(p(f)))continue;
      const v=visible(f);
      if(v<1)continue;
      const moi=mienne(f);
      const e={id:f.id,p:p(f),moi,nom:v===2?nomFlotte(f):'Voiles inconnues',
        nombre:v===2?shipsN(f):null,hostile:cible(f),pays:v===2?f.side:null};
      if(moi)Object.assign(e,{
        km:[f.x,f.y],port:N[f.at]?.id||'',destination:N[f.dest]?.id||'',
        abri:!!f.inG,flutes:f.ships.flute||0,composition:shipsTxt(f.ships,'  ·  ',false),
        route:f.legs.map(p),mode:f.mode,jours:legsDays(f,f.legs),vitesse:fSpeed(f),
        mission:f.chase?'poursuite':f.task?.k||'',
        vigie:!!f.vig,rapides:rapides(f,proj),portee:FL.vigR,
        ligne:f.vig&&f.task?.k==='vline'?[proj(...f.task.a),proj(...f.task.b)]:[],
        eau:f.water,soute:MONDE&&SG.mv?(f.soute??NAVH.soute):null,
        vivres:f.food??FL.food,zone:ZONES[zoneOf(f.x,f.y)].n,
        capacite:fCap(f),charge:fUsed(f),heures:lgBusy(f)?Math.ceil((f.busy.t1-S.day)*24):0,
        bord:f.cargo.map(id=>S.armies.find(a=>a.id===id)?.name).filter(Boolean),
        disponibles:S.armies.filter(a=>acces(a)&&canBoard(a,f)).map(a=>({id:a.id,nom:a.name,places:armyPlaces(a)})),
        debarquer:!!(f.cargo.length&&!lgBusy(f)&&!f.legs.length&&landingSpot(f)),
        refuge:!!(f.inG||!f.legs.length&&f.at!=null&&ownerN(f.at)===ME()),
        patrouille:warN(f)>0,sillage:f.follow??0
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
    }finally{sel=ancienne?.f&&!S.fleets.includes(ancienne.f)?null:ancienne;renderSide()}
  }
  // Disponibilités du panneau Convoi. Le contrôle décisif reste le bouton
  // d'origine, y compris le suivi automatique installé après une scission.
  function groupe(f,proj){
    const dansZone=o=>mienne(o)&&secteur(proj(o.x,o.y));
    const voisines=S.fleets.filter(o=>o!==f&&o.side===f.side);
    const distance=o=>Math.hypot(o.x-f.x,o.y-f.y);
    const reunion=voisines.filter(o=>!o.legs.length&&distance(o)<6);
    const guides=voisines.filter(o=>o.follow!==f.id&&distance(o)<40).slice(0,3);
    const cycle=o=>{
      const vus=new Set([f.id]);
      while(o){
        if(vus.has(o.id))return true;
        vus.add(o.id);
        o=o.follow==null?null:S.fleets.find(t=>t.id===o.follow);
      }
      return false;
    };
    const transports=cargoN(f);
    const capacite=fCap({ships:Object.fromEntries(shipsOfRole('charge').map(k=>[k,f.ships[k]]))});
    const repos=!lgBusy(f)&&!f.legs.length;
    const motif=!repos?'Attendez la fin des manœuvres et immobilisez l’escadre.':
      !transports||!warN(f)?'Il faut des flûtes et une escorte pour former un convoi.':
      fUsed(f)>capacite?'Débarquez des troupes avant de détacher les flûtes.':
      !secteur(proj(f.x+1,f.y))?'Rapprochez-vous du centre du secteur.':'';
    const source=supplyOf(f);
    return {id:f.id,transports,motif,
      reunion:repos&&reunion.every(o=>!lgBusy(o)&&dansZone(o))?reunion.map(o=>o.id):[],
      guides:f.follow==null?guides.filter(o=>dansZone(o)&&!cycle(o)).map(o=>o.id):[],
      stock:!warN(f)&&transports&&!f.cargo.length?f.stock??0:null,
      source:source?.stock>0?source.id:0};
  }
  function organiser(f,req,etat,proj){
    const g=groupe(f,proj);
    if(req.ordre==='escadres')return {...etat(false),groupe:g};
    if(req.ordre==='separer'&&(g.motif||g.transports!==req.nombre))
      return refus(g.motif||'Le nombre de flûtes a changé.');
    if(req.ordre==='reunir'&&(!g.reunion.length||!Array.isArray(req.voisines)||
      req.voisines.length!==g.reunion.length||!g.reunion.every(id=>req.voisines.includes(id))))
      return refus('Les escadres au mouillage ont changé. Vérifiez la liste avant de les réunir.');
    if(req.ordre==='rallier'&&!g.guides.includes(req.guide))
      return refus('Cette escadre ne peut pas être suivie.');
    const bouton={separer:'#fSplit',reunir:'#fMerge',detacher:'#lgUn',rallier:'[data-lgf="'+req.guide+'"]'};
    const cible=panneau({f},el=>{
      const b=el.querySelector(bouton[req.ordre]);
      if(!b||b.disabled)return null;
      b.click();
      return req.ordre==='separer'?sel.f:f;
    });
    if(!cible||!mienne(cible))return refus('Manœuvre impossible pour cette escadre.');
    if(req.ordre==='separer'||req.ordre==='reunir'){
      // fSplit et fMerge déplacent les listes cargo. Raccorder immédiatement
      // le pointeur inverse des armées avant toute sauvegarde de campagne.
      for(const a of S.armies)if(cible.cargo.includes(a.id)){
        a.ship=cible.id;a.x=cible.x;a.y=cible.y;
      }
      if(req.ordre==='reunir'){
        for(const o of S.fleets)if(g.reunion.includes(o.follow))o.follow=null;
      }
    }
    computeVis();
    const avisMer={separer:'Convoi détaché   ·   Flotte de tête   ·   '+nomFlotte(f),
      reunir:'Escadres réunies. '+shipsN(cible)+' navires sous le même commandement.',
      rallier:'Les deux escadres sont liées.',detacher:'L’escadre navigue désormais seule.'}[req.ordre];
    return {...etat(false),groupe:groupe(cible,proj),avisMer};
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
  function vigie(f,req,etat,proj){
    const n=req.nombre;
    if(!Number.isInteger(n)||n<1||n>rapides(f,proj))
      return refus("Nombre de navires indisponible pour cette vigie.");
    const vig=panneau({f},el=>{
      const b=el.querySelector('#flVig'),liste=el.querySelector('#flVn');
      if(!b||b.disabled||!liste)return null;
      liste.value=String(n);
      if(+liste.value!==n)return null;
      b.click();
      return sel?.f;
    });
    if(!vig?.vig||vig===f||!mienne(vig))return refus("Aucune vigie n’a pu être détachée.");
    computeVis();
    return {...etat(false),vigie:vig.id,avisMer:nomFlotte(vig)+'  ·  Portée de veille de '+FL.vigR+' km.'};
  }
  function finLigne(f,etat){
    // Le bouton Halte seul n'annule pas le trajet de retour du lendemain.
    const ok=panneau({f},el=>{
      const b=el.querySelector('#flLine'),halte=el.querySelector('#fHalt');
      if(!b||b.disabled||f.legs.length&&(!halte||halte.disabled))return false;
      b.click();
      if(f.legs.length)el.querySelector('#fHalt').click();
      return true;
    });
    if(!ok)return refus("Arrêt de la ligne indisponible.");
    computeVis();
    return {...etat(false),avisMer:"Ligne interrompue. La vigie reste sur place."};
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
      if(f)return {f,x:f.x,y:f.y,nom:visible(f)===2?nomFlotte(f):'Voiles inconnues'};
    }else if(Array.isArray(req.p)&&req.p.length===2&&req.p.every(Number.isFinite)&&secteur(req.p)){
      const [x,y]=position(req.p);
      return {x,y,nom:'Point en mer'};
    }
    return null;
  }
  // N'évaluer que les ports de la Couronne déjà découverts dans
  // le secteur jouable. Calcul à mode constant, sans exécuter d'ordre.
  function livreDesPorts(f,etat,proj){
    const ports=[];
    for(const n of N){
      if(!escales(n)||n.i===f.at||ownerN(n.i)!==ME()||!secteur(proj(n.x,n.y)))continue;
      const p={id:n.id,nom:n.n};
      for(const mode of ['cote','large']){
        const essai={...f,mode};
        const route=fleetLegsTo(essai,n.anch[0],n.anch[1]);
        p[mode]=route?.length?bilanTrajet(essai,route):null;
      }
      if(p.cote||p.large)ports.push(p);
    }
    const duree=p=>p[f.mode]?.jours??Infinity;
    ports.sort((a,b)=>duree(a)-duree(b)||a.id.localeCompare(b.id));
    return {...etat(false),escales:{id:f.id,ports}};
  }
  function bilanTrajet(f,route){
    let km=0,o=f;
    for(const u of route){km+=Math.hypot(u.x-o.x,u.y-o.y);o=u}
    return {km,jours:legsDays(f,route)};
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
      // Les deux extrémités doivent être libres. Un clic sur un marchand
      // ennemi déclencherait une poursuite dans la campagne classique.
      const ligne=enVigie(f)&&!cible.n&&!cible.f&&!cible.b&&
        !merchants().some(m=>m.r.side!==ME()&&hostileSides(ME(),m.r.side)&&visAt(m.x,m.y)===2&&
          Math.hypot(...toScreen(m.x,m.y).map((v,i)=>v-ecran[i]))<12);
      if(req.ordre==='apercu'){
        const voyage={id:f.id,nom:cible.nom,...bilanTrajet(f,route),route:route.map(l=>proj(l.x,l.y)),
          poursuite:!!(cible.f||cible.b),ligne};
        if(f.mode==='large'&&voyage.km>=2000&&cible.n&&MONDE&&SG.mv)
          voyage.saison=traverseeJours([f.x,f.y],[t.x,t.y],S.day,f);
        return {...etat(false),voyage};
      }
      if(req.ligne===true){
        if(!ligne)return refus('Une vigie disponible et un point en mer sont nécessaires.');
        // Activer le même bouton qu'en campagne juste avant le clic droit.
        // Ni le survol, ni un aperçu annulé ne préparent un ordre caché.
        const pret=panneau({f},el=>{
          const b=el.querySelector('#flLine');
          if(!b||b.disabled)return false;
          b.click();return !!f._vlp;
        });
        if(!pret)return refus('La vigie ne peut pas établir de ligne.');
      }
      if(!orderFleet(f,...ecran))return refus('La flotte ne peut pas prendre ce cap.');
      computeVis();
      if(req.ligne===true&&f.task?.k==='vline')
        return {...etat(false),avisMer:'Ligne de vigie établie. La navette reprendra chaque jour après une arrivée.'};
      return {...etat(false),avisMer:nomFlotte(f)+'  ·  '+cible.nom};
    }finally{[pickTown,pickFleet,pickBand,view.s]=avant}
  }
  window.marine40=(req,etat,proj)=>{
    if(!secteur||S.cur||S.over||NAVQ.length||MP.role)return refus('Navigation indisponible.');
    if(['chantier','construire'].includes(req.ordre))return chantier(req,etat,proj);
    const f=S.fleets.find(o=>o.id===req.id&&mienne(o));
    if(!f||!secteur(proj(f.x,f.y)))return refus('Flotte indisponible.');
    if(req.ordre==='vigie')return vigie(f,req,etat,proj);
    if(req.ordre==='halte'&&f.vig&&f.task?.k==='vline')return finLigne(f,etat);
    if(req.ordre==='ports')return livreDesPorts(f,etat,proj);
    if(['apercu','cap'].includes(req.ordre))return trajet(f,req,etat,proj);
    if(['escadres','separer','reunir','rallier','detacher'].includes(req.ordre))return organiser(f,req,etat,proj);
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
