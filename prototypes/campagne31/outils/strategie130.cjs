'use strict';
// Les six bassins sont limités au monde jouable. Les armateurs civils
// n'empruntent ni les escadres du joueur ni les compagnies de capitaines.
function installer(){
  const jour=()=>Math.floor(S.day),mois=()=>Math.floor(S.day/30);
  const solo=()=>window.solo130&&S?.bnw===1607&&!S.compagnie&&!MP.role&&!S.mpP&&
    S.hum?.length===1&&['fra','ang','esp','por','hol'].includes(ME());
  const lire=()=>S.cabinet130?.[ME()]||{};
  const deleguer=()=>((S.cabinet130??={})[ME()]??={});
  const or=()=>Math.floor(S.gold[ME()]);
  const libre=n=>!S.siege?.[n.id]&&!S.block?.[n.id]&&!S.raid?.[n.id];
  const villes=()=>N.filter(n=>!n.col&&ownerN(n.i)===ME());
  const chefs=()=>S.armies.filter(a=>a.side===ME()&&!a.dead&&!a.g&&!a.ship&&!a.reinf&&!a.bande&&a.units.length);
  const indic=(nom,valeur)=>({nom,valeur:String(valeur)});
  const ligne=(id,nom,texte)=>({id:String(id),nom,texte});
  const bassins=[
    ['manche','Manche et mer du Nord'],['golfe','Façade atlantique'],['midi','Méditerranée'],
    ['nord','Amérique du Nord'],['iles','Caraïbes et golfe du Mexique'],['sud','Atlantique Sud']
  ];
  function bassin(n){
    const [x,y]=laeaI(n.x,n.y);
    if(x< -30)return y>=30?'nord':y>=9?'iles':'sud';
    if(y<31)return 'sud';
    if(y>=49)return 'manche';
    return x>=-5.6&&y<46?'midi':'golfe';
  }
  function marches(b){
    const f=ME(),m=marches22;
    const prevision=m.calcul(m.moisSuivant(),m.present());
    const secteurs=bassins.map(([id,nom])=>({id,nom,force:{},ports:[],routes:[],lots:0,biens:{}}));
    const connus=new Map();
    for(const n of N){
      if(n.col||!n.port||!libre(n)||!exKnown(f,n.x,n.y))continue;
      const s=ownerN(n.i);
      if(!isMajor(s))continue;
      const r=secteurs.find(r=>r.id===bassin(n));
      connus.set(n.id,r);
      r.force[s]=(r.force[s]||0)+2+n.size+(S.intendance113?.[s]?.local[n.id]?.commerce?4:0);
      if(s===f)r.ports.push(n);
    }
    for(const [de,vers,g,q,,mer] of prevision.liens){
      if(!mer||q<=0)continue;
      const x=comNode(de),y=comNode(vers);
      if(!x||!y||!exKnown(f,x.x,x.y)||!exKnown(f,y.x,y.y))continue;
      for(const r of new Set([connus.get(de),connus.get(vers)])){
        if(!r)continue;
        r.lots+=q/10;
        r.biens[g]=(r.biens[g]||0)+q;
        if(r.routes.length<12&&!r.routes.some(v=>v.de===de&&v.vers===vers))r.routes.push({de,vers});
        for(const s of new Set([prevision.villes[de].side,prevision.villes[vers].side]))
          if(r.force[s])r.force[s]+=q/50;
      }
    }
    for(const r of secteurs){
      const compagnie=!!b.chartes?.[r.id],flotte=b.flotte===r.id;
      const ouvert=r.ports.length>0;
      if(ouvert)r.force[f]+=(compagnie?5:0)+(flotte?8:0);
      const total=Object.values(r.force).reduce((x,y)=>x+y,0);
      r.parts=Object.entries(r.force).sort((a,b)=>b[1]-a[1]).map(([s,p])=>({nom:sideName(s),pays:s,part:100*p/total}));
      r.part=r.parts.find(p=>p.pays===f)?.part||0;
      r.monopole=compagnie&&r.part>=60&&r.lots>0;
      r.bien=m.biens[Object.keys(r.biens).sort((x,y)=>r.biens[y]-r.biens[x])[0]]||'aucun flux maritime';
      const gain=part=>r.lots>0?Math.floor(Math.min(32,8+r.lots/6)*part/100*(part>=60?1.5:1)):0;
      r.dividende=compagnie&&ouvert?gain(r.part):0;
      const apres=points=>Math.floor(100*((r.force[f]||0)+points)/(total+points));
      r.avecFlotte=apres(8);
      r.avecCharte=apres(5);
      r.avecComptoir=apres(4);
    }
    return secteurs;
  }
  function commerce(b,id,ordre){
    const liste=marches(b),r=liste.find(t=>t.id===id)||liste.find(t=>t.ports.length&&t.lots)||liste[0];
    const actif=b.chartes?.[r.id],flotte=b.flotte===r.id;
    if(!actif&&r.ports.length&&r.lots)
      ordre('charte','Fonder une compagnie','90 or · passe à '+r.avecCharte+' % et ouvre les dividendes',()=>{
        if(or()<90)return 'Il manque '+(90-or())+' or pour la charte.';
        (deleguer().chartes??={})[r.id]=true;
        S.gold[ME()]-=90;
        return 'Charte accordée. Les armateurs choisiront les routes à chaque clôture.';
      });
    if(flotte)ordre('rappel','Rappeler les marchands','Libère la flotte civile',()=>{
      delete deleguer().flotte;return 'Flotte marchande disponible.';
    });
    else if(r.ports.length&&r.lots)ordre('flotte','Affecter la flotte civile','Passe à '+r.avecFlotte+' % · quitte son ancien marché',()=>{
      deleguer().flotte=r.id;return 'La flotte civile dessert ce marché tant qu’un port reste ouvert.';
    });
    const port=r.ports.find(n=>!S.intendance113?.[ME()]?.local[n.id]?.commerce&&!S.marches22?.chantiers?.[n.id]&&marches22.lieu(n));
    if(port)ordre('comptoir','Comptoir à '+port.n,'50 or · passe à '+r.avecComptoir+' % · recette locale +20 %',()=>
      window.intendance113(112,{id:port.id,action:'commerce'}).message);
    const destination=bassins.find(x=>x[0]===b.flotte)?.[1]||'disponible';
    const avis=!r.ports.length?'Acquérez un port dans ce bassin ou levez son blocus.':!r.lots?'Les armateurs attendent une liaison maritime.':
      !actif?'Une charte vous ouvre les dividendes. À 60 % d’influence, ils augmentent de moitié.':
      r.monopole?'Monopole acquis. La compagnie verse 50 % de plus.':'Visez 60 % d’influence pour obtenir le monopole.';
    return {titre:'Les grands marchés',selection:r.id,parts:r.parts,routes:r.routes,
      lignes:liste.map(t=>ligne(t.id,t.nom,Math.floor(t.part)+' %   ·   '+(t.monopole?'Monopole':b.chartes?.[t.id]?'Compagnie':t.ports.length===1?'1 port':t.ports.length+' ports')+'   ·   '+t.dividende+' or/mois'+(b.flotte===t.id?'   ·   Flotte':''))),
      indicateurs:[indic('Influence',Math.floor(r.part)+' %'),indic('Dividende',r.dividende+' or/mois'),indic('Ports ouverts',r.ports.length),indic('Trésor',or()+' or')],
      detail:avis+'\nMarchandise dominante · '+r.bien+'   /   Flotte · '+destination,
      message:'Parts des grandes couronnes sur les ports connus. Dividendes estimés au prochain marché. Dernier versement global · '+(b.verse||0)+' or.'};
  }

  const hiver=()=>season()==='Hiver';
  const seuil=()=>hiver()?18:12;
  const distance=(a,n)=>Math.hypot(a.x-n.x,a.y-n.y);
  const manuelle=a=>lire().manuel?.[a.id]||Object.values(S.dep||{}).some(d=>d.auto===a.id);
  function magasins(a,l){
    if(l.k==='cut')return [];
    return villes().filter(n=>S.dep?.[n.id]?.f>=10&&libre(n)&&!hubSieged(n.i,a.side)&&
      distance(a,n)<=hubRad(n)&&(l.k==='home'||l.from===n.i||distance(a,n)<3.5))
      .sort((x,y)=>distance(a,x)-distance(a,y));
  }
  function ravitailler(a){
    if(manuelle(a)||convsTo(a).length||foodDays(a)>seuil())return;
    const l=lineOf(a),besoin=armyFoodMax(a)-aFood(a);
    if(besoin<=0)return;
    for(const n of magasins(a,l)){
      const d=S.dep[n.id],q=Math.min(besoin,d.f,CONV_MAX);
      if(distance(a,n)<3.5){d.f-=q;a.food+=q;return}
      const c=sendConvoy(n.i,a,q);
      if(c){c.intendant130=true;return}
    }
  }
  function bilan(a){
    const l=lineOf(a),j=foodDays(a),c=convsTo(a),depot=magasins(a,l)[0];
    const niveau=j<1?4:l.k==='cut'?3:j<7?2:j<=seuil()?1:0;
    const statut=['Bien ravitaillée','Fragile','Sous tension','Isolée','Famine'][niveau];
    return {a,j,c,l,depot,niveau,statut};
  }
  function logistique(b,id,ordre){
    initLogi();
    hubInit();
    const liste=chefs().map(bilan).sort((a,b)=>b.niveau-a.niveau||a.j-b.j);
    const r=liste.find(t=>String(t.a.id)===id)||liste[0];
    if(!r)return {titre:'Intendance',detail:'Pas d’armée terrestre disponible.'};
    const {a,j,c,l,depot,niveau,statut}=r;
    const manuel=manuelle(a),ici=villes().find(n=>distance(a,n)<3.5&&libre(n));
    ordre('gestion',manuel?'Déléguer les vivres':'Prendre la main',manuel?'Remplace les consignes des dépôts':'Suspend les nouveaux envois automatiques',()=>{
      (deleguer().manuel??={})[a.id]=!manuel;
      for(const n of villes())if(S.dep?.[n.id]?.auto===a.id)delete S.dep[n.id].auto;
      if(manuel)ravitailler(a);
      return manuel?'L’intendant veille sur cette armée.':'Gestion directe. Ouvrez les registres pour donner vos ordres.';
    });
    if(ici&&!S.dep?.[ici.id])ordre('depot','Dépôt à '+ici.n,'30 or · entretien 2 or par mois',()=>
      window.intendance113(113,{id:ici.id,action:'depot'}).message);
    if(ici&&j<=seuil()&&b.requis?.[ici.id]!==mois()){
      const q=Math.min(armyFoodMax(a)-aFood(a),7*a.units.length);
      if(q>0)ordre('requisition','Réquisitionner','+'+Math.floor(q)+' vivres · ordre local −15',()=>{
        a.food+=q;
        S.ord??={};
        S.ord[ici.id]=Math.max(0,(S.ord[ici.id]??ordTarget(ici))-15);
        (deleguer().requis??={})[ici.id]=mois();
        return ici.n+' a fourni des vivres. Les habitants protestent.';
      });
    }
    const avis=c.length?'Un convoi vous rejoint. Évitez de l’éloigner de sa destination.':
      l.k==='cut'?'Repliez-vous vers un dépôt ou rouvrez la ligne.':l.k==='sea'?'Le soutien vient de la mer.':
      j>seuil()?'Aucune intervention nécessaire.':!depot?'Rapprochez-vous d’un magasin ou créez un dépôt en ville.':
      manuel?'Donnez un ordre dans les registres ou déléguez.':'Prochain envoi à la relève quotidienne.';
    return {titre:'Les lignes de ravitaillement',selection:String(a.id),niveau,jours:j,
      lignes:liste.map(t=>ligne(t.a.id,t.a.name,t.statut+'   ·   '+t.j+' jours   ·   '+(manuelle(t.a)?'Direct':'Délégué')+(t.c.length?'   ·   En route':''))),
      indicateurs:[indic('État',statut),indic('Vivres',j+' jours'),indic('Convois',c.length),indic('Saison',season())],
      detail:avis+'\n'+(depot?'Dépôt disponible · '+depot.n+' à '+Math.round(distance(a,depot))+' km. ':'')+
        'Seuil de départ · '+seuil()+' jours. En hiver, la production ralentit.',
      message:'Les envois partent du stock disponible. Aucun achat automatique. Le tracé et les interceptions dépendent du terrain.'};
  }

  // La politique fiscale ne touche qu'une province par clôture et respecte
  // les exemptions ainsi que toute réforme manuelle du mois en cours.
  function candidats(mode){
    return villes().filter(libre).map(n=>{
      const p=S.intendance113?.[ME()]?.local?.[n.id],stabilite=Math.round(S.ord?.[n.id]??ordTarget(n));
      const cible=stabilite<45?-1:mode==='revenu'&&stabilite>=70?1:0;
      return {n,p,stabilite,cible};
    }).filter(x=>x.p?.reforme!==mois()&&(x.p?.taux||0)!==x.cible)
      .sort((a,b)=>a.stabilite-b.stabilite||townIncome(b.n)-townIncome(a.n));
  }
  function conseil(b,id,ordre){
    const mode=b.mode||'direct',cible=candidats(mode)[0],provinces=villes();
    const crise=affaire(),choix=crise&&id!=='fisc';
    const depot=crise?.magasin&&S.dep?.[crise.ville];
    if(choix&&depot){
      const n=N[NI[crise.ville]],q=Math.min(150,Math.floor(hubCap(n)-depot.f));
      if(q>0)ordre('stocker','Préparer l’hiver','12 or · +'+q+' vivres au dépôt',()=>{
        if(or()<12)return 'Trésor insuffisant.';
        S.gold[ME()]-=12;depot.f+=q;regler(0);return 'Le dépôt a reçu ses provisions.';
      });
      if(depot.f>=75)ordre('distribuer','Aider les habitants','−75 vivres · ordre local +9',()=>{
        depot.f-=75;regler(9);return 'Les familles ont reçu leurs provisions.';
      });
      ordre('conserver','Conserver les stocks','Aucune dépense · aucun changement',()=>{
        regler(0);return 'Les réserves sont conservées.';
      });
    }else if(choix){
      ordre('aide','Ouvrir les greniers','35 or · ordre local +8',()=>{
        if(or()<35)return 'Trésor insuffisant.';
        S.gold[ME()]-=35;regler(8);return 'Les greniers ont ouvert. La population est rassurée.';
      });
      ordre('vente','Vendre les réserves','+25 or · ordre local −10',()=>{
        S.gold[ME()]+=25;regler(-10);return 'Les négociants ont acheté les réserves. La population proteste.';
      });
      ordre('laisser','Laisser faire le conseil','Aucune dépense · ordre local −2',()=>{
        regler(-2);return 'Le conseil a laissé les prix évoluer.';
      });
    }else{
      for(const [k,nom,desc] of [['paix','Préserver la paix','Allège sous 45 · taux normal ailleurs'],['revenu','Lever des recettes','Taux fort dès 70 · allège sous 45'],['direct','Reprendre la main','Conserve les taux · arrête les réformes']])
        if(k!==mode)ordre(k,nom,desc,()=>{deleguer().mode=k;return 'Instruction enregistrée · '+nom+'.'});
    }
    function regler(delta){
      S.ord??={};
      const n=N[NI[crise.ville]];
      if(n&&ownerN(n.i)===ME())S.ord[n.id]=Math.max(0,Math.min(100,(S.ord[n.id]??ordTarget(n))+delta));
      delete deleguer().crise;
    }
    const lignes=[ligne('fisc','L’intendant des provinces',({paix:'Paix civile',revenu:'Recettes',direct:'Gestion directe'})[mode]+'   ·   '+provinces.length+' provinces')];
    if(crise)lignes.unshift(ligne('crise',(depot?'L’hiver à ':'Le prix du pain à ')+N[NI[crise.ville]].n,'Décision à prendre avant la prochaine clôture'));
    const ville=crise&&N[NI[crise.ville]];
    return {titre:'Le conseil restreint',selection:choix?'crise':'fisc',lignes,
      indicateurs:[indic('Trésor',or()+' or'),indic('Villes',provinces.length),indic('Ordre fragile',provinces.filter(n=>(S.ord?.[n.id]??ordTarget(n))<45).length),indic('Dossiers',crise?1:0)],
      detail:choix&&depot?'Le dépôt de '+ville.n+' contient '+Math.floor(depot.f)+' vivres. Les habitants craignent les premières gelées.\nSans réponse, l’intendant conserve les stocks.':
        choix?'Les boulangers de '+ville.n+' réclament des réserves. Les marchands proposent de les acheter pour le compte du Trésor.\nSans réponse à la prochaine clôture, l’ordre baisse de 2.':
        'L’intendant ajuste une ville par mois, sans dépenser d’or. Un taux fort rapporte 20 % de plus mais réduit la cible d’ordre de 12. Un taux allégé fait l’inverse.\n'+
        (mode==='direct'?'Les taux restent sous votre contrôle.':cible?'Prochain dossier probable · '+cible.n.n+'.':'Aucune réforme nécessaire.')+
        '\n'+(b.rapport||'Les villes en siège ou bloquées sont écartées.')};
  }

  function affaire(){
    const c=lire().crise,n=c&&N[NI[c.ville]];
    return n&&ownerN(n.i)===ME()&&(!c.magasin||S.dep?.[n.id])?c:null;
  }
  // Un itinéraire rejoint parfois le point de route le plus proche du chef,
  // hors du rayon de livraison de 3,5 km. Finir à terre à vitesse normale.
  const rouler=moveConvoys;
  moveConvoys=function(dd){
    if(solo())for(const c of S.conv||[]){
      if(!c.intendant130||c.side!==ME()||c.legs.length)continue;
      const a=S.armies.find(a=>a.id===c.to&&!a.dead&&!a.ship&&a.side===c.side);
      if(!a)continue;
      const d=distance(a,c);
      if(d<3.5||d>8||brOnSeg(c.x,c.y,a.x,a.y))continue;
      const trajet=Array.from({length:Math.ceil((d-3)*4)},(_,i)=>{
        const t=(i+1)*.25/d;
        return {x:c.x+(a.x-c.x)*t,y:c.y+(a.y-c.y)*t,type:'terre',tf:1};
      });
      if(trajet.every(p=>isLand(p.x,p.y)))c.legs=trajet;
    }
    return rouler.apply(this,arguments);
  };
  const avant=daily;
  daily=function(){
    const r=avant.apply(this,arguments);
    if(solo()&&!S.over&&!S.cur&&S.dep)for(const a of chefs())ravitailler(a);
    return r;
  };
  window.cloture130=()=>{
    if(!solo()||S.over||lire().mois===mois())return;
    const b=deleguer();
    b.mois=mois();
    if(b.chartes){
      b.verse=marches(b).reduce((s,r)=>s+r.dividende,0);
      S.gold[ME()]+=b.verse;
      if(b.verse)log('Compagnies marchandes · '+b.verse+' or versés.');
    }
    if(b.mode&&b.mode!=='direct'){
      const x=candidats(b.mode)[0];
      if(x){
        const f=ME(),p=((S.intendance113??={})[f]??={local:{}});
        Object.assign(p.local[x.n.id]??={},{taux:x.cible,reforme:mois()});
        b.rapport='Dernière réforme · '+x.n.n+' · taux '+['allégé','normal','fort'][x.cible+1]+'.';
        log(b.rapport);
      }
    }
    if(b.crise){
      const n=N[NI[b.crise.ville]];
      if(!b.crise.magasin&&n&&ownerN(n.i)===ME()){
        S.ord??={};
        S.ord[n.id]=Math.max(0,(S.ord[n.id]??ordTarget(n))-2);
        log('Prix du pain · '+n.n+' perd 2 points d’ordre.');
      }
      delete b.crise;
    }
    if(mois()%6===1){
      const magasin=mois()%12===7;
      const n=villes().filter(n=>libre(n)&&(!magasin||S.dep?.[n.id])).sort((a,b)=>(S.ord?.[a.id]??ordTarget(a))-(S.ord?.[b.id]??ordTarget(b)))[0];
      if(n){
        b.crise={ville:n.id,magasin};
        log((magasin?'L’hiver à ':'Le prix du pain à ')+n.n+' · F8, Conseil.');
      }
    }
  };
  const classique=window.conseil120;
  let preuve,serie=0;
  window.conseil120=req=>{
    const v=req.volet,id=String(req.id||''),action=req.action||'';
    if(!req.strategie||![112,113,114].includes(v)){
      preuve=null;
      return classique(req);
    }
    if(!solo())return {titre:'Indisponible',message:'Couronne solo requise.'};
    function preparer(){
      const commandes=new Map(),actions=[];
      function ordre(id,nom,texte,agir){commandes.set(id,agir);actions.push({id,nom,texte})}
      const p=({112:conseil,113:logistique,114:commerce})[v](lire(),id,ordre);
      p.id=p.selection||'';p.actions=actions;
      return {p,commandes};
    }
    let {p,commandes}=preparer();
    if(action){
      const ok=preuve&&preuve.s===S&&preuve.f===ME()&&preuve.j===S.day&&preuve.v===v&&
        preuve.or===S.gold[ME()]&&preuve.id===id&&p.id===id&&preuve.numero===req.numero&&
        preuve.actions.includes(action)&&commandes.has(action)&&!S.over&&!S.cur&&!NAVQ.length;
      const message=ok?commandes.get(action)():'Ordre périmé. Relisez la décision.';
      p=preparer().p;
      p.message=message;
    }
    p.numero=--serie;
    preuve={s:S,f:ME(),j:S.day,v,or:S.gold[ME()],id:p.id,numero:p.numero,actions:p.actions.map(a=>a.id)};
    return p;
  };
  window.alerte130=()=>solo()&&affaire()?N[NI[lire().crise.ville]].n:'';
}
module.exports={installer};
