'use strict';

// À injecter dans la fermeture de 1607. Le bloc 162 conserve la maîtrise
// du barème, des dates, du classement et de la fin de campagne.
function installer() {
  let generation=0, signature=null;
  const actif=f=>butsOn()&&Object.hasOwn(BUTS,f);
  const aujourdHui=()=>Math.floor(S.day);

  // Cette lecture accompagne chaque pas. butsEtat est déjà mis en cache
  // par la simulation pour la journée. Les autres pays ne sont lus qu'en F3.
  function suivi(){
    const f=ME(),d=aujourdHui(),B=S.buts||{},F=S.over&&B.fin;
    const vide={actif:false,score:0,faits:0,alerte:false,fin:false,offre:false,libre:false,jours:-1,capitale:-1};
    if(!actif(f))return vide;
    const E=butsEtat(f),fin=!!S.over,libre=B.libre!=null;
    const offre=!!B.off&&B.off===d&&B.suite64!==B.off&&!libre&&!fin&&!butsPlusieurs()&&
      E.faits===5&&!S.auto&&!S.cur&&!NAVQ.length;
    const capitale=B.cap?.[f]!=null&&!fin?Math.max(0,B.cap[f]+BUTS_AN-d):-1;
    const jours=libre?-1:Math.max(0,BUTS_FIN-d);
    return {actif:true,score:F?.s?.[f]?.score??E.score,faits:E.faits,
      alerte:fin||offre||capitale>=0||(!libre&&jours<=30),fin,offre,libre,jours,capitale};
  }
  window.suivi64=suivi;

  function autorise(action,s,F){
    if(!s.actif||butsPlusieurs()||S.cur||NAVQ.length)return false;
    if(action==='libre')return s.fin&&!!F&&['triomphe','1713'].includes(F.raison);
    return s.offre&&(action==='conclure'||action==='poursuivre');
  }
  function agir(r,f,s,F){
    if(r.action===undefined)return {ok:true,avis:''};
    if(!signature||r.generation!==generation||signature.partie!==S||signature.f!==f||
       signature.jour!==S.day||signature.fin!==F||signature.offre!==s.offre||!autorise(r.action,s,F))
      return {ok:false,avis:'La situation a changé. Vérifiez les conditions de paix.'};
    signature=null;
    if(r.action==='libre'){
      // Utiliser le même acte que la fenêtre d'origine, y compris après
      // rechargement d'une archive où le bouton n'existe plus.
      butsEcran();
      const continuer=$('bLibre');
      if(!continuer)return {ok:false,avis:'La poursuite de cette campagne est indisponible.'};
      continuer.click();
      S.paused=true;
      return S.over?{ok:false,avis:'La partie reste arrêtée.'}:
        {ok:true,avis:'La partie continue sans échéance. Le verdict est conservé.'};
    }
    if($('bFin')||$('bSuite'))closeModal();
    S.paused=true;
    if(r.action==='conclure'){
      butsFinir('triomphe');
      return {ok:true,avis:''};
    }
    // B.off est la date de l'offre, pas la preuve qu'elle a été refusée.
    // Conserver le choix si la partie est reprise le même jour.
    S.buts.suite64=S.buts.off;
    log('Vous continuez jusqu’à la paix de 1713.');
    return {ok:true,avis:'La campagne se poursuit jusqu’à la paix d’Utrecht.'};
  }

  function objectifs(f,E,B){
    return E.o.map(({o,p,t},i)=>{
      const lieux=(o.ids||[]).filter(id=>NI[id]!=null)
        .map(id=>({id,nom:N[NI[id]].n,tenu:ownerN(NI[id])===f}));
      // Arrondir le total une seule fois comme butsEtat. C'est le nouveau
      // total si ce seul but était rempli, toutes choses égales par ailleurs.
      const potentiel=Math.round(E.o.reduce((v,e,k)=>v+20*(i===k?1:e.p),0));
      return {id:o.id,nom:o.n,texte:o.d,type:o.k,part:p,progression:t,points:Math.round(20*p),
        potentiel,atteint:B.ok?.[f]?.[o.id]??-1,lieux};
    });
  }
  function detail(f){
    const B=S.buts||{},E=butsEtat(f),s=suivi(),F=S.over?B.fin:null;
    const verdict=(p,k)=>BUTS_V[F?.s?.[k]?.v||butsVerdict(p)][0];
    const rangs=butsRang().map(({k,score})=>{
      const points=F?.s?.[k]?.score??score;
      return {pays:k,nom:sideName(k),score:points,faits:butsEtat(k).faits,
        verdict:verdict(points,k),couleur:BNW_P[k].c};
    }).sort((a,b)=>b.score-a.score);
    const c=capOf(f),d=aujourdHui(),memoire=B.finLibre?.s?.[f];
    const archive=memoire?{score:memoire.score,date:B.finLibre.d,verdict:BUTS_V[memoire.v][0]}:null;
    const courbe=(B.h||[]).map(h=>({annee:h.y,scores:h.s}));
    const echeance=B.cap?.[f]!=null?B.cap[f]+BUTS_AN:-1;
    signature={partie:S,f,jour:S.day,fin:F,offre:s.offre};
    return {...s,generation:++generation,pays:f,nom:sideName(f),jour:d,
      objectifs:objectifs(f,E,B),rangs,courbe,archive,
      seuils:BUTS_SEUILS.map(([points,v])=>({points,nom:BUTS_V[v][0]})),
      terme:BUTS_FIN,prochain:(Math.floor(d/30)+1)*30,annee:BUTS_AN,
      rang:rangs.findIndex(x=>x.pays===f)+1,verdict:verdict(s.score,f),
      raison:F?.raison||'',titre:F?butsTitre(F,f):'',vainqueur:F?.par?sideName(F.par):'',
      bilan:BUTS[f].fin,cloture:F?.d??-1,poursuite:autorise('libre',s,F),
      siege:N[c]?.n||'',ville:N[c]?.id||'',echeance,
      forces:{lieux:N.filter(n=>ownerN(n.i)===f).length,origine:N.filter(n=>n.o0===f).length,
        amerique:butsEtab(f,'amerique'),commerce:butsCommerce(f),navires:butsNavires(f),
        traites:butsTraites(f),or:Math.round(S.gold[f]||0)}};
  }
  window.buts64=(r={})=>{
    const f=ME();
    if(!actif(f))return {actif:false,ok:false,avis:'Aucun but défini pour ce pays.'};
    const resultat=agir(r,f,suivi(),S.over?S.buts?.fin:null);
    return {...detail(f),...resultat};
  };
}
module.exports={installer};
