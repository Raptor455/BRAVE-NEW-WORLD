'use strict';

// Sérialisé dans la fermeture de la campagne par connecter(). La fenêtre Godot
// ne reçoit que des chiffres accessibles au joueur et des numéros d'actes.
// Les débits et la validation restent du côté du jeu. La référence web
// emploie encore les comptes et tarifs précalculés ici.
function installer() {
  // Comme dans les fenêtres d'origine, la demande d'un invité est transmise
  // à l'hôte. Seul l'hôte applique l'acte et déduit le pays de la connexion.
  const acheminer=(k,appliquer)=>(f,ordre)=>{
    if(MP.role==='guest'){
      if(!MP.ready||MP.hold||!MP.base||MP.pending.some(o=>o.cmd?.k===k))return false;
      mpGuestDiff({k,...ordre});
      return 'transmis';
    }
    const ok=appliquer(f,ordre);
    if(ok&&MP.role==='host')mpKfSoon(0);
    return ok;
  };
  const M={...marches22,decider:acheminer('marches22',marches22.decider)};
  const C={...conseil30,decider:acheminer('conseil30',conseil30.decider)};
  const D={...cours23,decision:acheminer('cours23',cours23.decision)};
  const date=d=>{
    const t=cal(Math.floor(d));
    return (t.dm===1?'1er':t.dm)+' '+MONTHS[t.mo].toLowerCase()+' '+t.year;
  };
  const num=n=>n.toLocaleString('fr-FR',{maximumFractionDigits:1});
  const signe=n=>(n>0?'+':'')+num(n);
  const ville=id=>N[NI[id]]?.n||'—';
  const ligne=(nom,valeur,alerte=false,jauge=-1)=>({nom,valeur:String(valeur),alerte,jauge});
  const barre=(nom,q,alerte=false)=>ligne(nom,q+' / 100',alerte,q);
  let generation=0, catalogue=[], partie, pays, jour;

  // Réévaluer à la signature. Une réponse antérieure à une reprise, une
  // dépense ou un changement de jour ne peut pas resservir.
  function retrouver(n,r,f) {
    if(r.generation!==generation||partie!==S||pays!==f||jour!==S.day)return;
    if(Number.isInteger(n))return catalogue[n];
  }
  function signer(r,f) {
    if(r.acte===undefined)return {avis:'',ok:true};
    const a=retrouver(r.acte,r,f);
    if(!a||a.cle!==r.confirmer)
      return {avis:'Signature absente ou périmée. Vérifiez les conditions de la décision.',ok:false};
    const ok=a.executer();
    if(ok&&typeof ok.ok==='boolean'&&typeof ok.avis==='string')return ok;
    if(ok==='transmis')return {ok:true,transmis:true,avis:'Demande transmise à l’hôte. Rouvrez le Conseil pour vérifier sa décision.'};
    return {ok,avis:ok?a.nom+' · décision enregistrée.':'Décision refusée. Vérifiez la date, le trésor et la situation.'};
  }
  function acte(nom,effet,cout,raison,executer,prevoir,confirmation) {
    const cle=confirmation&&!raison?[generation,pays,catalogue.length].join('/'):undefined;
    const numero=raison?-1:catalogue.push({nom,executer,prevoir,cle})-1;
    return {nom,effet,cout,raison,numero,...(cle?{confirmation:{...confirmation,cle}}:{})};
  }

  // Les échanges et les revenus de la carte sont calculés par le moteur.
  // Godot reçoit les flux avant consommation, le calendrier des contrats
  // du seul joueur et les données physiques de ses propres armées.
  const natif=()=>window.bnwNatif55===true;
  const compteBrut=({I})=>({recettes:I.inc,charges:I.up});
  const flux=v=>({id:v.id,besoin:v.besoin,prod:v.prod,depart:v.depart,recu:v.recu,vendu:v.vendu,
    grenier:!!bl(v.id,'gre'),siege:v.sousSiege,rendement:v.rendement});
  function intendance(f,x,T) {
    const traites=Object.values(S.cours23?.traites||{}).filter(t=>t.a===f||t.b===f)
      .map(t=>({propose:t.a===f,fin:t.fin,mois:t.mois,aide:t.aide,pret:t.pret,reste:t.reste,emprunt:!!t.emprunt}));
    return {jour:S.day,traites,tarifs:M.prixTravaux,prix:M.base,biens:M.biens,vivres:FOOD_DAYS,
      lois:x.lois,ordres:x.ordres,marche:x.marche,modes:C.campagnes,acte:x.actes.armee??-1,
      livraison:x.train?{id:String(x.train.id),mois:x.train.m}:null,
      convois:T.convois.map(({jours,valeur,risque})=>({jours,valeur,risque}))};
  }
  function finances(f,A,choix,d,R,T) {
    const b=R.pays[f];
    const edits=Object.entries(M.edits).map(([edit,e])=>{
      const actuel=edit===choix.edit;
      const essai=actuel?R:M.calcul(d,{...A,choix:{...A.choix,[f]:{...choix,edit}}});
      const q=essai.pays[f], compte=actuel?T:M.compte(f,essai);
      const a=acte(e.nom,e.texte,0,actuel?'Édit en vigueur':'',()=>M.decider(f,{action:'edit',valeur:edit}));
      if(natif())return {...a,edit,actuel,...compteBrut(compte),grains:q.stock[0],besoin:q.besoin[0]};
      return {...a,edit,solde:compte.solde,reserve:q.besoin[0]?q.stock[0]/q.besoin[0]:null,actuel};
    });
    if(natif())return {edits,...compteBrut(T),droits:b.droits,aides:b.aide,gouvernement:T.I.gouvernement||0};
    // Le graphique suit le trésor disponible en pièces entières. Les fractions restent dans la simulation.
    const horizon=T.engagements.map((q,i)=>Math.trunc(T.or+i*(T.I.inc-T.I.up)+q));
    const probable=horizon.map((q,i)=>q+T.convois.reduce((v,c)=>v+(!c.risque&&c.jours<=30*i?c.valeur:0),0));
    return {edits,horizon,probable,recettes:T.I.inc,charges:T.I.up,traites:T.engagements[1],
      droits:b.droits,aides:b.aide,ateliers:b.redevances-b.entretien,gouvernement:T.I.gouvernement||0,
      denrees:M.biens.map((nom,i)=>({nom,prix:b.cours[i],prod:b.prod[i],besoin:b.besoin[i],
        stock:b.stock[i],manque:b.manque[i]}))};
  }

  function marches(f,A,choix,d,R) {
    const V=Object.values(R.villes).filter(v=>v.side===f);
    if(!natif())V.sort((u,v)=>v.manque[0]-u.manque[0]||u.stock[0]/u.besoin[0]-v.stock[0]/v.besoin[0]||v.perte-u.perte);
    return V.map(v=>{
      const id=v.id,nom=ville(id), n=comNode(id), priorite=choix.priorite===id;
      const chantier=A.chantiers[id];
      const etat=v.sousSiege?'Siège':v.blocus?'Blocus':n.port?'Port ouvert':'Marché intérieur';
      const nomChantier=!natif()&&chantier?M.travaux[chantier.g]+(chantier.fin>S.day?' dès le '+date(chantier.fin):' en service'):'';
      // Le calcul se fait seulement à la demande sur le registre du mois,
      // avec le même moteur d'échanges que la clôture et sans débit.
      function prevoir(g) {
        const test=g===undefined?
          {...A,choix:{...A.choix,[f]:{...choix,priorite:priorite?null:id}}}:
          {...A,chantiers:{...A.chantiers,[id]:{g,fin:d}}};
        const essai=M.calcul(d,test);
        if(natif())return {ville:flux(essai.villes[id]),...compteBrut(M.compte(f,essai))};
        return {ville:essai.villes[id],solde:M.compte(f,essai).solde};
      }
      const actes=[acte(priorite?'Retirer la priorité':'Donner la priorité',
        priorite?'Rétablir les objectifs de réserve et les capacités de transport ordinaires.':
          'Réserves visées et capacité de transport accrues.'+(choix.priorite?' Remplace '+ville(choix.priorite)+'.':' Une seule ville prioritaire.'),
        0,'',()=>M.decider(f,{action:'priorite',id}),()=>prevoir())];
      if(!chantier)M.travaux.forEach((nom,g)=>{
        const prix=M.prixTravaux[g];
        actes.push(acte(nom,M.biens[g]+' +55 % dès la clôture. Entretien de 1 or par mois, redevance de 2 or si les besoins en grains sont couverts et la ville hors siège.',
          natif()?undefined:prix,natif()?'':v.sousSiege?'Ville assiégée.':S.gold[f]<prix?'Trésor insuffisant.':'',
          ()=>M.decider(f,{action:'batir',id,g}),()=>prevoir(g)));
      });
      if(natif())return {...flux(v),nom,region:regOf(n)||'',etat,priorite,actes,
        travaux:chantier?{nom:M.travaux[chantier.g],fin:chantier.fin}:null};
      return {id,nom,region:regOf(n)||'',etat,priorite,chantier:nomChantier,actes,perte:v.perte,
        ordre:v.ordre,rendement:v.rendement,stock:v.stock,prix:v.prix,besoin:v.besoin,manque:v.manque,
        prod:v.prod,depart:v.depart,recu:v.recu,vendu:v.vendu,perdu:v.perdu};
    });
  }

  function echanges(f,R) {
    return R.liens.filter(([a,z])=>R.villes[a].side===f||R.villes[z].side===f)
      .sort((a,b)=>b[3]*b[4]-a[3]*a[4]).map(([a,z,g,q,p,eau])=>({
        de:ville(a),vers:ville(z),bien:M.biens[g],lots:q,prix:p,
        voie:eau?(comNode(a).port&&comNode(z).port?'Cabotage':'Terre et mer'):'Terre',
        sens:R.villes[a].side!==f?'Entrée':R.villes[z].side!==f?'Sortie':'Intérieur',
        id:R.villes[z].side===f?z:a
      }));
  }

  // deUnion() initialise deux registres à la première consultation (bloc 166).
  // Une projection doit rester sans effet, y compris sur une ancienne sauvegarde.
  function projection(lire) {
    const avant=S;
    try {
      S={...avant,de:structuredClone(avant.de),ia:structuredClone(avant.ia),relD:{...avant.relD}};
      return lire();
    } finally { S=avant; }
  }

  // Une guerre rompt aussi un éventuel crédit. Le bloc 171 prélève
  // immédiatement le montant disponible et note tout défaut de paiement.
  function rupture(f,b) {
    const t=D.traite(f,b);
    if(!t)return {debit:0,texte:''};
    const dette=(t.emprunt?t.a:t.b)===f?t.reste:0;
    const debit=Math.min(dette,Math.max(0,Math.floor(S.gold[f])));
    const consequence=dette?' Remboursement de '+num(debit)+' or sur '+num(dette)+
      ' or dus.'+(dette>debit?' Défaut de paiement et crédit suspendu cinq ans.':''):
      t.reste?' La dette de '+num(t.reste)+' or envers vous sera annulée.':'';
    return {debit,texte:'Le traité avec '+deLe(b)+' prendra fin.'+consequence};
  }

  // Présenter les mêmes choix que la fenêtre « Puissances » (166).
  // Les montants de paix sont des offres distinctes du catalogue. Le client ne
  // fournit jamais un pays, une somme, un prix de rupture ou un résultat.
  function politique(f,b) {
    const k=relKey(f,b),j=deJour(),r=relOf(f,b),registre=deState(),union=registre.un[k];
    const nom=sideName(b),neutre=D.neutre(f,b),t=D.traite(f,b),fin=deTreve(f,b);
    const attente=S.pwCd?.[k]>S.day?'Prochaine démarche le '+date(S.pwCd[k])+'.':'';
    const mefiance=registre.mef[f]||0,rep=S.dv?.rep??50;
    const partenaire=dePart(b),guerre=r==='guerre',m=registre.m[k];
    const titre=union?union.n:neutre?'Neutralité mutuelle':deMaj(PW_REL[r]||r);
    const sous=guerre&&m?'Guerre ouverte le '+date(m.d):partenaire?'Même couronne que '+deLe(partenaire):
      mefiance>j?'Les cours se méfient de vous jusqu’au '+date(mefiance):'Relations avec '+deLe(b);
    const forces=x=>num(Math.round(pwForce(x)));
    const lignes=[barre('Notre réputation',Math.round(rep),rep<30),
      ligne('Forces · nous / eux',forces(f)+' / '+forces(b)),
      ligne('Trêve',fin?'Jusqu’au '+date(fin):'Aucune'),
      ligne('Traité en cours',t?date(t.fin):'Aucun')];
    const actes=[],paix=[];
    const q={titre,sous,lignes,actes,paix,relation:r,reputation:rep,note:''};
    const ajouter=(k,nom,effet,raison,details,alerte=false,cout=0)=>{
      actes.push({k,nom,effet,cout,raison,confirmation:{details,alerte}});
    };
    if(!deOn()||!isMajor(b)||!iaVilles(b).length||pwLocked(f,b)||MP.role||isHuman(b)){
      q.note='Les démarches entre puissances sont réservées à la campagne locale contre l’ordinateur.';
      return q;
    }
    if(union||neutre){
      q.note=union?'Les deux couronnes ont le même roi. Les guerres et les paix sont communes.':
        'Le traité de neutralité interdit une déclaration de guerre et une alliance. Sa dénonciation se fait dans l’onglet Traités.';
      return q;
    }
    // Les offres spontanées de l’ordinateur ne prévoient pas de cession
    // ni de paiement (blocs 021 et 161). Le moteur reste l’auteur de la réponse.
    const i=(S.pwOff||[]).findIndex(o=>o.to===f&&o.from===b&&o.until>j&&!o.t&&
      (o.k==='paix'&&guerre||o.k==='allie'&&r==='paix'||o.k==='appel'&&!guerre&&isMajor(o.vs)));
    if(i>=0&&S.pwOff[i].k==='appel'){
      const o=S.pwOff[i],vs=o.vs,limite='Répondre avant le '+date(o.until)+'.';
      const admissible=(r==='allie'||o.ligue&&D.defendre(vs,b).includes(f))&&!D.neutre(f,vs)&&
        atWar(b,vs)&&!atWar(f,vs)&&!deUnion(f,vs);
      const alliance=r==='allie'?'L’alliance sera rompue. ':'';
      const ligue=o.ligue?'Vous quitterez la ligue. ':'';
      const aide='Entrée en guerre contre '+deLe(vs)+' aux côtés '+deDe(b)+'.';
      const {debit,texte}=rupture(f,vs);
      const appuis=deRenforts(f,vs).map(sideName).join(', ')||'Aucun';
      ajouter('secourir','Répondre à l’appel',aide+' '+limite,admissible?'':'Intervention devenue impossible.',
        [aide,'Renforts adverses prévus · '+appuis+'. Les échanges cessent avec '+deLe(vs)+'.',texte,limite].filter(Boolean),true,debit);
      ajouter('decliner','Refuser le secours',alliance+ligue+'Réputation −5.','',[
        'Vous refusez d’intervenir contre '+deLe(vs)+'. '+alliance+ligue,
        'Réputation '+num(rep)+' → '+num(Math.max(0,rep-5))+'. La cour perd confiance en vous.',limite],true);
      q.offre=i;
      q.adversaire=vs;
    }else if(i>=0){
      const o=S.pwOff[i],nature=guerre?'de paix':'d’alliance',limite='Répondre avant le '+date(o.until)+'.';
      const effet=guerre?'Chacun garde ses territoires. Trêve de cinq ans.':'Une alliance engage à porter secours à l’autre couronne.';
      ajouter('accepter','Accepter l’offre '+nature,limite+' '+effet,'',[effet,limite]);
      ajouter('refuser','Refuser l’offre '+nature,'Votre situation diplomatique reste inchangée.','',
        ['La proposition '+nature+' sera retirée.',limite]);
      q.offre=i;
    }
    if(guerre){
      const w=iaRec(f,b);
      if(w){
        const nosButs=w.a===f?w.ba:w.bb,leursButs=w.a===f?w.bb:w.ba;
        lignes.push(ligne('Nos objectifs',iaNoms(nosButs)||'Aucun'),ligne('Leurs objectifs',iaNoms(leursButs)||'Aucun'));
      }
      q.note=(m?'Origine de la guerre · '+m.t+'. ':'')+'Chacun garde les villes qu’il tient. Si la paix est signée, une trêve de cinq ans commence.';
      const plafond=x=>Math.max(0,Math.min(1000,Math.floor((S.gold[x]||0)/100)*100));
      for(let or=-plafond(b);or<=plafond(f);or+=100){
        const avis=deJuge(b,f,{c:{},or});
        const montant=or>0?'Nous versons '+num(or)+' or':or<0?'Nous recevons '+num(-or)+' or':'Sans indemnité';
        const texte=avis.ok?'La cour accepterait cette offre.':'La cour refuserait cette offre.';
        const details=[montant+' en cas d’accord. Chacun garde ses villes.','Une trêve de cinq ans suivra la paix.',
          texte+' Nouvelle démarche possible le '+date(j+30)+', même en cas de refus.'];
        paix.push({k:'paix',nom:'Proposer la paix',effet:texte+' Nouvelle démarche dans 30 jours, même en cas de refus.',
          cout:Math.max(0,or),or,montant,raison:attente,acceptation:avis.ok,score:signe(Math.round(avis.score)),
          arguments:avis.L.filter(x=>Math.abs(x[1])>=.5).map(([t,v])=>[t,signe(Math.round(v))]),
          confirmation:{details,alerte:!avis.ok}});
      }
      return q;
    }
    const c=deCout(f,b),allies=deRenforts(f,b);
    const appuis=allies.map(sideName).join(', ')||'Aucun';
    const motif=deMaj(c.t)+'.',perte=c.rep?'Réputation '+num(rep)+' → '+num(Math.max(0,rep-c.rep))+
      ' (−'+num(c.rep)+').':'Réputation inchangée.';
    const cout=c.rep?'Pénalité de réputation −'+c.rep+'.':'Aucune pénalité de réputation.';
    const embargo=D.ferme(f,b);
    lignes.push(ligne('Renforts adverses',appuis,!!allies.length),ligne('Échanges',embargo?'Embargo':'Ouverts',embargo));
    const avertissement=fin?'Une attaque romprait la trêve.':r==='allie'?'Une attaque romprait l’alliance.':motif;
    q.note=avertissement+' '+(partenaire?'Les deux couronnes partagent leurs guerres. ':'')+
      (mefiance>j?'Aucune nouvelle alliance avant le '+date(mefiance)+'.':'');
    if(r==='paix'){
      const limite=mefiance>j?'Méfiance jusqu’au '+date(mefiance)+'.':attente;
      ajouter('allie','Proposer une alliance','La cour peut refuser. Chaque proposition engage votre diplomatie pour 30 jours.',limite,[
        'La cour décide aussitôt. En cas d’accord, elle peut vous appeler à son secours.',
        'Refuser ensuite un appel rompt l’alliance et coûte 5 points de réputation.',
        'Nouvelle démarche le '+date(j+30)+', même si l’alliance est refusée.'
      ]);
    }else if(r==='allie'){
      ajouter('rompre','Rompre l’alliance','La paix demeure. L’opinion et la confiance de la cour diminuent.','',[
        'Vous restez en paix, sans engagement de défense mutuelle.',
        'La cour gardera le souvenir de cette rupture pendant dix ans.'
      ],true);
    }
    const {debit,texte}=rupture(f,b);
    const details=[motif+' '+perte,
      'Renforts adverses prévus · '+appuis+'. Les échanges avec '+deLe(b)+' cesseront.'];
    if(t)details.push(texte);
    if(c.mef)details.push('Les cours refuseront toute nouvelle alliance jusqu’au '+date(Math.max(j+c.mef,mefiance))+'.');
    ajouter('guerre','Déclarer la guerre',cout+' '+(t?'Le traité prendra fin. ':'')+'Renforts adverses · '+appuis+'.','',details,true,debit);
    return q;
  }

  function puissances(f,b) {
    const q=politique(f,b),avant=JSON.stringify(q);
    function enregistrer(a){
      function executer(){
        // La situation peut avoir évolué à jour égal. Refaire l’évaluation
        // avant toute écriture et refuser une signature devenue ambiguë.
        if(!projection(()=>JSON.stringify(politique(f,b))===avant))
          return {ok:false,avis:'La situation diplomatique a changé. Réexaminez la proposition.'};
        const nom=sideName(b),rep=S.dv?.rep??50;
        if(a.k==='secourir'||a.k==='decliner'){
          pwAnswer(q.offre,a.k==='secourir');
          return {ok:true,avis:nom+(a.k==='secourir'?' · entrée en guerre contre '+deLe(q.adversaire)+'.':
            ' · secours refusé. Réputation '+num(rep)+' → '+num(S.dv.rep)+'.')};
        }
        if(a.k==='accepter'||a.k==='refuser'){
          pwAnswer(q.offre,a.k==='accepter');
          return {ok:true,avis:nom+' · offre '+(a.k==='accepter'?'acceptée.':'refusée.')};
        }
        if(a.k==='paix')deProposer(b,{c:{},or:a.or});
        else pwAct(b,a.k);
        const r=relOf(f,b);
        if(a.k==='guerre'){
          if(r!=='guerre')return false;
          return {ok:true,avis:'Guerre contre '+deLe(b)+' · réputation '+num(rep)+' → '+num(S.dv.rep)+
            ' · adversaires actuels · '+foesOf(f).filter(isMajor).map(sideName).join(', ')+'.'};
        }
        if(a.k==='rompre')return r==='paix'&&{ok:true,avis:'Fin de l’alliance avec '+deLe(b)+'. Vous restez en paix.'};
        const accord=r===a.k;
        const avis=a.k==='paix'?(accord?'Paix signée. '+a.montant+'.':'Conditions de paix refusées.'):
          (accord?'Alliance conclue.':'Alliance refusée.');
        return {ok:true,refuse:!accord,avis:nom+' · '+avis+' Nouvelle démarche le '+date(deJour()+30)+'.'};
      }
      const action=acte(a.nom,a.effet,a.cout,a.raison,executer,null,a.confirmation);
      return {...a,...action};
    }
    return {...q,actes:q.actes.map(enregistrer),paix:q.paix.map(enregistrer)};
  }

  function couronnes(f) {
    if(!deOn())return [];
    return sidesList().filter(b=>b!==f&&isMajor(b)&&iaVilles(b).length).map(b=>{
      const nom=sideName(b),r=D.relation(b,f),t=D.traite(f,b),actes=[];
      const embargo=D.embargo(f,b), delai=D.lire().delais[relKey(f,b)]||0;
      const offre=D.lire().offres.find(o=>relKey(o.a,o.b)===relKey(f,b)&&o.fin>S.day);
      const durees={};
      function proposer(titre,texte,conditions,mois=12) {
        const c={...D.base(),...conditions,mois};
        texte=texte.replace('douze mois',mois+' mois');
        let j=D.evaluer(f,b,c);
        if(!isHuman(b)&&j.plus){
          c.don=j.plus;
          j=D.evaluer(f,b,c);
        }
        const raison=delai>S.day?'Audience le '+date(delai)+'.':isHuman(b)?D.impossible(f,b,c):
          j.erreur||(j.ok?'':'La cour refuse ces clauses.');
        const details=[texte+' Échéance le '+date(Math.floor(S.day/30)*30+mois*30)+'.'];
        if(c.don)details.push('Versement immédiat de '+num(c.don)+' or en cas d’accord.');
        if(c.neutre)details.push('Ni alliance ni guerre entre ces deux pays pendant toute la durée du traité.');
        const liste=mois===12?actes:(durees[mois]??=[]);
        liste.push(acte(titre,texte+(c.don?' Don demandé à la signature.':''),c.don,raison,
          ()=>D.decision(f,{action:'proposer',b,conditions:c}),null,!MP.role?{details,libelle:'Signer le traité'}:null));
      }
      const lignes=[barre('Confiance',r.confiance,r.confiance<35),barre('Menace perçue',r.danger,r.danger>=55),
        ligne('Opinion',signe(r.opinion),r.opinion<0),ligne('Échanges',D.ferme(f,b)?'Embargo':atWar(f,b)?'Guerre':'Ouverts',D.ferme(f,b))];
      if(t){
        const cout=t.reste&&(t.emprunt?t.a:t.b)===f?t.reste:0;
        lignes.push(ligne('Échéance',date(t.fin)),ligne('Prochain règlement',signe((t.a===f?1:-1)*
          ((t.emprunt?-1:1)*Math.min(t.reste,Math.ceil(D.dette(t)/t.mois))-t.aide))+' or'));
        actes.push(acte('Dénoncer le traité','Perte de confiance et d’opinion. Nouvelle audience après 90 jours.'+
          (cout?' Remboursement immédiat du solde.':''),cout,S.gold[f]<cout?'Remboursement impossible.':'',
          ()=>D.decision(f,{action:'rompre',b}),null,{alerte:true,details:[
            'Le traité prend fin immédiatement. La confiance et l’opinion de la cour baissent.',
            cout?'Remboursement immédiat de '+num(cout)+' or.':t.reste?'Vous abandonnez votre créance de '+num(t.reste)+' or.':'Aucun remboursement.',
            'Nouvelle audience dans 90 jours.']}));
      }else if(offre){
        const c=offre.c;
        const termes=[c.mois+' mois',c.commerce&&'commerce',c.ports&&'ports',c.neutre&&'neutralité',
          c.don&&c.don+' or en don',c.aide&&c.aide+' or/mois',c.pret&&(c.emprunt?'emprunt de ':'prêt de ')+c.pret+' or',
          c.lots&&num(c.lots/10)+' lot de '+M.biens[c.bien].toLowerCase()].filter(Boolean).join(' · ');
        lignes.push(ligne('Réponse avant le',date(offre.fin)));
        if(offre.b===f){
          actes.push(acte('Accepter le traité',termes,c.emprunt?c.pret:0,D.impossible(b,f,c),
            ()=>D.decision(f,{action:'accepter',b,id:offre.id})));
          actes.push(acte('Refuser l’offre','Nouvelle audience après 30 jours.',0,'',
            ()=>D.decision(f,{action:'refuser',b,id:offre.id})));
        }else actes.push(acte('Retirer l’offre',termes,0,'',()=>D.decision(f,{action:'retirer',b,id:offre.id})));
      }else{
        // Les durées sont celles autorisées par le bloc 171. Chaque proposition
        // reçoit son propre numéro signé, sans montant ni durée transmis au moteur.
        for(const mois of natif()?[12,6,24,60]:[12]){
          proposer('Accord commercial','Droits de douane réduits de moitié et priorité aux échanges sur douze mois.',{},mois);
          proposer('Accès réciproque aux ports','Accord commercial et accès au ravitaillement côtier sur douze mois.',{ports:true},mois);
          proposer('Neutralité mutuelle','Accord commercial et neutralité des deux couronnes pendant douze mois.',{neutre:true},mois);
        }
        if(embargo)actes.push(acte('Lever l’embargo','Supprimer votre interdiction des échanges.',0,'',
          ()=>D.decision(f,{action:'lever',b})));
        else if(!atWar(f,b)&&!deUnion(f,b))actes.push(acte('Décréter un embargo',
          'Suspend les échanges entre les deux pays. Confiance et opinion diminuent.',0,'',
          ()=>D.decision(f,{action:'embargo',b}),null,{alerte:true,details:[
            'Les échanges commerciaux sont suspendus. La confiance et l’opinion de la cour diminuent.',
            'Aucun traité ne peut être signé tant qu’un embargo reste en vigueur.']}));
      }
      const accords=t?[t.commerce&&'Commerce',t.ports&&'Accès aux ports',t.neutre&&'Neutralité',
        t.lots&&'Livraisons',t.pret&&'Crédit',t.aide&&'Subsides'].filter(Boolean).join(' · '):'';
      const pouvoir=puissances(f,b);
      return {id:b,nom,titre:r.attitude,sous:D.profil(b)[0],lignes,actes,durees,puissances:pouvoir,
        correspondance:offre?'Réponse avant le '+date(offre.fin):t?'Traité en vigueur jusqu’au '+date(t.fin):'',
        delai:delai>S.day?'Nouvelle audience le '+date(delai):'',
        note:pouvoir.offre!==undefined?'Réponse attendue dans l’onglet Alliances et conflits.':
          t?'Traité en cours. '+accords:offre?'Clauses du point de vue du proposant.':D.profil(b)[1]+'.',
        alerte:!!offre||atWar(f,b)||pouvoir.offre!==undefined};
    });
  }

  function gouvernement(f,x,m) {
    const villes=iaVilles(f), d=(m+1)*30, g=natif()?null:C.budget(f,x,d);
    const actes=(page,id='')=>C.choix(f,x,page,id,m).map(a=>{
      const nom=['province','colonie'].includes(page)?a.nom.slice(ville(id).length+3):
        a.k==='train'?'Préparer un ravitaillement':a.nom;
      return acte(nom,a.effet,a.cout,a.raison,()=>C.decider(f,{page,id,m,action:a.k}));
    });
    const etats=[{
      titre:'Soutien des trois ordres',sous:'Révision des privilèges tous les six mois',
      lignes:[
        ...C.noms.map((nom,i)=>barre(nom,x.ordres[i],x.ordres[i]<35)),
        barre('Autorité',x.pouvoir,x.pouvoir<40||x.pouvoir>75),
        barre('Stabilité',x.paix,x.paix<40),
        ...(g?[ligne('Recettes des institutions',signe(g.fisc)+' or / mois',g.fisc<0)]:[]),
        ligne('Tendance de stabilité',C.mouvements(x).cible+' / 100')
      ],
      note:'Les trois privilèges réunis rapportent 2 or de plus par mois si chaque ordre soutient le pouvoir à 50 ou plus.',
      actes:actes('etats')
    }];
    const provinces=col=>villes.filter(n=>!!comAmer(n)===col).map(n=>{
      const z=C.local(n,f),sup=S.com?.sup?.[n.id],siege=!!S.siege?.[n.id];
      return {id:n.id,nom:n.n,titre:regOf(n)||n.n,sous:num(z.pop)+' habitants'+(siege?' · Assiégée':''),
        alerte:col?!!z.rupture||z.liberte>=65:!!(z.faim||z.fievre||siege),pop:z.pop,
        lignes:col?[
          ligne('Institution',C.chartes[z.statut]),ligne('Production exportable',Math.round(100*C.part(n,f))+' %'),
          ligne('Biens européens',sup!=null&&S.day-sup<45?'Reçus':'En attente'),
          barre('Contestation',z.liberte,z.liberte>=65),ligne('Foire franche',z.foire>m?date(z.foire*30):'Non')
        ]:[
          ligne('Disette',z.faim?z.faim+' / 6':'Aucune',!!z.faim),
          ligne('Épidémie',z.fievre?z.fievre+' mois':'Aucune',!!z.fievre),
          ligne('Arrivées / départs / décès',[z.entrees,z.sorties,z.deces].join(' / ')),
          ligne('Refuge',x.accueil?ville(x.accueil):'Automatique'),
          ligne('Secours',z.secours>m?'Jusqu’au '+date(z.secours*30):'Aucun'),
          ligne('Lazaret',z.lazaret>m?'Jusqu’au '+date(z.lazaret*30):'Fermé')
        ],
        note:col?(z.rupture?'Risque de sécession le '+date(z.rupture*30)+'. Revenez sous 70 ou accordez l’amnistie.':
          'À 85 de contestation, la ville suspend ses envois. Vous avez trois mois pour négocier.'):
          'La faim et les épidémies réduisent les recrutements. Le refuge détermine combien de familles peuvent partir.',
        actes:actes(col?'colonie':'province',n.id)};
    }).sort((a,b)=>Number(b.alerte)-Number(a.alerte)||b.pop-a.pop);
    const armee=C.armes(f).map(a=>{
      if(natif()){
        const id=String(a.id);
        // Les numéros ne sont valables que pour ce catalogue. À la signature
        // C.decider reconstitue C.choix et refuse tout acte indisponible.
        const numeros=[...Object.keys(C.campagnes),'train'].map(action=>{
          const nom=action==='train'?'Préparer un ravitaillement':C.campagnes[action];
          return catalogue.push({nom,executer:()=>C.decider(f,{page:'armee',id,m,action})})-1;
        });
        return {id,nom:a.name,effectif:a.units.length,vivres:a.food??null,bagages:!!a.bag,
          dehors:C.dehors(a),hiver:C.hiver(a,S.day),prochain:C.hiver(a,d),numeros};
      }
      const food=a.food??armyFoodMax(a), reserve=Math.round(100*food/armyFoodMax(a));
      const autonomie=t=>Math.floor(food/a.units.length/C.consommation(a,x,t));
      return {id:String(a.id),nom:a.name,titre:C.campagnes[x.marche],sous:a.units.length+' régiments · '+
        (C.hiver(a,S.day)?'Hiver':'Hors hiver'),alerte:autonomie(S.day)<10,
        lignes:[ligne('Coût prévu à la clôture',g.frais+' or'),
          ligne('Vivres',Math.floor(food)+' rations',reserve<25,Math.max(0,Math.min(100,reserve))),
          ligne('Autonomie en isolement',autonomie(S.day)+' jours',autonomie(S.day)<10),
          ligne('Au '+date(d),autonomie(d)+' jours'),ligne('Livraison',x.train?date(30*x.train.m):'Aucune')],
        note:x.train?'Livraison prévue pour '+(C.armes(f).find(u=>u.id===x.train.id)?.name||'une armée indisponible')+'.':
          'Estimation sans fourrage ni convoi. La consommation isolée augmente de 45 % en hiver.',
        actes:actes('armee',String(a.id))};
    });
    const points=x.legitimite+x.ordres[x.candidat==='cadet'?2:0]+(x.alliance?12:0);
    const partenaires=C.partenaires(f), maison=(partenaires.length?partenaires:['']).map(id=>({
      id,nom:id?sideName(id):'',titre:'Maison de '+x.maison,sous:'Relève le '+date(30*x.releve),
      lignes:[barre('Légitimité',x.legitimite),ligne('Candidat',x.candidat?x.candidat==='cadet'?'Branche cadette':'Ligne directe':'Aucun'),
        ligne('Soutien requis',x.candidat?points+' / 105':'—',!!x.candidat&&points<105),
        ligne('Noblesse',x.ordres[0]),ligne('Bourgeoisie',x.ordres[2]),
        ligne('Garantie familiale',x.alliance?sideName(x.alliance):'Aucune')],
      note:x.crise?'Régence jusqu’au '+date(30*x.crise)+'. Coût de 4 or par mois et risque de fronde.':
        'Sans candidat ou sous 105 points, une régence s’installe. Stabilité −20 et complot +32.',
      actes:actes('maison',id)
    }));
    const infos=C.indices(x,m), guerre=x.guerre;
    const agents=C.noms.map((nom,i)=>({
      id:String(i),nom,titre:infos.source,sous:infos.texte,alerte:guerre?.ordre===i,
      lignes:[barre('Appui de l’ordre',x.ordres[i],x.ordres[i]<35),barre('Stabilité',x.paix,x.paix<40),
        ligne('Villes en disette',x.disettes,x.disettes>=3),
        ...(guerre?[barre('Force de la rébellion',guerre.force,true),ligne('Échéance',date(30*guerre.fin),true)]:
          [ligne('Trêve',x.treve>m?date(30*x.treve):'Aucune')])],
      note:guerre?guerre.villes.map(ville).join(', ')+'. Une armée immobile dans chaque ville réduit la force rebelle de 12 par mois.':
        'À 90 de complot, une guerre civile peut éclater. Un ordre sous 35, une stabilité sous 40, une régence ou des disettes alimentent la fronde.',
      actes:actes('agents',String(i))
    }));
    return {etats,province:provinces(false),colonie:provinces(true),armee,maison,agents};
  }

  window.conseil37=req=>{
    const f=ME();
    if(S.cur||S.over||!C.actif(f)||!M.actif())
      return {ok:false,avis:'Le Conseil est indisponible.'};
    if(req.apercu!==undefined){
      const a=retrouver(req.apercu,req,f);
      return a?.prevoir?{ok:true,apercu:a.prevoir()}:{ok:false,avis:'Projet expiré.'};
    }
    const retour=signer(req,f);
    catalogue=[];partie=S;pays=f;jour=S.day;
    const A=M.present(),choix=M.choix(A,f),d=M.moisSuivant(),R=M.calcul(d,A),T=M.compte(f,R);
    const x=C.etat(f),m=C.mois();
    const etat={...retour,generation:++generation,date:date(S.day),pays:sideName(f),cloture:date(d),
      or:S.gold[f],...(natif()?{intendance:intendance(f,x,T)}:{solde:T.solde}),paix:x.paix,pouvoir:x.pouvoir,
      finances:finances(f,A,choix,d,R,T),marches:marches(f,A,choix,d,R),
      echanges:echanges(f,R),dernier:A.jour>0?{date:date(A.jour),echanges:echanges(f,A)}:null,
      ...gouvernement(f,x,m),cours:projection(()=>couronnes(f)),
      journal:x.journal.map(j=>({date:date(j.d),texte:j.texte})),
      alertes:{agents:!!x.guerre,maison:!!x.crise,province:!!(x.disettes||x.malades),marches:!!R.pays[f].crises}};
    etat.alertes.cours=etat.cours.some(c=>c.alerte);
    return etat;
  };
}
module.exports={installer};
