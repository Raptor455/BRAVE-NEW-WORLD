'use strict';

// Cette fonction rejoint la fermeture du jeu 1607 uniquement dans le profil
// de campagne. Elle réutilise le sélecteur et les opérations de la partie témoin.
function installer(){
  const modes=['couronne','quebec','capitaine'];
  const disponible=()=>!MP.role&&!S.cur&&!NAVQ.length;
  function cliquer(el){
    if(!el||el.disabled)throw Error('Choix indisponible');
    el.click();
  }
  window.depart79=req=>{
    if(!disponible())return {refus:'Le départ est réservé au jeu solo hors bataille.'};
    const mode=req.mode||'couronne';
    const pays=mode==='quebec'?'fra':req.pays;
    const difficulte=mode==='quebec'?'facile':req.difficulte;
    if(!modes.includes(mode)||!BNW_J.includes(pays)||!Object.hasOwn(DIFF,difficulte))
      return {refus:'Puissance ou difficulté indisponible.'};
    const avant=S,ancien=MY,origine=BNW_NEXT,rng=Math.random;
    try{
      openStart();
      cliquer(document.querySelector('#stPeo [data-peo="'+pays+'"]'));
      cliquer(document.querySelector('#stDif [data-dif="'+difficulte+'"]'));
      if(mode==='capitaine'){
        cliquer($('cfStart'));
        if(!$('cfGo')||$('modal').hidden)throw Error('Création interrompue');
        return {mode,pays,difficulte,creation:true};
      }
      // Tirages de création des deux parcours de référence. La suite de la
      // partie conserve les tirages du moteur, y compris après un échec.
      let graine=mode==='quebec'?16080703:16070301;
      Math.random=()=>((graine=(Math.imul(1664525,graine)+1013904223)>>>0)/4294967296);
      try{cliquer($(mode==='quebec'?'qcGo':'stGo'))}finally{Math.random=rng}
      cliquer($('mGo'));
      if(S===avant||S.bnw!==1607||ME()!==pays||S.peo!==pays||S.diff!==difficulte||
        S.day!==(mode==='quebec'?QC_D0:0)||qcOn()!==(mode==='quebec'))
        throw Error('Départ incohérent');
      const centre=mode==='quebec'?'quebec':BNW_P[pays].cap;
      const ville=N[NI[centre]];
      S.paused=true;S.speed=1;
      horizon20.choisir(9);computeVis();
      centerOn(ville.x,ville.y,mode==='quebec'?3:.38);
      return {mode,pays,difficulte,centre,creation:false};
    }catch{
      Math.random=rng;
      BNW_NEXT=origine;MY=ancien;
      if(S!==avant){S=avant;afterLoad();computeVis();save()}
      closeModal();
      return {refus:'Ce départ n’a pas abouti. La campagne précédente est conservée.'};
    }
  };

  // Une étape n'est acquise qu'après constat par le moteur (qcTick).
  // Les actions disponibles sont recalculées à chaque demande. Le joueur
  // indique une intention, jamais un corps, un prix ou un résultat.
  function situation(){
    const t=S.temoin,a=qcChamplain(),v=qcVillages()[0];
    const etape=t.fin?QC_STEPS.length:Math.max(0,t.p??0);
    const guide={etape,fin:!!t.fin,jour:S.day,compagnons:qcHommes(a),chef:a?.id||0,
      habitants:v?Math.round(v.pop):0,nom:v?.n||'',grains:v?Math.floor(v.grain||0):0,
      famine:!!v?.famine,livre:!!t.liv,glaces:!!t.gl,partage:t.inn||0,
      titres:QC_STEPS.map(p=>p.t),actions:[],attente:'',conseil:''};
    const proposer=(id,nom,cout=0)=>guide.actions.push({id,nom,cout});
    if(!a||t.fin||!disponible()||S.over){
      guide.conseil=t.fin?'Le premier hiver est passé. La campagne française continue.':
        !a?'Champlain est indisponible.':'Terminez d’abord la bataille.';
    }else if(t.inn===1){
      guide.conseil='Des familles innues demandent trois unités de grains. Votre réponse influencera leurs relations avec la France.';
      if(qcVillages().some(r=>r.grain>=3))proposer('don','Partager 3 unités');
      proposer('refus','Garder les vivres');
    }else if(etape===0){
      guide.conseil='Retrouvez Champlain et ses vingt-huit compagnons à Québec, au pied du cap aux Diamants.';
      proposer('choisir','Choisir Champlain');
    }else if(etape===1){
      const [x,y]=prj(...QC_BEAUPRE);
      if(a.legs.length){
        guide.conseil='Champlain est en route. Laissez passer le temps jusqu’à son arrivée avant de fonder le poste.';
        guide.attente='Marche en cours';
      }else if(Math.hypot(a.x-x,a.y-y)>2){
        guide.conseil='Gagnez la côte de Beaupré en aval de Québec. Prévoyez '+ET_POSTE.or+' or pour fonder le premier poste.';
        proposer('marcher','Marcher vers Beaupré');
      }else{
        const raison=etFoundWhy(a);
        guide.conseil=raison||'Champlain est arrivé. Le premier poste abritera '+ET_POSTE.pop+' habitants près de Québec.';
        if(!raison)proposer('fonder','Fonder le poste',ET_POSTE.or);
      }
    }else if(etape===2){
      const devis=atlDevis(N[NI.honfleur],N[NI.quebec],'secours',false);
      guide.conseil=devis.erreur||'Affrétez la mission Greniers de Honfleur à Québec. Les vivres doivent arriver avant les glaces de décembre.';
      if(!devis.erreur)proposer('convoi','Affréter le convoi',devis.or);
    }else if(etape===3){
      if(S.trc?.f==='inn'){
        guide.conseil='Contre-proposition des Innus. '+trSummary('inn',S.trc.o).replaceAll(' ; ','. ')+'.';
        proposer('accord','Accepter les clauses',Math.max(0,trCost(S.trc.o)-(S.trc.cost||0)));
      }else if(S.env?.some(e=>e.f==='inn')||S.fac.inn?.cd>0){
        guide.conseil='Laissez le temps à la délégation de rejoindre Tadoussac et aux Innus de répondre à votre proposition.';
        guide.attente='Ambassade en cours';
      }else{
        guide.conseil='Envoyez une ambassade à Tadoussac. Proposez aux Innus des cadeaux de 30 or chaque printemps pendant deux ans.';
        if(S.fac.inn&&contact('fra','inn')&&TR_C.cadeaux.ok('inn',S.fac.inn))
          proposer('offrir','Proposer le traité');
        else guide.attente='Contact indisponible';
      }
    }else{
      guide.conseil='Tenez jusqu’au 1er mars 1609. Surveillez le grenier et la traversée du convoi. Les glaces bloquent les arrivages en hiver.';
      guide.attente='En attendant le printemps';
      if(v&&etMine(v,'fra')&&!etWar(v,'fra')&&etBudget(v).stock<etBudget(v).cap)
        proposer('secours','Ajouter deux mois de vivres',etReliefCost(v));
    }
    return guide;
  }
  window.quebec79=(req={})=>{
    if(!qcOn())return null;
    const g=situation();
    if(!req.action)return g;
    const action=g.actions.find(o=>o.id===req.action);
    if(!action||req.jour!==S.day||(req.phase??req.etape)!==g.etape||req.cout!==action.cout)
      return {...g,avis:'Les conditions ont changé. Vérifiez l’étape avant de continuer.'};
    if(S.gold.fra<action.cout)return {...g,avis:'Trésor insuffisant.'};
    const a=qcChamplain();
    let ok=true;
    switch(action.id){
      case 'choisir':nvSelArmy(a);break;
      case 'marcher':ok=order(a,...prj(...QC_BEAUPRE),null);break;
      case 'fonder':ok=etFound(a);break;
      case 'convoi':ok=atlEnvoyer(N[NI.honfleur],N[NI.quebec],'secours',false,null,action.cout);break;
      case 'offrir':
        trInit();DVS.f='inn';DVS.offer=trNewOffer();DVS.offer.cl.cadeaux=30;
        trSend('inn');ok=S.env?.some(e=>e.f==='inn');closeModal();break;
      case 'accord':trAcceptC();ok=qcTraite();break;
      case 'don':case 'refus':closeModal();qcFaim(action.id==='don');break;
      case 'secours':ok=etRelief(qcVillages()[0]);break;
      default:ok=false;
    }
    S.paused=true;computeVis();qcTick();
    return {...situation(),avis:ok?'':'La décision est indisponible. Vérifiez le lieu et les réserves.'};
  };
}
module.exports={installer};
