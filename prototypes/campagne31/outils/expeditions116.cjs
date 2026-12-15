'use strict';

// Registres de la couronne. Les écrans proposent des actions recalculées
// à chaque requête. Les aperçus et la sélection ne modifient pas S.
function installer(){
  if(window.expeditions116)return;
  const fmt=x=>Number(x).toLocaleString('fr-FR',{maximumFractionDigits:2});
  const bref=(s,n)=>String(s).length<=n?String(s):String(s).slice(0,n-1).trimEnd()+'…';
  const indic=(nom,valeur)=>({nom,valeur:String(valeur)});
  const ligne=(id,nom,texte)=>({id:String(id),nom:bref(nom,28),texte:bref(texte,56)});
  const jour=()=>Math.floor(S.day), mois=()=>Math.floor(S.day/30);
  const connu=n=>n&&!n.col&&exKnown(ME(),n.x,n.y);
  const majeur=()=>S&&S.bnw===1607&&!S.compagnie&&!MP.role&&!S.mpP;
  const commande=(id,nom,texte,agir)=>({id,nom,texte,agir});
  const compte=(titre,indicateurs,lignes,detail,actions,serie=[],routes=[])=>({
    titre,indicateurs,lignes,detail:bref(detail,340),actions,serie,routes,message:''
  });

  function echanges(id){
    const m=marches22,d=cours23,f=ME(),actuel=m.present(),politique=m.choix(actuel,f);
    const r=m.calcul(m.moisSuivant(),actuel),b=r.pays[f];
    const flux=new Map(),centres=[];
    // Un même trajet peut servir en deux temps les besoins puis la réserve.
    for(const [de,vers,g,q,prix,mer] of r.liens){
      const a=r.villes[de],z=r.villes[vers];
      if((a.side!==f&&z.side!==f)||!connu(comNode(de))||!connu(comNode(vers)))continue;
      const cle=[de,vers,g].join('/'),v=flux.get(cle)||{id:cle,de,vers,g,mer,a,z,lots:0,valeur:0};
      v.lots+=q/10;v.valeur+=q*prix/1000;flux.set(cle,v);
    }
    const voies=Array.from(flux.values()).sort((x,y)=>y.valeur-x.valeur);
    const etranger=s=>s!==f&&isMajor(s)&&iaVilles(s).length;
    const partenaires=sidesList().filter(etranger);
    const cour=p=>d.ferme(f,p)?'Embargo':atWar(f,p)?'En guerre':d.traite(f,p)?.commerce?'Accord commercial':'Sans accord commercial';
    const lignes=voies.map(t=>ligne(t.id,comNode(t.de).n+' → '+comNode(t.vers).n,
      (t.mer?'Cabotage':'Terre')+' · '+m.biens[t.g]+' · '+fmt(t.lots)+' lots à '+fmt(t.valeur/t.lots)+' or'));
    for(const p of partenaires)centres.push(ligne('cour/'+p,sideName(p),cour(p)+' · Droits et négociation'));
    // Conserver les cours accessibles, même après fermeture des frontières.
    lignes.splice(Math.min(5,lignes.length),0,...centres);
    const choix=id||lignes[0]?.id,t=flux.get(choix),p=partenaires.find(k=>choix==='cour/'+k);
    const actions=[],routes=[],g=t?.g??0;
    let detail='Aucun trajet connu pour cette sélection.';
    if(t){
      const {a,z,de,vers}=t,dom=a.side===f?de:vers;
      const ville=comNode(dom),part=a.side===f?z.side:a.side;
      detail='Prévision à la clôture. '+comNode(de).n+' → '+comNode(vers).n+' · '+m.biens[g]+
        '. Après consommation, stocks de '+fmt(a.stock[g]/10)+' et '+fmt(z.stock[g]/10)+
        ' lots, cours locaux de '+fmt(a.prix[g]/100)+' et '+fmt(z.prix[g]/100)+' or. '+
        (part===f?'Échange intérieur.':sideName(part)+' · '+cour(part)+'.')+
        ' Édit en vigueur · '+m.edits[politique.edit].nom+'.';
      const priorite=politique.priorite===dom;
      actions.push(commande((priorite?'retirer/':'favoriser/')+dom,priorite?'Retirer la priorité':'Marché prioritaire',
        ville.n+' · capacité et réserves',()=>m.decider(f,{action:'priorite',id:dom})));
      routes.push({de,vers});
    }
    if(p){
      const annuel=d.base(),accord=d.traite(f,p),interdit=d.embargo(f,p);
      const echanges=voies.filter(v=>v.a.side===p||v.z.side===p);
      const avis=d.evaluer(f,p,annuel);
      detail=sideName(p)+' · '+cour(p)+'. '+echanges.length+' flux prévus à la clôture. Un accord réduit les frais et les droits de passage pendant douze mois. Un embargo ferme les échanges dans les deux sens et dégrade les relations. '+
        (accord?'Engagement en cours.':avis.erreur||(avis.ok?'La cour est disposée à signer.':'La cour refuse ces conditions.'));
      for(const v of echanges.slice(0,10))routes.push({de:v.de,vers:v.vers});
      if(avis.ok)actions.push(commande('signer/'+p,'Accord · 12 mois','Commerce seul, sans don ni crédit',()=>d.decision(f,{action:'proposer',b:p,conditions:annuel})));
      if(interdit||!accord&&!atWar(f,p)&&!deUnion(f,p))
        actions.push(commande((interdit?'lever/':'embargo/')+p,interdit?'Lever l’embargo':'Décréter un embargo',
          interdit?'Rétablir votre autorisation de commercer':'Ferme le commerce et mécontente la cour',()=>d.decision(f,{action:interdit?'lever':'embargo',b:p})));
    }
    if(p||t)for(const [valeur,texte] of [['libre','Conserver un mois de grains'],['reserve','Interdire les ventes de grain à l’étranger'],['foire','Moins de droits, plus de ventes']])
      if(valeur!==politique.edit)actions.push(commande(valeur,m.edits[valeur].nom,texte,()=>m.decider(f,{action:'edit',valeur})));
    return compte('Routes et marchés',[
      indic('Terrestres',voies.filter(v=>!v.mer).length),indic('Par mer',voies.filter(v=>v.mer).length),
      indic('Droits prévus',fmt(b?.droits||0)+' or'),indic('Embargos',partenaires.filter(p=>d.ferme(f,p)).length)
    ],lignes,detail,actions,(b?.historique||[]).map(c=>c[g]/100),routes);
  }

  // À chaque clôture, mesurer le service au large, indépendamment de
  // l'ouverture du registre. Les tempêtes gardent leur propre simulation.
  const usure=f=>Math.max(0,Math.min(30,Number(f.usure116)||0));
  const tempete=f=>S.nav?.storms?.some(o=>Math.hypot(o.x-f.x,o.y-f.y)<o.r);
  const enService=f=>f.side===ME()&&!f.dead&&shipsN(f)>0;
  const vitesse=fSpeed;
  fSpeed=function(f){return vitesse.apply(this,arguments)*(1-usure(f)/100)};
  function forces(){
    return S.armies.filter(a=>a.side===ME()&&!a.g&&!a.dead&&!a.bande);
  }
  window.mois116=()=>{
    if(!majeur()||S.over||mois()<1||S.cloture116===mois())return;
    S.cloture116=mois();
    for(const f of S.fleets){
      if(f.dead||!isMajor(f.side)||!shipsN(f))continue;
      if(f.at==null&&!f.inG)f.usure116=Math.min(30,usure(f)+(tempete(f)?10:2));
      if(!enService(f)){
        // L’amirauté adverse garde de quoi payer deux clôtures avant de réparer.
        const port=N[f.at];
        if(usure(f)>=6&&port&&ownerN(port.i)===f.side&&!S.block?.[port.id]&&!S.siege?.[port.id]&&!f.legs.length){
          const prix=Math.ceil(shipsN(f)*usure(f)/10),I=income(f.side);
          if(S.gold[f.side]>=prix+120+2*Math.max(0,I.up-I.inc)){
            S.gold[f.side]-=prix;f.usure116=0;
          }
        }
        continue;
      }
      f.journal116=[...(f.journal116||[]).slice(-11),shipsN(f)];
    }
    for(const a of forces())for(const u of a.units)
      u.cadre116=[...(u.cadre116||[]).slice(-11),Math.round(u.men)];
  };
  const portsChoisis=new WeakMap();
  const paris=N[NI.paris],[longitude,latitude]=laeaI(paris.x,paris.y);
  const proj=(x,y)=>{
    const [l,p]=laeaI(x,y);
    return [(l-longitude)*NORD_X,(latitude-p)*NORD_Y];
  };
  function escadres(id){
    const flottes=S.fleets.filter(enService);
    const f=id?flottes.find(o=>String(o.id)===id):flottes[0],actions=[];
    const place=o=>N[o.at]?.n||(o.task?.k==='block'?'Blocus':'En mer');
    const qualite=o=>tempete(o)?'tempête':o.inG?'abri':o.legs.length?'en route':'à l’arrêt';
    const lignes=flottes.map(o=>ligne(o.id,o.name,
       place(o)+' · '+shipsN(o)+' nav. · '+qualite(o)+' · '+usure(o)+' % usure'));
    const tot=fn=>flottes.reduce((s,o)=>s+fn(o),0);
    const indicateurs=[indic('Escadres',flottes.length),indic('Transports',tot(cargoN)),
      indic('Places libres',tot(o=>fCap(o)-fUsed(o))),
      indic('Ports bloqués',Object.keys(S.block||{}).filter(k=>S.block[k].side===ME()||ownerN(NI[k])===ME()).length)];
    if(!f)return compte('Service en mer',indicateurs,lignes,'Aucune escadre disponible.',actions);
    const port=N[f.at],abri=port&&ownerN(port.i)===ME()&&!S.block[port.id]&&!S.siege?.[port.id];
    const ports=N.filter(n=>connu(n)&&n.port&&n.anch&&n.i!==f.at&&ownerN(n.i)===ME()&&!S.block[n.id]);
    ports.sort((a,b)=>Number(comAmer(b))-Number(comAmer(a))||a.id.localeCompare(b.id));
    const pos=Math.max(0,ports.findIndex(n=>n.id===portsChoisis.get(f))),cible=ports[pos];
    const ordre=(k,o={})=>window.marine40({id:f.id,ordre:k,...o},()=>({}),proj);
    const idle=!lgBusy(f)&&!f.legs.length&&!f.chase;
    const escorte=warN(f),vivres=Math.floor(f.food??FL.food);
    const cibleBlocus=N.find(n=>connu(n)&&n.port&&n.anch&&cityHostile(n.i,f.side)&&Math.hypot(n.anch[0]-f.x,n.anch[1]-f.y)<20);
    const groupe=ordre('escadres').groupe;
    const route=f.legs.length?{nom:N[f.dest]?.n||'Cap actuel',jours:legsDays(f,f.legs)}:
      cible&&idle?ordre('apercu',{port:cible.id}).voyage:null;
    const jours=route?Math.ceil(route.saison??route.jours):0;
    const soute=f.soute??NAVH.soute;
    const aut=MONDE&&SG.mv?soute:Math.min(f.water,vivres);
    let detail=place(f)+' · '+fUsed(f)+'/'+fCap(f)+' places, '+escorte+' d’escorte. Eau '+fmt(f.water)+' j, vivres '+vivres+' j, cale '+fmt(soute)+' j. '+
      (route?(idle?'Projet ':'Cap ')+route.nom+' · '+jours+' j, marge sans escale '+fmt(aut-jours)+' j. ':'Aucun cap calculé. ')+
      'Usure · vitesse −'+usure(f)+' %. En mer à la clôture +2 pts, +10 dans une tempête. '+
      (f.task?.k==='block'?'Blocus de '+N[f.task.n].n+'.':f.follow!=null?'Suit une escorte.':'Blocus possible à moins de 20 km d’un port ennemi avec 5 navires de guerre.');
    if(f.task?.k==='block')actions.push(commande('lever','Quitter le blocus','La mission prend fin',()=>{f.task=null;return true}));
    else if(cibleBlocus&&escorte>=5&&idle&&!f.inG&&!f.follow)
      actions.push(commande('bloquer/'+cibleBlocus.id,'Bloquer '+cibleBlocus.n,'Couper le commerce au prochain relevé',()=>{
        f.task={k:'block',n:cibleBlocus.i};return true;
      }));
    if(usure(f)&&idle&&abri){
      const prix=Math.ceil(shipsN(f)*usure(f)/10);
      actions.push(commande('reparer/'+prix,'Réparer · '+prix+' or','Rendre toute sa vitesse à l’escadre',()=>{
        if(S.gold[ME()]<prix)return false;
        S.gold[ME()]-=prix;f.usure116=0;return true;
      }));
    }
    if(idle&&cible&&f.follow==null&&!f.task){
      if(route)actions.push(commande('cap/'+cible.id,'Cap sur '+cible.n,'Appareiller · '+jours+' jours estimés',()=>!ordre('cap',{port:cible.id}).refus));
      if(ports.length>1)actions.push(commande('port','Escale suivante','Comparer sans donner d’ordre',()=>{
        portsChoisis.set(f,ports[(pos+1)%ports.length].id);return true;
      }));
    }
    if(f.follow!=null)actions.push(commande('detacher','Quitter le sillage','Arrêter le suivi',()=>!ordre('detacher').refus));
    else if(groupe?.guides.length){
      const guide=groupe.guides[0],nom=flottes.find(o=>o.id===guide)?.name;
      actions.push(commande('suivre/'+guide,'Suivre une escadre',nom,()=>!ordre('rallier',{guide}).refus));
    }else if(!groupe?.motif&&groupe?.transports)
      actions.push(commande('separer/'+groupe.transports,'Détacher les flûtes','Séparer les transports de leur escorte',()=>!ordre('separer',{nombre:groupe.transports}).refus));
    if(!lgBusy(f))actions.push(commande(f.mode==='cote'?'large':'cote',f.mode==='cote'?'Haute mer':'Cabotage','Changer immédiatement le mode de navigation',
      ()=>!ordre(f.mode==='cote'?'large':'cote').refus));
    return compte('Service en mer',indicateurs,lignes,detail,actions.slice(0,4),[...(f.journal116||[]),shipsN(f)]);
  }

  // Le moteur attribue déjà les victoires, chevrons, hauts faits et légendes.
  // Relever les pertes propres avant que les effectifs ne soient remplacés.
  const resultat=applyResult;
  applyResult=function(b,res){
    const avant=[];
    if(majeur()&&b)for(const a of forces()){
      if(!b.att?.includes(a.id)&&!b.def?.includes(a.id))continue;
      for(const u of a.units)avant.push({u,n:u.men,combats:u.lg?.b||0});
    }
    const retour=resultat.apply(this,arguments);
    for(const {u,n,combats} of avant)if(u.lg?.b>combats){
      const perte=Math.max(0,Math.round(n-u.men));
      u.pertes116=(u.pertes116||0)+perte;
      u.memoire116=[...(u.memoire116||[]).slice(-5),'J'+jour()+' · '+perte+' pertes'];
    }
    return retour;
  };
  function regiments(id){
    const rangs=forces().flatMap(a=>a.units.map((u,i)=>({a,u,i,id:[a.id,i,u.t,u.d||0].join('/')})));
    const choix=id?rangs.find(o=>o.id===id):rangs[0],actions=[];
    const nom=r=>r.u.lg?.leg?.n||r.u.nom116||uName(r.u)+' · '+String(r.i+1).padStart(2,'0');
    const lignes=rangs.map(r=>ligne(r.id,nom(r),r.a.name+' · '+fmt(Math.round(r.u.men))+' h · '+(CHEV_W[chev(r.u)]||'Recrues')));
    if(!choix)return compte('Livre des régiments',[indic('Rangs',0),indic('Effectif',0),indic('Moral','—'),indic('Fatigue','—')],lignes,'Aucun régiment disponible.',actions);
    const {a,u,i}=choix,g=genOf(a),lg=u.lg||{},xp=u.xp||0,moral=Math.round(a.mor??MOR0),fatigue=Math.round(a.fat||0);
    const tenue=desOf(u.d),chef=g?.name||a.name,traits=(g?.tr||[]).map(t=>TRAITS[t]?.n).filter(Boolean).join(', ');
    const coh=Math.max(0,Math.min(100,Math.round(moral-.35*fatigue+4*chev(u))));
    const historique=[...(u.memoire116||[]),...(lg.hf||[])];
    const detail=UT[u.t].n+' · tenue '+(tenue?.name||sideName(a.side))+'. '+chef+(traits?' · '+traits:'')+
      '. '+fmt(xp)+' XP · '+(lg.b||0)+' batailles, '+(lg.v||0)+' victoires, '+(u.pertes116||0)+' pertes consignées. '+
      'Cohésion estimée d’après moral, fatigue et chevrons. '+(historique.slice(-2).join(' · ')||'Aucun fait d’armes consigné.');
    if(!lg.leg){
      const surnom=(i+1)+(i===0?'er':'e')+' de '+chef;
      actions.push(commande(u.nom116?'origine':'nom',u.nom116?'Nom d’origine':'Nom de tradition',
        u.nom116?uName(u):surnom,()=>{if(u.nom116)delete u.nom116;else u.nom116=bref(surnom,28);return true}));
    }
    if(!a.ship&&!a.legs.length&&a.at!=null&&ownerN(a.at)===a.side&&u.revue116!==mois()){
      const frais=3+Math.ceil(u.men/100);
      if(fatigue<96&&xp<12)actions.push(commande('exercice/'+frais,'Exercice · '+frais+' or','+1 XP, fatigue de l’armée +4 · une fois par mois',()=>{
        if(S.gold[ME()]<frais)return false;
        S.gold[ME()]-=frais;u.revue116=mois();u.xp=xp+1;a.fat=(a.fat||0)+4;return true;
      }));
      if((fatigue>0||moral<100)&&a.repos116!==mois())
        actions.push(commande('repos/'+a.id,'Repos · 15 or','Armée · fatigue −8, moral +3, une fois par mois',()=>{
          if(S.gold[ME()]<15)return false;
          S.gold[ME()]-=15;a.repos116=mois();a.fat=Math.max(0,(a.fat||0)-8);
          a.mor=Math.min(100,(a.mor??MOR0)+3);return true;
        }));
    }
    const vue=compte('Livre des régiments',[indic('Effectif',fmt(Math.round(u.men))),indic('Moral',moral),
      indic('Fatigue',fatigue),indic('Cohésion',coh)],lignes,detail,actions,[...(u.cadre116||[]),Math.round(u.men)]);
    vue.figurine=[a.side,u.t,tenue&&tenue.base===u.t&&wsPS(u.t)?tenue.id:0].join('/');
    vue.chef=chef;
    vue.chevrons=chev(u);
    vue.legende=!!lg.leg;
    return vue;
  }
  window.expeditions116=(v,req={})=>{
    const produire=({114:echanges,115:escadres,116:regiments})[v];
    if(![114,115,116].includes(v)||!majeur())
      return compte('Expéditions',[indic('Accès','Solo'),indic('Couronne','Requise'),indic('—','—'),indic('—','—')],[],'Une couronne en solo est nécessaire.',[]);
    const id=String(req.id||'');
    let r=produire(id);
    if(req.action){
      const a=r.actions.find(x=>x.id===req.action);
      const ok=!!(id&&a&&!S.over&&!S.cur&&!NAVQ.length&&a.agir());
      if(ok)r=produire(id);
      r.message=ok?(a.id==='port'?'Escale comparée, aucun ordre donné.':a.nom+' · ordre enregistré.'):'Ordre refusé. Vérifiez la sélection, le trésor et la disponibilité.';
    }
    r.actions=r.actions.map(({id,nom,texte})=>({id,nom:bref(nom,25),texte:bref(texte,50)}));
    return r;
  };
}
module.exports={installer};
