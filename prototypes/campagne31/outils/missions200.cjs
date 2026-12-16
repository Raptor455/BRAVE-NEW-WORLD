'use strict';
// Exécuté dans la fermeture de campagne. L'état sérialisé ne garde ni objet
// d'armée ni fonction, uniquement les consignes et la dernière décision.
function installer(){
  const sites=window.controle190.secondaires;
  const lieux=new Map(sites.map(n=>[n.id,n]));
  const secteurs=new Map();
  for(const n of sites){
    if(!secteurs.has(n.region))secteurs.set(n.region,[]);
    secteurs.get(n.region).push(n);
  }
  // Le nom de province figure tel quel dans les missions sauvegardées.
  const provinces=new Map();
  for(const n of window.europe240?.secondaires||[]){
    if(!['ang','esp','por','hol'].includes(n.origine))continue;
    if(!provinces.has(n.province))provinces.set(n.province,[]);
    provinces.get(n.province).push(n);
    lieux.set(n.id,n);
  }
  const nationale=(side,nom)=>provinces.get(nom)?.[0].origine===side;
  const seine=sites.filter(n=>n.pont&&n.bien==='Seine');
  const distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
  const terrestre=a=>a&&!a.dead&&!a.g&&!a.ship&&!a.bande&&a.units?.length;
  const disponible=a=>!a.mut&&!a.camp&&!a.decamp&&(!a.inG||a.side===ME());
  const manuel=a=>{if(S.missions200)delete S.missions200[a.id]};
  const stop=a=>{a.legs=[];a.target=null};
  const memeTrajet=(a,m)=>{
    const n=lieux.get(m.cible);
    return n&&a.legs.length&&distance(a.legs.at(-1),n)<.2;
  };
  function etat(){
    const resultat={};
    for(const [id,m] of Object.entries(S.missions200||{})){
      const a=S.armies.find(u=>u.id===Number(id));
      if(!terrestre(a)||a.side!==ME()||(a.legs.length&&!memeTrajet(a,m))){
        delete S.missions200[id];
        continue;
      }
      resultat[id]={action:m.action,region:m.region,cible:m.cible,raison:m.raison,etat:m.etat};
    }
    return resultat;
  }
  function envoyer(a,n){
    const z=view.s;
    try{
      view.s=8;
      const {direct,sortie}=window.route200(a,{x:n.x,y:n.y,i:null},n.id);
      if(!direct?.legs.length||distance(direct.legs.at(-1),n)>.2)return false;
      const p=sortie?.p||n;
      if(!order(a,p.x,p.y,null))return false;
      if(sortie)a.legs.push(...sortie.fin);
      return true;
    }finally{view.s=z}
  }
  // Compter uniquement les détachements du même camp. La décision prise
  // pour une armée est aussitôt visible pour la suivante.
  const hommes=a=>a.units.reduce((s,u)=>s+u.men,0);
  function reservations(a,ia){
    const affectations=new Map();
    for(const u of S.armies){
      if(u.id===a.id||u.side!==a.side||!terrestre(u)||!disponible(u))continue;
      const m=(ia?S.ia200:S.missions200)?.[u.id];
      if(!m?.cible||(u.legs.length&&!memeTrajet(u,m)))continue;
      affectations.set(m.cible,(affectations.get(m.cible)||0)+hommes(u));
    }
    return affectations;
  }
  function candidats(a,m,controle,ia){
    const propositions=[],effectif=hommes(a),lignes=m.action==='rouvrir';
    const possibles=ia?window.controle190.prochesDe(a.x,a.y,90):m.action==='seine'?seine:
      nationale(a.side,m.region)?provinces.get(m.region):secteurs.get(m.region)||[];
    if(!possibles.length)return [];
    const affectations=reservations(a,ia);
    for(const n of possibles){
      const d=distance(a,n);
      const l=controle[n.id],ami=l.pays===a.side;
      // Une coupure est mesurée en lieux privés de leur dernier accès.
      const gain=l.priorite||0;
      if(lignes&&(!gain||!(l.occupe||l.attaque)))continue;
      const impact=ia?(a.side==='fra'?gain:l.impact||0):0;
      if(ia&&!(n.fort||n.pont||impact))continue;
      let priorite,raison;
      if(ami&&l.attaque&&m.action!=='reprendre'){
        priorite=5;raison='Secourir une garnison assiégée';
      }else if(!ami&&atWar(a.side,l.pays)&&(a.side===(n.origine||'fra')||atWar(a.side,n.origine||'fra'))){
        if(effectif<=l.garnison)continue;
        if(m.action==='defendre'&&!l.occupe)continue;
        priorite=n.fort?4:n.pont?3:2;
        raison=n.fort?(l.occupe?'Reprendre une place forte occupée':'Investir une place forte'):
          n.pont?'Rétablir le contrôle du passage':'Libérer une localité occupée';
      }else if(!ia&&!lignes&&ami&&m.action!=='reprendre'&&(n.fort||n.pont)){
        priorite=1;raison=n.fort?'Garder une place forte':n.origine?'Garder un passage':'Protéger le passage de la Seine';
      }else continue;
      const souverain=ownerAt(n.x,n.y);
      if(souverain&&souverain!==a.side&&!atWar(a.side,souverain))continue;
      if(!isLand(n.x,n.y)||!exKnown(a.side,n.x,n.y))continue;
      const engages=affectations.get(n.id)||0;
      const soutien=engages>0&&ami&&l.attaque&&l.pression>l.garnison+engages;
      if(soutien)raison='Appuyer une garnison débordée';
      // S'il existe une autre cible utile, la servir avant de doubler une
      // mission déjà couverte. Le premier général maintient son mandat.
      const doublon=engages>0&&!soutien&&n.id!==m.cible;
      if(lignes)raison='Rétablir les vivres pour '+gain+(gain===1?' lieu isolé':' lieux isolés');
      // Entre deux coupures, le général sert d’abord le plus grand réseau
      // sans répéter un ordre déjà couvert par une autre armée.
      const bonus=Math.min(impact,6)*5000;
      const score=bonus+priorite*10000+(n.id===m.cible?2000:0)-
        (doublon?(ia?80000:45000):0)+(n.fort?350:0)-d;
      propositions.push({n,raison,score,d,gain:lignes&&!doublon?gain:0});
    }
    return propositions.sort((u,v)=>v.gain-u.gain||v.score-u.score||u.n.id.localeCompare(v.n.id));
  }
  function decider(a,m,controle,ia=false){
    if(!disponible(a)){
      m.etat='En attente';m.raison='Armée indisponible';return;
    }
    const choix=candidats(a,m,controle,ia);
    for(const {n,raison,d} of choix.slice(0,3)){
      const enPlace=d<=1;
      if(enPlace){
        if(memeTrajet(a,m))stop(a);
      }else if(!(n.id===m.cible&&memeTrajet(a,m))&&!envoyer(a,n))continue;
      Object.assign(m,{cible:n.id,raison,etat:enPlace?'Sur place':'En marche'});
      return;
    }
    if(memeTrajet(a,m))stop(a);
    Object.assign(m,{cible:'',raison:choix.length?'Aucun passage ouvert':
      m.action==='rouvrir'?'Aucune coupure à lever dans la région':
      m.action==='reprendre'?'Aucune cible à reprendre':'Aucune place accessible',etat:choix.length?'En attente':'Veille'});
  }
  function action(req,chefs){
    const a=S.armies.find(u=>u.id===req.id);
    if(!terrestre(a)||!chefs.includes(req.id)||a.side!==ME())return {refus:'Commandement indisponible.'};
    const avant=S.missions200?.[a.id];
    if(req.action==='annuler'){
      if(!avant)return {refus:'Aucune mission à suspendre.'};
      if(memeTrajet(a,avant))stop(a);
      manuel(a);
      return {message200:'Commandement manuel rétabli.'};
    }
    const europe=nationale(a.side,req.region);
    if(!['defendre','reprendre','rouvrir','seine'].includes(req.action)||
      (a.side==='fra'?(req.action==='seine'?req.region!=='seine':!secteurs.has(req.region)):
        req.action==='seine'||!europe))
      return {refus:'Objectif de campagne inconnu.'};
    if(!disponible(a))return {refus:'Armée indisponible.'};
    if(a.legs.length&&(!avant||!memeTrajet(a,avant)))return {refus:'Ordonnez d’abord une halte.'};
    S.missions200??={};
    const m={action:req.action,region:req.region,cible:avant?.cible||'',etat:'',raison:''};
    decider(a,m,(europe?window.europe240:window.controle190).etat().lieux);
    S.missions200[a.id]=m;
    return {message200:a.name+' · '+m.etat+' · '+(lieux.get(m.cible)?.nom||m.raison)};
  }
  function jour(synthese){
    etat();
    let controle=synthese?.lieux,europe;
    const situation=()=>controle??=window.controle190.etat().lieux;
    const ia={};
    S.ia200??={};
    for(const a of S.armies){
      if(!terrestre(a))continue;
      if(a.side===ME()){
        const m=S.missions200?.[a.id];
        if(m)decider(a,m,nationale(a.side,m.region)?(europe??=window.europe240.etat().lieux):situation());
        continue;
      }
      if(!aiRun(a.side))continue;
      const m=S.ia200[a.id]||{cible:'',action:'intervenir'};
      // Respecter les décisions de la campagne principale et les ordres navals.
      if(a.legs.length&&!memeTrajet(a,m))continue;
      if(!disponible(a))continue;
      const guerre=a.side==='fra'?sidesList().some(o=>o!=='fra'&&atWar('fra',o)):atWar(a.side,'fra');
      if(!guerre){
        if(memeTrajet(a,m))stop(a);
        continue;
      }
      if(!window.controle190.prochesDe(a.x,a.y,90).length)continue;
      decider(a,m,situation(),true);
      if(m.cible)ia[a.id]=S.ia200[a.id]=m;
    }
    S.ia200=ia;
  }
  window.missions200={jour,action,etat,manuel};
}
module.exports={installer};
