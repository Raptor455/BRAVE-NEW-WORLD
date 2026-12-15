'use strict';

// Sérialisé dans la fermeture de la campagne par connecter(). La fenêtre Godot
// ne reçoit que des chiffres accessibles au joueur et des numéros d'actes.
// Les tarifs, conditions, montants et références restent du côté du jeu.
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
    if(!a)
      return {avis:'Cette proposition a expiré. Vérifiez le nouveau budget.',ok:false};
    const ok=a.executer();
    if(ok==='transmis')return {ok:true,transmis:true,avis:'Demande transmise à l’hôte. Rouvrez le Conseil pour vérifier sa décision.'};
    return {ok,avis:ok?a.nom+' · décision enregistrée.':'Décision refusée. Vérifiez la date, le trésor et la situation.'};
  }
  function acte(nom,effet,cout,raison,executer,prevoir) {
    const numero=raison?-1:catalogue.push({nom,executer,prevoir})-1;
    return {nom,effet,cout,raison,numero};
  }

  function finances(f,A,choix,d,R,T) {
    const b=R.pays[f];
    const edits=Object.entries(M.edits).map(([edit,e])=>{
      const actuel=edit===choix.edit;
      const essai=actuel?R:M.calcul(d,{...A,choix:{...A.choix,[f]:{...choix,edit}}});
      const q=essai.pays[f], solde=actuel?T.solde:M.compte(f,essai).solde;
      return {...acte(e.nom,e.texte,0,actuel?'Édit en vigueur':'',()=>M.decider(f,{action:'edit',valeur:edit})),
        edit,solde,reserve:q.besoin[0]?q.stock[0]/q.besoin[0]:null,actuel};
    });
    const horizon=T.engagements.map((q,i)=>Math.round(T.or+i*(T.I.inc-T.I.up)+q));
    const probable=horizon.map((q,i)=>q+T.convois.reduce((v,c)=>v+(!c.risque&&c.jours<=30*i?c.valeur:0),0));
    return {edits,horizon,probable,recettes:T.I.inc,charges:T.I.up,traites:T.engagements[1],
      droits:b.droits,aides:b.aide,ateliers:b.redevances-b.entretien,gouvernement:T.I.gouvernement||0,
      denrees:M.biens.map((nom,i)=>({nom,prix:b.cours[i],prod:b.prod[i],besoin:b.besoin[i],
        stock:b.stock[i],manque:b.manque[i]}))};
  }

  function marches(f,A,choix,d,R) {
    const V=Object.values(R.villes).filter(v=>v.side===f);
    V.sort((u,v)=>v.manque[0]-u.manque[0]||u.stock[0]/u.besoin[0]-v.stock[0]/v.besoin[0]||v.perte-u.perte);
    return V.map(v=>{
      const id=v.id,nom=ville(id), n=comNode(id), priorite=choix.priorite===id;
      const chantier=A.chantiers[id];
      const etat=v.sousSiege?'Siège':v.blocus?'Blocus':n.port?'Port ouvert':'Marché intérieur';
      const nomChantier=chantier?M.travaux[chantier.g]+(chantier.fin>S.day?' dès le '+date(chantier.fin):' en service'):'';
      // Le calcul se fait seulement à la demande sur le registre du mois,
      // avec le même moteur d'échanges que la clôture et sans débit.
      function prevoir(g) {
        const test=g===undefined?
          {...A,choix:{...A.choix,[f]:{...choix,priorite:priorite?null:id}}}:
          {...A,chantiers:{...A.chantiers,[id]:{g,fin:d}}};
        const essai=M.calcul(d,test);
        return {ville:essai.villes[id],solde:M.compte(f,essai).solde};
      }
      const actes=[acte(priorite?'Retirer la priorité':'Donner la priorité',
        priorite?'Rétablir les objectifs de réserve et les capacités de transport ordinaires.':
          'Réserves visées et capacité de transport accrues.'+(choix.priorite?' Remplace '+ville(choix.priorite)+'.':' Une seule ville prioritaire.'),
        0,'',()=>M.decider(f,{action:'priorite',id}),()=>prevoir())];
      if(!chantier)M.travaux.forEach((nom,g)=>{
        const prix=M.prixTravaux[g];
        actes.push(acte(nom,M.biens[g]+' +55 % dès la clôture. Entretien de 1 or par mois, redevance de 2 or si les besoins en grains sont couverts et la ville hors siège.',
          prix,v.sousSiege?'Ville assiégée.':S.gold[f]<prix?'Trésor insuffisant.':'',
          ()=>M.decider(f,{action:'batir',id,g}),()=>prevoir(g)));
      });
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
  function lireCours(f) {
    const avant=S;
    try {
      S={...avant,de:structuredClone(avant.de),ia:structuredClone(avant.ia)};
      return couronnes(f);
    } finally { S=avant; }
  }

  function couronnes(f) {
    if(!deOn())return [];
    return sidesList().filter(b=>b!==f&&isMajor(b)&&iaVilles(b).length).map(b=>{
      const nom=sideName(b),r=D.relation(b,f),t=D.traite(f,b),actes=[];
      const embargo=D.embargo(f,b), delai=D.lire().delais[relKey(f,b)]||0;
      const offre=D.lire().offres.find(o=>relKey(o.a,o.b)===relKey(f,b)&&o.fin>S.day);
      function proposer(titre,texte,conditions) {
        const c={...D.base(),...conditions};
        let j=D.evaluer(f,b,c);
        if(!isHuman(b)&&j.plus){
          c.don=j.plus;
          j=D.evaluer(f,b,c);
        }
        const raison=delai>S.day?'Audience le '+date(delai)+'.':isHuman(b)?D.impossible(f,b,c):
          j.erreur||(j.ok?'':'La cour refuse ces clauses.');
        actes.push(acte(titre,texte+(c.don?' Don demandé à la signature.':''),c.don,raison,
          ()=>D.decision(f,{action:'proposer',b,conditions:c})));
      }
      const lignes=[barre('Confiance',r.confiance,r.confiance<35),barre('Menace perçue',r.danger,r.danger>=55),
        ligne('Opinion',signe(r.opinion),r.opinion<0),ligne('Échanges',D.ferme(f,b)?'Embargo':atWar(f,b)?'Guerre':'Ouverts',D.ferme(f,b))];
      if(t){
        const cout=t.reste&&(t.emprunt?t.a:t.b)===f?t.reste:0;
        lignes.push(ligne('Échéance',date(t.fin)),ligne('Prochain règlement',signe((t.a===f?1:-1)*
          ((t.emprunt?-1:1)*Math.min(t.reste,Math.ceil(D.dette(t)/t.mois))-t.aide))+' or'));
        actes.push(acte('Dénoncer le traité','Perte de confiance et d’opinion. Nouvelle audience après 90 jours.'+
          (cout?' Remboursement immédiat du solde.':''),cout,S.gold[f]<cout?'Remboursement impossible.':'',
          ()=>D.decision(f,{action:'rompre',b})));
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
        proposer('Accord commercial','Droits de douane réduits de moitié et priorité aux échanges sur douze mois.',{});
        proposer('Accès réciproque aux ports','Accord commercial et accès au ravitaillement côtier sur douze mois.',{ports:true});
        proposer('Neutralité mutuelle','Accord commercial et neutralité des deux couronnes pendant douze mois.',{neutre:true});
        if(embargo)actes.push(acte('Lever l’embargo','Supprimer votre interdiction des échanges.',0,'',
          ()=>D.decision(f,{action:'lever',b})));
        else if(!atWar(f,b)&&!deUnion(f,b))actes.push(acte('Décréter un embargo',
          'Suspend les échanges entre les deux pays. Confiance et opinion diminuent.',0,'',
          ()=>D.decision(f,{action:'embargo',b})));
      }
      const accords=t?[t.commerce&&'Commerce',t.ports&&'Accès aux ports',t.neutre&&'Neutralité',
        t.lots&&'Livraisons',t.pret&&'Crédit',t.aide&&'Subsides'].filter(Boolean).join(' · '):'';
      return {id:b,nom,titre:r.attitude,sous:D.profil(b)[0],lignes,actes,
        note:t?'Traité en cours. '+accords:offre?'Clauses du point de vue du proposant.':D.profil(b)[1]+'.',
        alerte:!!offre||atWar(f,b)};
    });
  }

  function gouvernement(f,x,m) {
    const villes=iaVilles(f), d=(m+1)*30, g=C.budget(f,x,d);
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
        ligne('Recettes des institutions',signe(g.fisc)+' or / mois',g.fisc<0),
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
    return {...retour,generation:++generation,date:date(S.day),pays:sideName(f),cloture:date(d),
      or:S.gold[f],solde:T.solde,paix:x.paix,pouvoir:x.pouvoir,
      finances:finances(f,A,choix,d,R,T),marches:marches(f,A,choix,d,R),
      echanges:echanges(f,R),dernier:A.jour>0?{date:date(A.jour),echanges:echanges(f,A)}:null,
      ...gouvernement(f,x,m),cours:lireCours(f),
      journal:x.journal.map(j=>({date:date(j.d),texte:j.texte})),
      alertes:{agents:!!x.guerre,maison:!!x.crise,province:!!(x.disettes||x.malades),marches:!!R.pays[f].crises}};
  };
}
module.exports={installer};
