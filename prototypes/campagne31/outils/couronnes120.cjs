'use strict';
// Sérialisé dans la fermeture de campagne. Les boutons ne transportent ni coût ni effet.
function installer(){
  const D=cours23, or=()=>Math.floor(S.gold[ME()]), jour=()=>Math.floor(S.day);
  const carte=(nom,valeur)=>({nom,valeur:String(valeur)});
  const touche=(id,nom,texte)=>({id,nom,texte});
  const nations=()=>sidesList().filter(b=>b!==ME()&&isMajor(b)&&iaVilles(b).length);
  const mandats=()=>S.mandats118||(S.mandats118={});
  const cle=r=>ME()+'|'+r.id;
  const colonies=()=>etList().filter(r=>etOwner(r)===ME());
  const envoi=(a,b)=>S.missions117?.[a+'>'+b];
  const avancer=tick;
  tick=function(...args){
    const m=Math.floor(S.day/30);
    const resultat=avancer.apply(this,args);
    if(!S.over&&Math.floor(S.day/30)>m&&window.bnwNatif55&&S.hum.length===1&&ME()!=='franc'){
      window.mois113?.();
      window.mois116?.();
      window.cloture130?.();
      for(const [key,mission] of Object.entries(S.missions117||{})){
        if(jour()<mission.fin)continue;
        delete S.missions117[key];
        const {a,b}=mission;
        if(!atWar(a,b)&&iaVilles(b).length){
          D.souvenir(b,a,'Ambassade reçue',12,8,1080);
          log('Retour de l’ambassade · '+sideName(b)+' accueille favorablement les émissaires.');
        }else log('La guerre ou la disparition de la cour a interrompu l’ambassade.');
      }
      if(S.mandats118)for(const r of colonies()){
        const g=S.mandats118[cle(r)];
        if(!g||etWar(r)||g.mode==='libre')continue;
        const budget=etBudget(r);
        if(g.mode==='secours'&&budget.stock<budget.demand*2&&or()>=100+etReliefCost(r)){
          if(etRelief(r)){g.depenses+=etReliefCost(r);g.dernier=jour()}
        }
        if(g.mode==='export'&&!r.famine&&budget.stock>=3*budget.demand&&budget.balance>=0){
          r.grain=budget.stock-budget.demand;
          const gain=Math.max(1,Math.floor(budget.demand/2));
          S.gold[ME()]+=gain;g.ventes+=gain;g.dernier=jour();
        }
      }
    }
    return resultat;
  };

  function cours(id,action){
    const a=ME(),liste=nations(),b=id||liste[0];
    if(!liste.includes(b))return {titre:'Ambassades',message:'Cette cour est indisponible.'};
    const key=a+'>'+b, guerre=atWar(a,b);
    let message='';
    const objet=()=>deVilles(a,b).filter(v=>v.h===b);
    const membre=()=>D.lire().ligues[b]?.membres.includes(a);
    if(action==='mission'&&!guerre&&!envoi(a,b)&&or()>=60){
      S.gold[a]-=60;
      (S.missions117||(S.missions117={}))[key]={a,b,fin:30*(Math.floor(S.day/30)+3)};
      message='Les ambassadeurs sont partis. Une guerre interromprait leur mission.';
    }else if(action==='ligue'||action==='quitter'){
      message=D.decision(a,{action,b})?'Participation à la ligue modifiée.':'Adhésion refusée. Il faut une menace de 45 et une cour admissible.';
    }else if(guerre&&['blanche','cession'].includes(action)){
      const v=objet()[0];
      if(action==='cession'&&!v)message='Aucune revendication recevable.';
      else if((S.pwCd?.[relKey(a,b)]||0)>S.day)message='Le délai de négociation court encore.';
      else message=deProposer(b,{c:action==='cession'?{[v.id]:a}:{},or:0})?'Paix signée. Les clauses prennent effet.':'Proposition rejetée. Nouvelle audience dans trente jours.';
    }else if(action)message='Ordre impossible. Vérifiez le trésor et les mandats en cours.';
    const R=D.relation(b,a),actions=[],mission=envoi(a,b);
    const mem=D.liste(b,a).filter(e=>jour()<e.jour+e.duree).slice(0,2)
      .map(e=>e.nom+' ('+(e.op>0?'+':'')+e.op+' initial)').join(' · ');
    const revendications=deRev(a,b).map(x=>x.n).slice(0,2).join(', ');
    const cible=S.ia?.obj?.[b];
    if(atWar(a,b)){
      const offre=(id,nom,c)=>touche(id,nom,'Avis de la cour · '+(deJuge(b,a,{c,or:0}).ok?'favorable':'défavorable')+' · délai 30 j');
      actions.push(offre('blanche','Garder les positions',{}));
      const v=objet()[0];
      if(v)actions.push(offre('cession','Réclamer '+N[NI[v.id]].n,{[v.id]:a}));
    }else{
      if(!mission)actions.push(touche('mission','Envoyer un ambassadeur','60 or · 3 clôtures · opinion +12, confiance +8'));
      if(membre()||D.eligible(a,b))actions.push(membre()?touche('quitter','Quitter la ligue','Retirer notre engagement de défense'):
        touche('ligue','Rejoindre la ligue','Contre cette cour · menace requise 45'));
    }
    return {titre:'Les cours d’Europe',message,actions,
      indicateurs:[carte('Opinion',R.opinion),carte('Confiance',R.confiance),carte('Menace perçue',D.relation(a,b).danger),carte('Trésor',or()+' or')],
      lignes:liste.map(s=>({id:s,nom:sideName(s),texte:D.profil(s)[0]+'   ·   '+D.relation(s,a).attitude+'   ·   '+D.relation(s,a).opinion})),
      detail:[D.profil(b)[1]+'.',cible?'Visées de la cour · '+(cible.n||iaNoms(cible.c)):null,
        'Nos revendications · '+(revendications||'aucune'),mem?'Mémoire · '+mem:'Aucun engagement récent.',
        mission?'Retour dans '+(mission.fin-jour())+' jours.':null].filter(Boolean).join('\n')};
  }

  function outremer(id,action){
    const liste=colonies(),r=liste.find(x=>String(x.id)===id)||(!id&&liste[0]);
    if(!r)return {titre:'Gouverneurs d’outre-mer',detail:'Aucun village à administrer. Partez avec Champlain depuis F4, choisissez Québec, puis suivez le guide F6 pour fonder un établissement. Les bourgades devenues villes relèvent des provinces.',message:'Les mandats concernent les villages et bourgs de la Couronne.'};
    let message='';
    const g=()=>S.mandats118?.[cle(r)]||{mode:'libre',ventes:0,depenses:0};
    if(action==='accueil')message=etInvite(r)?'Quarante habitants ont rejoint le poste.':'Accueil impossible · trésor, capacité, conflit ou famine.';
    if(action==='vivres')message=etRelief(r)?'Vivres livrés.':'Livraison impossible · réserve pleine, guerre ou trésor insuffisant.';
    if(['export','secours','libre'].includes(action)){
      mandats()[cle(r)]={...g(),mode:action};
      message='Mandat enregistré. Application à chaque clôture mensuelle.';
    }
    const b=etBudget(r),f=etNation(r),n=g();
    const mandat=(mode,nom,texte)=>n.mode===mode?touche('libre','Révoquer le mandat','Reprendre la gestion directe'):touche(mode,nom,texte);
    return {titre:'Gouverneurs d’outre-mer',message,
      indicateurs:[carte('Population',Math.round(r.pop)),carte('Réserve',b.stock+' / '+b.cap),carte('Solde vivres',b.balance),carte('Trésor',or()+' or')],
      lignes:liste.map(v=>({id:String(v.id),nom:v.n,texte:Math.round(v.pop)+' habitants   ·   '+(etWar(v)?'Conflit':v.famine?'Famine':v.k)})),
      detail:'Terres · '+(f?S.fac[f].n||f:'hors juridiction')+' · '+(b.war?'conflit':b.trade?'accord commercial':'sans accord')+
      '\nRécolte '+b.harvest+' · importations '+b.imports+' · consommation '+b.demand+'.'+
      '\nMandat · '+({libre:'gestion directe',export:'ventes',secours:'secours'}[n.mode])+' · ventes '+n.ventes+' or · aides '+n.depenses+' or.'+
      '\nVentes suspendues en cas de déficit. Aucun mandat pendant un conflit local.',
      actions:[touche('accueil','Accueillir 40 habitants','80 or · la demande en vivres augmentera'),
        touche('vivres','Ravitailler',etReliefCost(r)+' or · deux mois au plus'),
        mandat('secours','Garantir les réserves','Achats sous 2 mois · garde 100 or en caisse'),
        mandat('export','Vendre les surplus','Vendre 1 mois de vivres dès 3 en réserve')]};
  }

  let serie=0,fiche;
  window.conseil120=req=>{
    const v=req.volet,id=String(req.id||''),action=req.action||'';
    const lire=v<=113?window.intendance113:v<=116?window.expeditions116:null;
    const obtenir=act=>lire?lire(v,{id,action:act}):v===117?cours(id,act):outremer(id,act);
    const valide=!action||(fiche&&fiche.s===S&&fiche.pays===ME()&&fiche.v===v&&fiche.id===id&&
      fiche.numero===req.numero&&fiche.or===S.gold[ME()]&&fiche.jour===S.day&&fiche.actions.includes(action));
    const p=obtenir(valide?action:'');
    if(!valide)p.message='Ordre périmé. Relisez le dossier.';
    if(v===114&&id&&p.lignes?.length&&!p.lignes.some(x=>String(x.id)===id)){
      const message=p.message;
      Object.assign(p,lire(v,{}),{message});
    }
    p.id=String(p.selection??p.lignes?.find(x=>String(x.id)===id)?.id??p.lignes?.[0]?.id??'');
    p.numero=++serie;
    fiche={s:S,pays:ME(),v,id:p.id,numero:p.numero,or:S.gold[ME()],jour:S.day,actions:(p.actions||[]).map(x=>x.id)};
    return p;
  };
}
module.exports={installer};
