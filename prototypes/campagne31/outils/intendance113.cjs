'use strict';

// Sérialisé par la passerelle de campagne. Les préférences de lecture restent
// locales à la fenêtre, seuls les engagements pris font partie des archives.
function installer() {
  if (window.intendance113) return;
  const cibles = new Map();
  let partie;
  const mois = () => Math.floor(S.day / 30);
  const compte = f => S.intendance113?.[f];
  const ouvrir = f => ((S.intendance113 ??= {})[f] ??= {local:{}});
  const profil = n => S?.intendance113 && compte(ownerN(n.i))?.local[n.id];
  const revenu = townIncome, ordre = ordParts;
  const rond = Math.round;
  const signe = n => (rond(n)>0?'+':'') + rond(n);
  const actif = n => !S.block?.[n.id] && !S.siege?.[n.id] && !S.raid?.[n.id];
  townIncome = function(n) {
    const brut = revenu.apply(this,arguments), p = profil(n);
    if (!p) return brut;
    const bonus = p.commerce && actif(n) ? .2 : 0;
    return Math.max(0,rond(brut * (1 + .2*p.taux + bonus)));
  };
  ordParts = function(n) {
    const liste = ordre.apply(this,arguments), p = profil(n);
    if (p?.taux) liste.push(['Fiscalité locale',-12*p.taux]);
    return liste;
  };

  // Une seule échéance par mois. Une mensualité impayée reste exigible.
  window.mois113 = () => {
    for (const [f,b] of Object.entries(S.intendance113 || {})) {
      const d = b.dette;
      if (!d || mois()<=d.dernier) continue;
      const du = Math.min(d.solde,d.retard + d.mensuel*(mois()-d.dernier));
      const verse = Math.min(du,Math.max(0,Math.floor(S.gold[f])));
      S.gold[f] -= verse;
      d.solde -= verse;
      d.retard = du-verse;
      d.dernier = mois();
      if (!d.solde) delete b.dette;
      else if (d.retard && ME()===f) {
        log('Échéance impayée · '+d.retard+' or reportés au mois prochain.');
        S.paused = true;
      }
    }
  };

  window.intendance113 = function lire(v,req={}) {
    if (partie!==S) {partie=S;cibles.clear();}
    const f=ME(), b=compte(f), M=marches22;
    const r={titre:({111:'Trésor royal',112:'Provinces',113:'Ravitaillement'})[v],
      indicateurs:[],lignes:[],actions:[],points:[],serie:[],selection:'',detail:'',message:''};
    const ligne=(id,nom,texte)=>r.lignes.push({id:String(id),nom:nom.slice(0,28),texte:texte.slice(0,56)});
    const indic=(nom,valeur)=>r.indicateurs.push({nom,valeur:String(valeur)});
    const commandes=new Map();
    function proposer(id,nom,texte,fn) {
      commandes.set(id,fn);
      r.actions.push({id,nom,texte});
    }
    function choisir() {
      r.selection=r.lignes.find(l=>l.id===req.id)?.id || r.lignes[0]?.id || '';
      return r.selection;
    }
    if (!r.titre || !['fra','ang','esp','hol','por'].includes(f)) {
      r.message='Réservé aux cinq couronnes.';
      return r;
    }
    if (v===111) {
      const d=b?.dette, I=M.compte(f,M.calcul(M.moisSuivant(),M.present())).I;
      const civil=(I.adm||0)+(I.aides||0)+(I.entretienAteliers||0)+Math.max(0,-(I.gouvernement||0));
      indic('Recettes / mois',rond(I.inc));
      indic('Militaire',rond(I.up-civil));
      indic('Civil',rond(civil));
      indic('Dette',d?.solde||0);
      let precedent=S.gold[f], risque='';
      for (let i=1;i<=12;i++) {
        const t=cal((mois()+i)*30), date=MONTHS[t.mo]+' '+t.year;
        const rembourse=d?Math.min(d.solde,d.retard+i*d.mensuel):0;
        const or=S.gold[f]+i*(I.inc-I.up)+cours23.echeancier(f,i)-rembourse;
        if (or<0 && !risque) risque='Risque de faillite dès '+date+'.';
        ligne(i,date,signe(or-precedent)+' ce mois  ·  '+rond(or)+' or en caisse');
        r.serie.push(rond(or));
        precedent=or;
      }
      const index=Number(choisir())-1;
      r.message=d?.retard?'Impayé de '+d.retard+' or. '+risque:risque;
      r.detail=r.lignes[index].nom+' · '+r.serie[index]+' or projetés. Trésor actuel '+rond(S.gold[f])+' or. Solde ordinaire '+signe(I.inc-I.up)+'/mois aux prix du prochain marché. Accords et emprunt inclus, arrivages irréguliers exclus. '+(d?'Emprunt de '+d.capital+' or, intérêts fixes '+d.interets+' or. Échéance '+Math.min(d.solde,d.mensuel+d.retard)+' or.':'Un seul emprunt à la fois, intérêts fixes.')+' '+risque;
      if (d) proposer('solder','Solder la dette','Verser '+d.solde+' or, intérêts compris.',()=>{
        if(S.gold[f]<d.solde) return 'Trésor insuffisant.';
        S.gold[f]-=d.solde;
        delete b.dette;
        return 'Dette intégralement remboursée.';
      });
      else {
        // Barème par tranches de 40. Le service annuel reste proportionné
        // aux recettes de chaque couronne, même en cas de conquêtes.
        const base=40*Math.max(1,rond(I.inc/40));
        for (const [id,capital,taux,duree] of [['court',base,5,6],['long',base*2,10,12]]) {
          const interets=rond(capital*taux/100),solde=capital+interets,mensuel=Math.ceil(solde/duree);
          proposer(id,'Emprunter '+capital+' or',taux+' % · '+interets+' or · '+mensuel+'/mois sur '+duree+' mois',()=>{
            ouvrir(f).dette={capital,interets,solde,mensuel,retard:0,dernier:mois()};
            S.gold[f]+=capital;
            return capital+' or reçus. Total à rendre de '+solde+' or.';
          });
        }
      }
    } else {
      const cap=capOf(f);
      const villes=N.filter(n=>!n.col && ownerN(n.i)===f)
        .sort((a,b)=>Number(b.i===cap)-Number(a.i===cap)||townIncome(b)-townIncome(a));
      if(!villes.length) {r.message='Aucune province administrée.';return r;}
      if (v===112) {
        const stats=new Map();
        for (const n of villes) {
          const pop=conseil30.local(n,f)?.pop||0;
          const stabilite=rond(S.ord?.[n.id]??ordTarget(n)), recette=townIncome(n);
          const occupation=S.conq?.[n.id]!=null && S.day-S.conq[n.id]<360;
          const etat=S.siege?.[n.id]?'Siège':(S.raid?.[n.id]||S.vil&&ruinLoss(n)>0)?'Pillage':occupation?'Occupation':'';
          const richesse=Math.max(0,Math.min(100,rond(stabilite*.4+Math.min(30,pop/800)+Math.min(30,recette*1.5)-(etat?20:0))));
          stats.set(n.id,{n,pop,stabilite,recette,richesse,etat});
          ligne(n.id,n.n,recette+' or  ·  '+pop+' hab.  ·  '+richesse+'/100  '+etat);
          r.points.push({ville:n.id,valeur:richesse/100});
        }
        const {n,pop,stabilite,recette,richesse,etat}=stats.get(choisir());
        const p=b?.local[n.id],taux=p?.taux||0;
        const gestion=()=> (ouvrir(f).local[n.id]??={taux:0});
        const fiscal=t=>['Allégée','Normale','Forte'][t+1];
        indic('Population',pop);
        indic('Prospérité',richesse+'/100');
        indic('Stabilité',stabilite+'/100');
        indic('Recette',recette+' or');
        const chantier=S.marches22?.chantiers?.[n.id];
        const specialite=p?.commerce?'Commerce':chantier?['Agriculture','Scierie','Artisanat'][chantier.g]:'Aucune';
        r.detail=n.n+' · '+(etat?etat+' (−20 prospérité). ':'')+'Fiscalité '+fiscal(taux).toLowerCase()+' ('+signe(20*taux)+' % de recette, '+signe(-12*taux)+' en ordre cible). Spécialité · '+specialite+'. Cible de stabilité '+ordTarget(n)+'/100. La prospérité combine habitants, ordre et recettes. Un siège ou un blocus suspend le bonus commercial.';
        const suivant=taux===1?-1:taux+1;
        proposer('taux','Fiscalité · '+fiscal(suivant),signe(20*suivant)+' % de recette · '+signe(-12*suivant)+' en ordre cible',()=>{
          if (p?.reforme===mois()) return 'Une seule réforme locale par mois.';
          Object.assign(gestion(),{taux:suivant,reforme:mois()});
          return 'Fiscalité modifiée à '+n.n+'.';
        });
        if (!chantier && !p?.commerce && M.lieu(n)) {
          for (const [g,id,nom,bien] of [[0,'agriculture','Agriculture','blé'],[2,'artisanat','Artisanat','draps']]) {
            proposer(id,nom,M.prixTravaux[g]+' or · +55 % de '+bien+' · 1 or/mois',()=>{
              const resultat=M.decider(f,{action:'batir',id:n.id,g});
              return resultat?'Travaux ordonnés à '+n.n+'.':'Travaux impossibles. Vérifiez le siège et le trésor.';
            });
          }
          proposer('commerce','Commerce','50 or · +20 % de recette hors blocus et siège',()=>{
            if (S.gold[f]<50 || !actif(n)) return 'Trésor insuffisant ou ville entravée.';
            S.gold[f]-=50;
            gestion().commerce=true;
            return 'Comptoir ouvert à '+n.n+'.';
          });
        }
      } else {
        initLogi();
        hubInit();
        for (const n of villes) {
          const d=S.dep[n.id];
          ligne(n.id,n.n,d?rond(d.f)+' / '+hubCap(n)+' vivres  ·  '+(d.auto?'Auto':'Manuel'):'Sans dépôt');
          if(d)r.points.push({ville:n.id,valeur:Math.min(1,Math.max(0,d.f/hubCap(n)))});
        }
        const id=choisir(), n=villes.find(n=>n.id===id), d=S.dep[id];
        const chefs=S.armies.filter(a=>a.side===f&&!a.dead&&!a.g&&!a.ship&&!a.reinf&&a.units.length&&!a.bande);
        const a=chefs.find(x=>x.id===(cibles.get(id)??d?.auto))||chefs[0];
        const besoin=a?Math.max(0,armyFoodMax(a)-aFood(a)):0;
        const siege=hubSieged(n.i,f);
        const enRoute=a?convsTo(a).filter(c=>c.from===n.i):[];
        if (siege) r.message='Rupture · dépôt assiégé.';
        else if (a && foodDays(a)<7) r.message='Risque de rupture · moins de sept jours de vivres.';
        indic('Stock',d?rond(d.f)+'/'+hubCap(n):'—');
        indic('Autonomie',a?Math.floor(foodDays(a))+' jours':'—');
        indic('Manque',rond(besoin));
        indic('En route',a?convsTo(a).length:0);
        r.detail=n.n+' · '+(siege?'Dépôt assiégé. ':'')+(a?'Destinataire · '+a.name+'. '+(lineOf(a).k==='cut'?'Ligne rompue. ':'')+'Vivres '+rond(aFood(a))+'/'+armyFoodMax(a)+'. ':'Aucune armée disponible. ')+(d?'Livraison auto · '+(chefs.find(x=>x.id===d.auto)?.name||'aucune')+'. Les chariots consomment le stock au départ et peuvent être interceptés.':'Créer un dépôt coûte 30 or et 2 or par mois.');
        if(!d) proposer('depot','Créer le dépôt','30 or · stock de 50 · entretien 2 or/mois',()=>{
          if(siege || S.gold[f]<30) return 'Siège ou trésor insuffisant.';
          S.gold[f]-=30;
          S.dep[id]={f:50};
          HNET={};
          return 'Dépôt créé à '+n.n+'.';
        });
        else {
          proposer('acheter','Acheter des vivres','10 or · +100 dans la limite du dépôt',()=>{
            if(siege || S.gold[f]<10 || d.f>=hubCap(n)) return 'Siège, dépôt plein ou trésor insuffisant.';
            S.gold[f]-=10;
            d.f=Math.min(hubCap(n),d.f+100);
            return 'Vivres achetés.';
          });
          if(a) {
            if(chefs.length>1) proposer('chef','Changer de cible','Suivant · '+chefs[(chefs.indexOf(a)+1)%chefs.length].name,()=>{
              cibles.set(id,chefs[(chefs.indexOf(a)+1)%chefs.length].id);
              return 'Destinataire sélectionné.';
            });
            proposer('convoi','Envoyer un chariot','Jusqu’à '+rond(Math.min(besoin,d.f,CONV_MAX))+' vivres vers '+a.name,()=>{
              if(enRoute.length) return 'Un chariot de ce dépôt est déjà en route.';
              if(siege||!besoin||d.f<10) return 'Siège, stock vide ou armée déjà ravitaillée.';
              const avant=d.f;
              sendConvoy(n.i,a,Math.min(CONV_MAX,besoin));
              return avant>d.f?rond(avant-d.f)+' vivres en route.':'Trajet indisponible.';
            });
            proposer('auto',d.auto===a.id?'Suspendre les envois':'Envois automatiques','Dès que '+a.name+' manque de vivres',()=>{
              if(d.auto===a.id){delete d.auto;return 'Envois suspendus.';}
              d.auto=a.id;
              return 'Envois automatiques vers '+a.name+'.';
            });
          }
        }
      }
    }
    if (!req.action) return r;
    if (req.id && req.id!==r.selection || !commandes.has(req.action)) r.message='Choix périmé. Vérifiez la sélection.';
    else if (S.over || S.cur || NAVQ.length || S.hum?.length>1 || MP.role) r.message='Décision indisponible durant cet événement ou en réseau.';
    else {
      const message=commandes.get(req.action)();
      return {...lire(v,{id:r.selection}),message};
    }
    return r;
  };
}
module.exports={installer};
