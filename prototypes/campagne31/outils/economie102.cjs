'use strict';
// Chargé en mémoire avec la campagne Godot. Aucun crédit n'est ajouté au
// trésor. Les ventes conservent le barème colonial du bloc 162.
function installer(){
  const montant=x=>Number.isFinite(x)?x:0;
  const arrondir=x=>Math.round(x*10)/10;
  // On annote le relevé de vente lors de sa clôture seulement. Ce relevé
  // est déjà conservé douze mois dans les sauvegardes de la campagne.
  window.recettes102=(s,d)=>{
    const b=S.marches22?.jour===d&&S.marches22.pays[s];
    return b&&!mpdOn(s)?[montant(b.droits),montant(b.redevances)]:null;
  };
  window.comptes102=(s=ME())=>{
    const h=S.com?.hist?.[s]||[];
    let mois=0,ventes=0,droits=0,redevances=0,argent=0;
    for(const m of h.slice(-12)){
      // Une ancienne archive ne contient pas les droits de ces mois.
      // Ne pas les extrapoler en multipliant le dernier mois connu.
      if(!Array.isArray(m?.marches102))continue;
      mois++;droits+=montant(m.marches102[0]);redevances+=montant(m.marches102[1]);
      for(const [k,v] of Object.entries(m.r||{})){
        ventes+=montant(v);if(k==='argent')argent+=montant(v);
      }
    }
    return {mois,ventes:arrondir(ventes),droits,redevances,total:arrondir(ventes+droits+redevances),
      argent:arrondir(argent),amerique:N.filter(n=>!n.col&&ownerN(n.i)===s&&comAmer(n)).length};
  };
  // Un convoi déjà encaissé entre dans l'estimation annuelle du bloc 165.
  // Son prochain passage n'est pas garanti. Une couronne en déficit courant
  // garde trois règlements d'avance avant toute nouvelle dépense facultative.
  // Un budget ordinaire équilibré ne change aucune décision.
  window.reserve102=s=>{
    if(!eqeOn()||isHuman(s)||!isMajor(s))return 0;
    const b=income(s);
    return 3*Math.max(0,b.up-b.inc);
  };
  // Les transports et les commandes en chantier mobilisent eux aussi
  // la capacité des ports. Les prises ne sont jamais supprimées.
  window.chantier120=(s,t)=>{
    if(!eqeOn()||isHuman(s)||!isMajor(s))return true;
    const places=N.filter(n=>n.port&&!n.col&&ownerN(n.i)===s).length;
    const charge=S.fleets.reduce((n,f)=>n+(f.side===s&&!f.dead?shipsN(f):0),0);
    const files=Object.values(S.fq||{}).filter(q=>q?.side===s);
    const commandes=files.reduce((n,q)=>n+q.n,0);
    const capacite=Math.min(170,Math.max(30,places*2*BATCH));
    const entretien=BATCH*SHIP[t].up+files.reduce((n,q)=>n+q.n*SHIP[q.t].up,0);
    return charge+commandes+BATCH<=capacite &&
      S.gold[s]-SHIP[t].cost*BATCH>=window.reserve102(s)+3*entretien;
  };
  const lever=aiAfford;
  aiAfford=function(s,t){
    return lever.apply(this,arguments)&&S.gold[s]-UT[t].cost>=window.reserve102(s);
  };
}
function preparer(html){
  function ajuster(cle,contenu){
    if(html.indexOf(cle)<0||html.indexOf(cle)!==html.lastIndexOf(cle))
      throw Error('Campagne incompatible avec les comptes de 1607. Repère '+cle.slice(0,46));
    html=html.replace(cle,()=>contenu);
  }
  const achats='S.gold[side]-=SHIP[t].cost*BATCH;S.fq[n.id]={t,d:SHIP[t].d,n:BATCH,side}';
  ajuster(achats,'if(S.gold[side]-SHIP[t].cost*BATCH>=window.reserve102(side)&&window.chantier120(side,t)){'+achats+'}');
  // Une paix peut clore plusieurs conflits liés. L'itération de iaMois porte
  // sur les clés de début de mois, dont certaines ont alors déjà disparu.
  ajuster('for(const k of Object.keys(I.g))try{iaRevue(I.g[k])}',
    'for(const k of Object.keys(I.g))try{if(I.g[k])iaRevue(I.g[k])}');
  ajuster('H.push({d:Math.floor(S.day),r:C.rev[s]||{}})',
    'H.push({d:Math.floor(S.day),r:C.rev[s]||{},marches102:window.recettes102(s,Math.floor(S.day))})');
  const depart='/* ================= BOUCLE';
  ajuster(depart,'('+installer+')();\n'+depart);
  return html;
}
module.exports={preparer};
