'use strict';
// Sérialisée dans la fermeture de la campagne, comme installer() dans simulation.cjs.
// Les règles de formation, l'argent et les contrats restent dans le moteur 1607.
function installerArmees(){
  const refus=refus=>({schema:1,refus});
  const png=c=>c.toDataURL('image/png').split(',')[1];
  function toile(w,h){
    const c=document.createElement('canvas');c.width=w;c.height=h;
    return c;
  }
  // Planches de figurines originales de src/commun/figurines-1607.part.
  // Le moteur Godot garde ces textures, positionne et anime les files sur la route.
  function planche(t,d,couleur,revue=false){
    const k=UT[t].k,cav=k==='cav'||k==='lcav',art=k==='art';
    // Les corps de base gardent la définition native du dessin 1607.
    const simple=!revue&&!d&&(k==='inf'||k==='skirm');
    const nb=revue&&!art?(cav?3:5):1,taille=revue||simple?160:96;
    const poses=art?1:revue?8:cav?16:8;
    const c=toile(taille*poses,taille*nb),g=c.getContext('2d');
    for(let i=0;i<nb;i++){
      const poste=art?'':revue?(cav?(i===1?'officier':''):['rang','officier','enseigne','tambour','fifre'][i]):d&&!cav?'rang':'';
      for(let j=0;j<poses;j++){
        const pose=revue?(cav?-1:0):j;
        const im=miniature1607(t,couleur,k,pose,(i*7+1)%(cav?4:6),0,poste,false,j,d);
        const largeur=simple?taille*1.08:taille;
        g.drawImage(im,j*taille+(taille-largeur)/2,i*taille,largeur,taille);
      }
    }
    return {k,nb,taille,poses,png:png(c),drapeau:d?png(pavillon1607(d)):''};
  }
  const envoye=new Set();
  window.colonnes35=(r,complet)=>{
    if(complet){envoye.clear();derniereTenue=''}
    const groupes=new Map(S.armies.map(a=>[a.id,a]));
    for(const u of r.unites){
      if(!u.commandable)continue;
      const a=groupes.get(u.id);
      let troupes=a.units.slice().sort((x,y)=>MARCH[UT[x.t].k]-MARCH[UT[y.t].k]);
      if(a.sub?.length){
        const corps=corpsOf(a);
        const ordre=colOrder(a).flatMap(i=>corps.find(c=>c.k===i)?.u||[]);
        if(ordre.length===troupes.length)troupes=ordre.map(i=>a.units[i]);
      }
      // L’arrondi cumulé garde le total de la colonne après l’usure.
      let cumul=0;
      u.effectifs=troupes.map(x=>{
        const avant=Math.round(cumul);
        cumul+=x.men;
        return Math.round(cumul)-avant;
      });
      u.rangs=troupes.map(x=>{
        const origine=desOf(x.d);
        const d=origine&&origine.base===x.t&&wsPS(x.t)?tenueCarte1607(origine):null;
        const cle=[a.side,x.t,d?.id||0].join('/');
        if(!envoye.has(cle)){
          (r.miniatures??={})[cle]={...planche(x.t,d,rgb(FAC[a.side].c,1)),
            nom:uName(x),plein:UT[x.t].men,vitesse:uKm(x),corps:UT[x.t].n};
          envoye.add(cle);
        }
        return cle;
      });
    }
    r.levees=Object.entries(S.q).filter(([,q])=>q.side===ME()).map(([ville,q])=>({
      ville,nom:uName(q),jours:q.d
    }));
  };

  const aMoi=d=>d&&!d.del&&d.side===ME()&&wsPool().includes(d.base);
  function depots(d){
    hubInit();resInit();
    const cout=resCost(d.base),stats=dStats(d);
    return N.filter(n=>!n.col&&n.size>=1&&ownerN(n.i)===ME()&&recPool(ME(),n).includes(d.base)).map(n=>{
      const q=S.q[n.id],reserve=Math.floor(popAvail(ME(),n.i,true));
      const motif=q?uName(q)+' en formation, encore '+q.d+' j':
        n.size<2&&(d.train==='vet'||popBigOnly(d.base,null))?'Ville requise':
        reserve<stats.men*.5?'Réserve insuffisante':
        S.gold[ME()]<stats.cost?'Trésor insuffisant':resWhy(n.i,ME(),cout);
      return {id:n.id,nom:n.n,reserve,motif:motif||''};
    });
  }
  function atelier(req,etat){
    const nation=ME();
    if(!Object.hasOwn(WS_SERIES,nation)||S.compagnie)return refus('Cet atelier est réservé aux armées d’une Couronne.');
    const pool=wsPool().filter(wsPS);
    if(S.bnw!==1607||!pool.length)return refus('Aucun corps disponible pour cette nation.');
    let d,avis='';
    if(req.type==='lever'){
      const n=N[NI[req.ville]],m=desOf(req.modele);
      if(!aMoi(m)||!n||n.col||ownerN(n.i)!==ME()||n.size<1||!recPool(ME(),n).includes(m.base))
        return refus('Cette ville ne peut pas lever ce modèle.');
      if(S.q[n.id])return refus('Une levée est déjà en cours dans cette ville.');
      // Même bouton que la référence, y compris les surcharges de bindTown
      // du jeu (réserves de population, ressources et prix).
      const ancien=sel;
      try{
        sel={n:n.i};renderSide();
        const b=Array.from($('side').querySelectorAll('[data-recd]')).find(x=>+x.dataset.n===n.i&&+x.dataset.recd===m.id);
        if(!b||b.disabled)return refus(b?.title||'Recrutement impossible avec les moyens disponibles.');
        b.click();
      }finally{sel=ancien;renderSide()}
      if(S.q[n.id]?.ds!==m.id)return refus('Levée refusée par le Conseil.');
      d=wsPSDesign(m.base,m);
      avis=n.n+'  ·  '+m.name+' en formation pour '+S.q[n.id].d+' jours.';
    }else{
      const source=req.brouillon??(S.designs||[]).filter(aMoi).at(-1)??wsSerie(nation,0);
      if(!pool.includes(source.base))return refus('Ce corps ne peut être levé ici.');
      if(source.id!=null&&!aMoi(desOf(source.id)))return refus('Ce modèle est indisponible.');
      const name=String(source.name??'').replace(/[\x00-\x1f<>]/g,'').slice(0,32);
      d=wsPSDesign(source.base,{...source,side:ME(),name});
      if(req.type==='modele'){
        if(req.supprimer&&!d.id)return refus('Modèle introuvable.');
        // Les créations, retraits et remplacements sont ceux de renderPSWorkshop.
        // Les troupes déjà formées et les files en cours gardent leur modèle.
        S.designs??=[];
        wsD=d;wsOnglet='modele';wsParade=false;
        try{
          renderWorkshop();
          $(req.supprimer?'wDel':'wSave').click();
          avis=$('wMsg').textContent;
          d=wsD;
        }finally{closeModal()}
      }
    }
    const pays=Object.hasOwn(WS_SERIES,req.pays)?req.pays:nation;
    const patrons=WS_SERIES[pays].map((_,i)=>{
      const m=wsSerie(pays,i);
      const adapter=!pool.includes(m.base);
      if(adapter)m.base=d.base;
      const c=toile(128,64);
      c.getContext('2d').drawImage(pavillon1607(m),0,0,128,64);
      return {d:m,nom:UT[m.base].n,adapter,drapeau:png(c)};
    });
    const a={
      avis,pays,patrons,brouillon:d,stats:dStats(d),besoin:resTxt(resCost(d.base))||'',
      depots:depots(d),modeles:(S.designs||[]).filter(aMoi).map(x=>wsPSDesign(x.base,x)),
      livrees:WS_LIVREES.map(([nom],i)=>({nom,teintes:wsLivree(i)})),
      choix:{
        base:Object.fromEntries(pool.map(t=>[t,UT[t].n])),
        train:Object.fromEntries(Object.entries(WS_DRILL).map(([k,v])=>[k,v[0]])),
        coupe:WS_COUPE,coiffe:WS_CHEFS,bottes:WS_BOTTES,plume:WS_PLUMES,
        chef:WS_CHEFS,bottesChef:WS_BOTTES,panache:WS_PLUMES,
        robe:{mix:'Variée',bai:'Bai',noir:'Noir',gris:'Gris',alezan:'Alezan'},
        selle:{simple:'Simple',brode:'Brodé',frange:'À franges'},
        pattern:WS_MOTIFS,embleme:WS_ARMES,
        place:{centre:'Centre',canton:'Canton',trio:'Deux et un',paire:'Paire',quatre:'Quatre coins'},
        pays:Object.fromEntries(Object.keys(WS_SERIES).map(k=>[k,PS_ARMEE[k].n]))
      }
    };
    // Ne retransmettre la planche que si une pièce de la tenue a changé.
    const cle=JSON.stringify(d);
    if(req.defile){
      const c=toile(1540,780);
      wsRevue(c,d,true,0);a.defile=png(c);
    }
    if(!req.memeTenue||cle!==derniereTenue){
      a.figurines=planche(d.base,d,d.veste,true);
      derniereTenue=cle;
    }
    return {...etat(false),atelier:a};
  }
  let derniereTenue='';
  window.armees35=(req,etat,chefs,proj)=>{
    if(S.cur||S.over||S.bnw!==1607)return refus('Indisponible pendant une bataille ou après la campagne.');
    if(['atelier','modele','lever'].includes(req.type))return atelier(req,etat);
    if(!libres.monde())return refus('Cette campagne ne permet pas ces commissions.');
    const b=S.armies.find(a=>a.id===req.id);
    if(!b||!chefs.includes(b.id)||!isMine(b)||b.dead)return refus('Général indisponible.');
    if(req.type==='marche'&&!S.libres){libres.demarrer();computeVis()}
    if(!S.libres)return refus('Consultez d’abord le marché des compagnies.');
    if(req.type==='signer'){
      const a=S.armies.find(a=>a.id===req.bande&&a.bande);
      const duree=req.duree??30;
      if(!a||![30,90].includes(duree)||!libres.signer(a,b,duree,'fixe'))return refus('Commission indisponible.');
    }
    if(req.type==='rompre'){
      const j=S.libres.marches.find(x=>x.pays===ME()&&x.id===req.bande);
      if(!j)return refus('La commission a déjà pris fin.');
      libres.fin(j,false,'Contrat rompu.');
    }
    const distance=(a,g)=>Math.hypot(a.x-g.x,a.y-g.y);
    const position=a=>proj(a.x,a.y);
    const offres=S.armies.filter(a=>a.bande&&!a.dead&&!libres.emploi(a)&&libres.generaux(a).includes(b)).map(a=>{
      const devis=d=>carriere3.termes(a,b,d,libres.prix(a,d),'fixe').prime;
      return {nom:a.name,id:a.id,hommes:cf1607.hommes(a),lieu:where(a),p:position(a),
        cout:devis(30),cout90:devis(90),km:Math.round(distance(a,b)),couleur:FAC[a.side].c};
    }).sort((a,b)=>a.km-b.km);
    const r=etat(false);
    const j=r.commission;
    if(j){
      const a=S.armies.find(x=>x.id===j.id),g=S.armies.find(x=>x.id===j.general);
      if(a&&g)r.service={p:position(a),chef:g.name,km:distance(a,g),hommes:cf1607.hommes(a),
        lieu:where(a),paie:cf1607.date(Math.floor(S.day)+15-(Math.floor(S.day)-j.debut)%15)};
    }
    return {...r,offres,bulletin:S.libres.bulletin.slice(0,6).map(x=>({date:cf1607.date(x.jour),msg:x.msg}))};
  };
}
module.exports={installerArmees};
