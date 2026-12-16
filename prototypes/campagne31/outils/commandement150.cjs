'use strict';
// Adaptateur sérialisé dans la campagne. Aucun ordre ne reçoit de prix ou d’effectif du client.
function installer(){
  const admis=()=>window.solo130&&S?.bnw===1607&&!S.compagnie&&S.hum.length===1&&!MP.role&&!S.mpP&&ME()!=='franc';
  const troupe=a=>!a.g&&!a.dead&&!a.ship&&!a.bande&&a.reinf==null&&a.units.length;
  const armee=()=>S.armies.filter(a=>a.side===ME()&&troupe(a));
  const calme=a=>!a.legs.length&&!a.mut&&!a.decamp&&!a.gch&&!a.wood;
  const base=a=>a.at!=null&&!N[a.at].col&&ownerN(a.at)===a.side&&!S.siege?.[N[a.at].id]&&calme(a);
  const or=()=>Math.floor(S.gold[ME()]);
  const mois=()=>Math.floor(S.day/30);
  const corps=k=>k?corpsN(k):'État-major';
  const nom=u=>u.lg?.leg?.n||u.nom116||uName(u);
  const fmt=n=>Math.round(n).toLocaleString('fr-FR');
  const traits=g=>g?.tr?.map(t=>TRAITS[t]?.n).filter(Boolean).join(', ')||'Sans spécialité';
  const patrouille=a=>!a.inG&&(!a.scoutT||S.day>=a.scoutT)&&foodDays(a)>=7&&!S.par?.some(p=>p.a===a.id&&p.k==='scout');
  const traditions={fra:'Maison du roi',ang:'Expéditions',esp:'Tercios',hol:'École des Provinces',por:'Outre-mer'};
  const rang=()=>cal(Math.floor(S.day)).year>=1660?2:1;
  const plafond=()=>500*rang();
  const deficit=u=>Math.max(0,Math.floor(UT[u.t].men-u.men));
  const politique=f=>S.commandement150?.[f]||{};
  const creer=f=>((S.commandement150??={})[f]??={reserve:0});
  // La mémoire appartient à l'unité, jamais à son rang dans l'armée.
  const date170=jour=>{
    const c=cal(Math.floor(jour));
    return (c.dm===1?'1er':c.dm)+' '+['janv.','févr.','mars','avr.','mai','juin','juil.','août','sept.','oct.','nov.','déc.'][c.mo]+' '+c.year;
  };
  const ecole=n=>n?.port?'École des ports':n&&n.i===N[capOf(ME())]?.i?'Maison de la capitale':'Milice provinciale';
  const coutumes=n=>n?.port?'Retour au port d’origine · −4 fatigue':ecole(n)==='Maison de la capitale'?'À la levée · +1 XP':'Au pays · +2 moral';
  function noter(u,texte){
    const fiche=u.service170;
    if(!fiche)return;
    const fait=date170(S.day)+' · '+texte;
    if(fiche.journal[0]!==fait)fiche.journal=[fait,...fiche.journal.slice(0,11)];
  }
  function inscrire(a,u,n=null){
    if(u.service170)return;
    const p=creer(a.side);
    p.dernier=(p.dernier||0)+1;
    u.service170={numero:p.dernier,ville:n?.id||'',debut:Math.floor(S.day),chef:a.id,commandant:a.name,journal:[],premier:a.name};
    if(n&&ecole(n)==='Maison de la capitale')u.xp=(u.xp||0)+1;
    noter(u,n?'Levé à '+n.n+' · '+ecole(n):'Au registre de '+a.name+(N[a.at]?' à '+N[a.at].n:''));
  }
  // Le pont appelle ce relevé à l’initialisation et après les changements de situation.
  window.relever170=()=>{
    if(!admis()||S.over)return;
    for(const a of armee())for(const u of a.units){
      inscrire(a,u);
      if(u.service170.chef!==a.id||u.service170.commandant!==a.name){
        u.service170.commandant=a.name;
        u.service170.chef=a.id;
        noter(u,'Passe sous les ordres de '+a.name);
      }
    }
  };
  const recruter=addRecruit;
  addRecruit=function(i,f,t){
    if(!admis()||f!==ME()||NC(t))return recruter.apply(this,arguments);
    const avant=new Set(S.armies.filter(a=>a.side===f).flatMap(a=>a.units));
    const r=recruter.apply(this,arguments);
    for(const a of S.armies)if(a.side===f&&!a.g)for(const u of a.units)
      if(!avant.has(u)&&u.t===t)inscrire(a,u,N[i]);
    return r;
  };
  const resultat=applyResult;
  applyResult=function(b){
    if(!admis()||!b)return resultat.apply(this,arguments);
    const vus=armee().filter(a=>b.att?.includes(a.id)||b.def?.includes(a.id))
      .flatMap(a=>a.units.map(u=>({u,men:u.men,b:u.lg?.b||0,v:u.lg?.v||0,grade:chev(u)})));
    const r=resultat.apply(this,arguments);
    for(const x of vus)if(x.u.lg?.b>x.b){
      const u=x.u;
      noter(u,(u.lg.v>x.v?'Victoire':'Défaite')+' · '+battleTitle(b)+' · '+fmt(Math.max(0,x.men-u.men))+' pertes');
      if(chev(u)>x.grade)noter(u,CHEV_W[chev(u)]);
    }
    window.relever170();
    return r;
  };
  const ambition=g=>!g?'Sans affectation':g.promo?'Commandement obtenu':hasTr(g,'fouge')||hasTr(g,'tem')?'Impatient de commander':hasTr(g,'prud')?'Prudent, soucieux de ses hommes':stars(g)>=2?'Aspire au commandement':'Souhaite faire ses preuves';
  const fidelite=g=>Math.max(0,Math.min(100,Math.round(100-(g?.jal||0))));
  const tension=a=>a.mut?'Mutinerie · désertions quotidiennes':(a.mor??70)<20&&((a.food??1)<=0||S.gold[a.side]<=0)?'Danger de mutinerie':a.fat>=70?'Épuisement':(a.mor??70)<40?'Moral fragile':'Discipline stable';
  function discipline(a){
    if(!base(a))return;
    const ici=N[a.at];
    const local=a.units.some(u=>u.service170?.ville===ici.id);
    if(local&&ici.port)a.fat=Math.max(0,(a.fat||0)-4);
    if(local&&ecole(ici)==='Milice provinciale')a.mor=Math.min(100,(a.mor??70)+2);
  }
  function echeances(){
    for(const h of S.gens)if(h.side===ME()&&!h.dead&&!h.promo&&h.promesse170!=null&&S.day>=h.promesse170){
      delete h.promesse170;
      h.jal=Math.min(100,(h.jal||0)+30);
      log(h.name+' attendait son commandement. Promesse rompue · +30 jalousie.');
    }
  }
  function mission(a){
    if(a.mission150!=='initiative'||!calme(a)||a.at!=null&&S.siege?.[N[a.at].id])return;
    const h=genOf(a);
    if(!h||woundOf(h))return;
    const prudent=hasTr(h,'prud'),seuil=prudent?35:55;
    if(base(a)&&((a.fat||0)>=seuil||(a.mor??70)<45||foodDays(a)<10)){
      a.fat=Math.max(0,(a.fat||0)-6);
      a.mor=Math.min(100,(a.mor??70)+3);
      a.rapport170='Repos en ville · fatigue −6, moral +3';
    }else if(!a.inG&&(a.fat||0)<seuil&&(a.mor??70)>=45&&foodDays(a)>=10&&patrouille(a)){
      sendScouts(a);
      a.rapport170='Reconnaissance locale';
    }else a.rapport170='Maintien sur place';
    a.rapport170=date170(S.day)+' · '+a.rapport170;
    log(a.name+' · '+a.rapport170);
  }
  // Renforts préparés et payés au préalable. Aucun prélèvement automatique dans le trésor.
  function renforcer(a,p){
    let n=0;
    for(const u of a.units.slice().sort((x,y)=>Number(!!y.service170?.priorite)-Number(!!x.service170?.priorite)||deficit(y)/UT[y.t].men-deficit(x)/UT[x.t].men)){
      const q=Math.min(deficit(u),p.reserve,100*rang()-n);
      if(q>0){u.men+=q;p.reserve-=q;n+=q;noter(u,fmt(q)+" remplaçants à "+N[a.at].n)}
    }
    return n;
  }
  const precedent=window.cloture130;
  window.cloture130=()=>{
    precedent();
    if(!admis()||S.over||politique(ME()).mois===mois())return;
    const p=creer(ME());p.mois=mois();
    echeances();
    const ordre=armee().sort((a,b)=>Number(!!b.priorite170)-Number(!!a.priorite170)||(a.mor??70)-(b.mor??70)||a.id-b.id);
    for(const a of ordre){
      discipline(a);mission(a);
      if(a.renfort150&&base(a)&&p.reserve>0){
        const n=renforcer(a,p);
        if(n)log(a.name+' reçoit '+n+' hommes de la réserve.');
      }
      if(a.mission150==='veille'&&calme(a)&&patrouille(a))sendScouts(a);
      if(a.mission150==='repos'&&base(a))a.fat=Math.max(0,(a.fat||0)-6);
    }
    // Répartir les grandes forces de l'IA avec les officiers présents uniquement.
    for(const a of S.armies){
      if(a.side===ME()||!isMajor(a.side)||!troupe(a)||a.units.length<8||!base(a)||!genOf(a))continue;
      if(!subsOf(a).length){
        const g=S.gens.find(g=>g.side===a.side&&!g.dead&&g.army==null&&g.sub==null&&!g.trav&&g.at===a.at&&!woundOf(g));
        if(g)addSub(a,g,true);
      }
      if(subsOf(a).length)autoCorps(a,'eq');
      if(!a.units.some(u=>u.gd))pickGuard(a);
    }
  };
  // Les avantages des doctrines restent modestes et suivent le régiment en bataille.
  const mods=battleMods;
  battleMods=function(b,a,role,u){
    const r=mods.apply(this,arguments);
    if(!admis()||!a||!u||a.side!==ME())return r;
    const d=politique(a.side).doctrine;
    if(d==='elan'){r.a*=1.05;r.d*=.97}
    if(d==='ligne'){r.d*=1.05;r.a*=.97}
    if(d==='pays'){
      if(a.side==='fra'&&isCavK(UT[u.t].k))r.a*=1.08;
      if(a.side==='esp'&&!isCavK(UT[u.t].k))r.m*=1.06;
      if(a.side==='hol'&&role==='def')r.d*=1.06;
      if(['ang','por'].includes(a.side)&&ownerAt(a.x,a.y)!==a.side)r.m*=1.07;
    }
    return r;
  };
  function lever(n,t){
    const ancien=sel;
    try{
      sel={n:n.i};renderSide();
      const bouton=Array.from($('side').querySelectorAll('[data-rec]')).find(b=>+b.dataset.n===n.i&&b.dataset.rec===t);
      if(!bouton||bouton.disabled)return 'Levée indisponible. Vérifiez la ville, ses réserves et le trésor.';
      bouton.click();
      return S.q[n.id]?'Levée enregistrée à '+n.n+'.':'Aucune levée lancée. Consultez l’atelier T.';
    }finally{sel=ancien}
  }
  const ligne=(id,nom,texte)=>({id:String(id),nom,texte});
  const indic=(nom,valeur)=>({nom,valeur:String(valeur)});
  let dernier,serie=0;
  function construire(req){
    const liste=armee(),a=liste.find(x=>x.id===Number(req.chef))||liste[0],f=ME();
    const onglet=req.onglet||'rangs',options=new Map();
    const p={titre:'État-major',lignes:[],actions:[],indicateurs:[],corps:[],chefs:liste.map(x=>x.id),onglet,id:'',chefId:a?.id||0};
    const ordre=(id,nom,texte,fn,cache=false)=>{
      options.set(id,fn);
      if(!cache)p.actions.push({id,nom,texte});
    };
    if(!a){p.detail='Aucune armée disponible.';return {p,options}}
    const n=N[a.at],g=genOf(a),C=corpsOf(a),sg=n&&S.siege?.[n.id],repos=calme(a)&&!sg;
    const pays=politique(f);
    p.titre=a.name+'   ·   '+(n?.n||'En campagne');
    p.indicateurs=[indic('Armée',fmt(armyMen(a))),indic('Moral',fmt(a.mor??65)+'/100'),indic('Vivres',foodDays(a)+' jours'),indic('Trésor',or()+' or')];
    function choisir(lignes){
      p.lignes=lignes;
      p.id=lignes.find(l=>l.id===String(req.id))?.id||lignes[0]?.id||'';
      return lignes.findIndex(l=>l.id===p.id);
    }
    if(onglet==='rangs'){
      const i=choisir(a.units.map((u,i)=>ligne(i,nom(u)+' · '+(i+1),fmt(u.men)+' h   ·   '+corps(u.cp||0)+(u.gd?'   ·   Garde':'')+'   ·   '+(u.xp||0)+' XP')));
      const u=a.units[i];
      const honneur=(u.lg?.v||0)>=5?'Garde d’honneur':(u.lg?.v||0)>=2?'Décoré':chev(u)>0?'Vétéran':'Recrue';
      p.detail=honneur+' · sous les ordres de '+(C[u.cp||0]?.g?.name||a.name)+'   ·   '+fmt(u.men)+' / '+fmt(UT[u.t].men)+' hommes.\n'+
        (u.lg?.b||0)+' batailles, '+(u.lg?.v||0)+' victoires, '+(u.pertes116||0)+' pertes consignées. '+(u.gd?'Garde du chef.':'')+
        '\n'+(repos?'Glissez un régiment vers un corps ou choisissez une affectation.':'Organisation suspendue pendant la marche ou le siège.');
      p.mobile=repos;
      p.corps=C.map(c=>({id:c.k,nom:c.g?.name||corps(c.k),effectif:c.u.length}));
      if(repos){
        ordre('garde',u.gd?'Retirer de la garde':'Nommer à la garde','Une garde par armée, auprès du chef',()=>{
          const actif=!!u.gd;a.units.forEach(x=>x.gd=0);u.gd=actif?0:1;u.cp=0;
        });
        for(const c of C)if(c.k!==(u.cp||0))ordre('corps/'+i+'/'+c.k,corps(c.k),c.g?.name||a.name,()=>{u.cp=c.k;u.gd=0});
        for(let j=0;j<a.units.length;j++)if(j!==i)for(const c of C){
          const x=a.units[j];
          if(c.k!==(x.cp||0))ordre('corps/'+j+'/'+c.k,'','',()=>{x.cp=c.k;x.gd=0},true);
        }
      }
    }else if(onglet==='livret'){
      const i=Math.max(0,Math.min(a.units.length-1,Math.floor(+req.unite||0)));
      p.unite=i;p.insigne=chev(a.units[i]);p.suivante=(i+1)%a.units.length;
      const u=a.units[i],s=u.service170,lg=u.lg||{};
      const ville=N[NI[s.ville]],grade=CHEV_W[chev(u)]||'Recrues';
      p.titre=nom(u)+' · n° '+s.numero;
      p.indicateurs=[indic('Effectif',fmt(u.men)),indic('Expérience',(u.xp||0)+' XP'),indic('Victoires',(lg.v||0)+' / '+(lg.b||0)),indic('Pertes',fmt(u.pertes116||0))];
      const dates=s.journal.length?s.journal:(u.memoire116||[]);
      choisir([ligne('identite','État de service',grade+(s.priorite?' · Prioritaire':'')+(s.citation?' · Cité à l’ordre':'')),
        ligne('origine','Origine',ville?ville.n+' · '+ecole(ville):'Déjà sous les drapeaux'),
        ligne('faits','Hauts faits',lg.leg?.n||LEGE.gloire(u).toLocaleString('fr-FR',{maximumFractionDigits:1})+' / 5 de gloire'),
        ...dates.map((x,j)=>ligne('date'+j,x.split(' · ')[0],x.split(' · ').slice(1).join(' · ')))]);
      p.detail=p.id==='origine'?(ville?ville.n+' · '+coutumes(ville)+'. Effet local à la clôture, une fois par armée.':'Lieu de levée inconnu. Premier chef consigné · '+s.premier+'.') :
        p.id==='faits'?((lg.hf||[]).slice(-4).reverse().join('\n')||'Aucun haut fait au registre.')+'\nLégende à partir de 2 victoires et 5 points de gloire.' :
        p.id.startsWith('date')?dates[Number(p.id.slice(4))]:
        grade+' · '+nom(u)+' nº '+s.numero+'. '+(s.citation?'Cité le '+s.citation+'. ':'')+'Sous les ordres de '+a.name+'.\n'+
        (dates[0]||'')+'\nChevrons à 2, 6 et 12 XP. Les exercices seuls permettent d’atteindre 2 XP.';
      if(base(a)&&!NC(u.t)&&(u.xp||0)<2&&s.exercice!==mois()&&(a.fat||0)<=90)
        ordre('exercice','Exercer le régiment','15 or · +1 XP, +5 fatigue',()=>{
          if(or()<15)return 'Trésor insuffisant.';
          S.gold[f]-=15;a.fat=(a.fat||0)+5;u.xp=(u.xp||0)+1;s.exercice=mois();
          noter(u,'Exercice à '+n.n+' · '+u.xp+' XP');
          return 'Exercice terminé. Prochain exercice le mois suivant.';
        });
      if(repos&&!s.citation&&chev(u)>=1&&lg.v>=1)
        ordre('citation','Citer à l’ordre','Une fois · +4 moral',()=>{
          s.citation=date170(S.day);a.mor=Math.min(100,(a.mor??70)+4);
          noter(u,'Citation après '+lg.v+' victoire(s)');return 'Le régiment est cité à l’ordre de l’armée.';
        });
      ordre('prioritaire',s.priorite?'Lever la priorité':'Priorité aux renforts','Avant les autres régiments de cette armée',()=>{
        s.priorite=!s.priorite;noter(u,s.priorite?'Renforts prioritaires':'Retour au rang normal');
        return s.priorite?'Prioritaire si les renforts sont délégués.':'Priorité levée.';
      });
    }else if(onglet==='chefs'){
      const i=choisir(C.map(c=>ligne(c.k,c.g?.name||corps(c.k),corps(c.k)+'   ·   '+c.u.length+' régiments   ·   '+(c.g?.xp||0)+' XP')));
      const h=C[i].g;
      p.detail=traits(h)+'   ·   '+(woundOf(h)?'Blessé pour '+woundOf(h)+' jours':'Disponible')+'\n'+
        (h?.bat||0)+' combats en second   ·   Jalousie '+Math.round(h?.jal||0)+'/100'+
        (i&&typeof areRivals==='function'&&areRivals(g,h)?'   ·   Rivalité avec le chef':'')+
        '\n'+(repos?'Détacher conserve le lien. Promouvoir crée une armée indépendante.':'Réorganisation impossible pendant les opérations.');
      if(h){
        const rival=i?null:nearRival(a);
        p.indicateurs=[indic('Étoiles',stars(h)),indic('Fidélité',fidelite(h)+'/100'),indic('Combats',h.bat||0),indic('Corps',C[i].u.length+' rég.')];
        p.detail=ambition(h)+'. '+(h.promesse170!=null?'Promouvoir avant le '+date170(h.promesse170)+'. ':'')+p.detail+
          (rival?'\nRivalité avec '+rival.o.name+' · −'+Math.round((1-rival.r.k)*100)+' % ensemble.':'')+
          (i?'\nÀ 60 de jalousie il réclame une promotion. Dès 85, il peut partir.':'');
      }
      if(repos&&!i){
        if(base(a)&&C.length<=MAXSUB&&!a.det){
          const libre=grFree(n.i).find(x=>!woundOf(x));
          if(libre)ordre('second','Nommer un second',libre.name+' · répartition équilibrée',()=>{addSub(a,libre);autoCorps(a,'eq')});
          else ordre('second','Recruter un second','70 or · officier local et corps équilibré',()=>{
            if(or()<70)return 'Trésor insuffisant.';
            const x=mkGen(f,nextGen(f));S.gens.push(x);addSub(a,x);autoCorps(a,'eq');S.gold[f]-=70;
          });
        }
        if(C.length>1)for(const [k,label] of [['eq','Équilibrer les corps'],['armes','Par spécialité']])
          ordre(k,label,'La garde reste au chef',()=>autoCorps(a,k));
        ordre('elite','Choisir la garde','Privilégier les vétérans du chef',()=>pickGuard(a));
      }else if(repos&&i){
        if(C[i].u.length&&C[i].u.length<a.units.length&&!woundOf(h))for(const k of ['det','promo'])
          ordre(k,k==='det'?'Détacher le corps':'Promouvoir le second',k==='det'?'Mission autonome avec retour possible':'Commandement indépendant',()=>{
            const d=splitCorps(a,i,k);
            if(!d)return 'Détachement impossible.';
            if(k==='promo'&&h.promesse170!=null){
              delete h.promesse170;d.mor=Math.min(100,(d.mor??70)+4);
              for(const u of d.units)noter(u,'Promotion de '+h.name+' · promesse tenue');
            }
            d.bag=a.bag;d.fat=a.fat||0;d.inG=!!a.inG;
            return d.name+' commande '+d.units.length+' régiments.';
          });
        if(h&&!h.promo&&!h.engagement170&&!woundOf(h)&&C[i].u.length&&C[i].u.length<a.units.length)
          ordre('promesse','Promettre un grade','3 clôtures · +30 jalousie en cas de rupture',()=>{
            h.promesse170=(mois()+3)*30;h.engagement170=true;h.jal=Math.max(0,(h.jal||0)-15);
            return 'Promouvoir avant le '+date170(h.promesse170)+' pour gagner 4 de moral.';
          });
        ordre('liberer','Libérer l’officier','Ses régiments reviennent au chef',()=>dropSub(a,i));
      }
    }else if(onglet==='liaisons'){
      const autres=liste.filter(x=>x!==a);
      const j=choisir(autres.map(x=>ligne(x.id,x.name,fmt(armyMen(x))+' h   ·   '+fmt(Math.hypot(x.x-a.x,x.y-a.y))+' km'+(a.det?.p===x.id?'   ·   Armée mère':''))));
      const b=autres[j];
      p.detail='Placez les armées à moins de 6 km, à l’arrêt et hors siège. Le transfert emporte une part des vivres.';
      if(b&&repos&&calme(b)&&!S.siege?.[N[b.at]?.id]&&Math.hypot(a.x-b.x,a.y-b.y)<=6){
        const reunion=a.units.length+b.units.length<=MAXU;
        if(a.det?.p===b.id&&reunion&&subsOf(b).length<MAXSUB&&!subsOf(a).length)
          ordre('retour','Rejoindre le chef',b.name+' retrouve son second et son corps',()=>rejoin(a)?'Corps réintégré.':'Retour impossible.');
        if(a.units.length>1&&b.units.length<MAXU){
          const disponibles=a.units.filter(x=>!x.gd);
          const u=disponibles.find(x=>x===a.units[req.unite])||disponibles[0];
          p.unite=a.units.indexOf(u);
          p.suivante=a.units.indexOf(disponibles[(disponibles.indexOf(u)+1)%disponibles.length]);
          if(u)ordre('transfert','Céder un régiment',nom(u)+' · '+(p.unite+1)+' → '+b.name,()=>{if(moveUnit(a,b,u)){u.cp=0;u.og=b.gen;return 'Transfert réalisé.'}return 'Transfert refusé.'});
        }
        if(reunion&&!a.det&&!b.det&&!subsOf(b).length&&subsOf(a).length<MAXSUB&&genOf(b))
          ordre('fusion','Réunir les armées',b.name+' devient second de '+a.name,()=>{
            const h=genOf(b);
            for(const u of b.units){u.og=h.id;u.cp=0;u.gd=0}
            mergeInto(a,b);b.gen=null;addSub(a,h,true);syncGens();
          });
      }
    }else if(onglet==='recrues'){
      const villes=N.filter(x=>!x.col&&ownerN(x.i)===f&&x.size>=1).sort((x,y)=>Number(y.i===a.at)-Number(x.i===a.at));
      const ville=villes[choisir(villes.map(x=>ligne(x.id,x.n,S.q[x.id]?uName(S.q[x.id])+' · '+S.q[x.id].d+' jours':S.siege[x.id]?'Siège':'File libre')))];
      p.detail='Atelier T pour les tenues, les drapeaux et les modèles personnalisés.\nLes villes conservent leurs propres files et leurs conditions de levée.';
      if(ville)p.detail=ecole(ville)+' · '+coutumes(ville)+'.\n'+p.detail;
      if(ville&&!S.q[ville.id]&&!S.siege[ville.id]){
        const pool=recPool(f,ville);
        const deb=Math.max(0,Math.min(Math.floor((pool.length-1)/4),Number(req.pageUnites)||0))*4;
        p.pages=Math.ceil(pool.length/4);
        for(const t of pool.slice(deb,deb+4))ordre('lever/'+t,UT[t].n,UT[t].cost+' or de base · '+TRAIN[UT[t].k]+' jours',()=>lever(ville,t));
      }
    }else if(onglet==='reserve'){
      choisir([ligne('reserve','Réserve du royaume',(pays.reserve||0)+' / '+plafond()+' hommes'),ligne('renfort',a.name,a.renfort150?'Remplacements délégués':'Gestion directe')]);
      p.detail='Manque dans cette armée · '+fmt(a.units.reduce((s,u)=>s+deficit(u),0))+' hommes.\nLes renforts supplémentaires sont pris en ville amie à chaque clôture, dans la limite de '+100*rang()+' hommes par armée.\nLa réserve est commune aux chefs. Les armées en marche attendent leur retour.';
      if((pays.reserve||0)+100<=plafond()&&base(a))ordre('mobiliser','Mobiliser 100 hommes','25 or · réserve commune',()=>{
        if(or()<25)return 'Trésor insuffisant.';
        S.gold[f]-=25;creer(f).reserve+=100;
      });
      ordre('renfort',a.renfort150?'Suspendre les renforts':'Déléguer les renforts','Aucun achat automatique',()=>{a.renfort150=!a.renfort150});
      if(a.renfort150)ordre('premiere',a.priorite170?'Retirer la priorité':'Servir en premier','À égalité, moral le plus bas en premier',()=>{a.priorite170=!a.priorite170});
      p.detail=(a.priorite170&&a.renfort150?'Armée prioritaire. ':'')+p.detail+' Le livret permet de privilégier un régiment.';
    }else if(onglet==='service'){
      choisir([ligne('mission','Mission',({initiative:'Initiative du chef',veille:'Reconnaissance',repos:'Récupération'})[a.mission150]||'Ordres directs'),
        ligne('discipline','Discipline',tension(a)),ligne('marche','Ordre de marche',MO[a.mo||'col'].n),ligne('place','Garnison et patrouilles',n?.n||'En campagne'),ligne('travaux','Génie et sièges',fmt(matOf(a))+' de matériel')]);
      if(p.id==='mission'){
        p.detail='Fatigue '+fmt(a.fat||0)+' / 100   ·   '+(a.inG?'Sortez de la garnison pour envoyer des éclaireurs.':'Prochaine reconnaissance dans '+Math.max(0,Math.ceil((a.scoutT||0)-S.day))+' jours.');
        if(calme(a)&&patrouille(a))ordre('scout','Envoyer les éclaireurs','Départ immédiat · risques en route',()=>{sendScouts(a)});
        for(const [k,label,texte] of [['veille','Surveiller les environs','Éclaireurs à chaque clôture hors garnison'],['repos','Organiser le repos','−6 fatigue par mois en ville amie'],['direct','Révoquer la mission','Retour aux ordres directs']])
          if((a.mission150||'direct')!==k)ordre(k,label,texte,()=>{a.mission150=k});
        if(a.mission150!=='initiative')ordre('initiative','Initiative du chef','Repos ou reconnaissance sans dépense',()=>{a.mission150='initiative';delete a.rapport170});
        else p.detail='Le chef choisit à la clôture. Repos en ville si fatigue ≥ '+(g&&hasTr(g,'prud')?35:55)+', moral < 45 ou vivres < 10 jours. Sinon, reconnaissance si possible.\n'+(a.rapport170||'En attente de la clôture.');
      }else if(p.id==='discipline'){
        p.detail=tension(a)+' · fatigue '+fmt(a.fat||0)+'/100. Sous 20 de moral, une pénurie ou une solde impayée risque de déclencher une mutinerie. Les mutins perdent 0,3 % de leurs effectifs par jour.';
        if(a.mut){
          const cout=Math.max(20,a.units.length*4);
          ordre('prime','Verser une prime',cout+' or · +20 moral, fin de mutinerie',()=>{if(or()<cout)return 'Trésor insuffisant.';donativum(a)});
        }else if(base(a)&&a.conge170!==mois()&&((a.fat||0)>0||(a.mor??70)<65)){
          ordre('conge','Accorder des congés','20 or · −12 fatigue, +5 moral',()=>{
            if(or()<20)return 'Trésor insuffisant.';
            S.gold[f]-=20;a.conge170=mois();a.fat=Math.max(0,(a.fat||0)-12);a.mor=Math.min(100,(a.mor??70)+5);
          });
        }
      }else if(p.id==='marche'){
        p.detail='En vigueur · '+MO[a.mo||'col'].n+'. '+MO[a.mo||'col'].d+'.';
        if(!sg)for(const [k,m] of Object.entries(MO))if(k!==(a.mo||'col'))
          ordre('marche/'+k,m.n,({ag:'−8 % de vitesse · surprise réduite',nuit:'+20 % de vitesse · +5 fatigue par jour',col:'Retour à la vitesse normale'})[k],()=>{a.mo=k==='col'?undefined:k});
      }else if(p.id==='place'){
        p.detail=base(a)?n.n+'   ·   '+(a.inG?'En garnison':'À l’extérieur')+'   ·   '+patsAt(n.i).length+' patrouilles.':'Stationnez dans une ville amie hors siège.';
        if(base(a)){
          if(a.inG)ordre('sortie','Quitter la garnison','Reprendre la campagne',()=>{a.inG=false;a.garGo=null});
          else if(canGar(a))ordre('entrer','Entrer en garnison',n.n,()=>garEnter(a));
          if(patsAt(n.i).filter(x=>x.side===f).length<patMax(n))
            ordre('patrouille','Lever une patrouille',VIS.patCost+' or · surveillance locale',()=>{
              if(or()<VIS.patCost)return 'Trésor insuffisant.';
              S.gold[f]-=VIS.patCost;raisePatrol(n.i,f);computeVis();
            });
        }
      }else if(sg&&sg.side===f&&sg.a===a.id){
        p.detail='Siège de '+n.n+'   ·   '+fmt(sg.d)+' / '+fmt(sg.need)+' jours. '+(sg.breach?'Brèche ouverte.':sg.mine?'Travaux en cours.':'')+'\nSort de la place · '+(({ep:'clémence',pil:'pillage'})[sg.sack]||'sans consigne')+'. B ouvre la conduite du siège.';
        if(!sg.negT||sg.negT<=S.day)ordre('parler','Négocier la reddition','Refus · attendre dix jours',()=>negotiate(a,n.i,false)?'Reddition acceptée.':'Reddition refusée.');
        if(!sg.mine&&!sg.breach)ordre('mine','Travaux de siège','Engager les travaux',()=>startMine(a,n.i));
        ordre('ep','Épargner','Préserver la ville',()=>{sg.sack='ep'});
        ordre('pil','Piller','Butin et moral au prix de la ruine',()=>{sg.sack='pil'});
      }else{
        p.detail='Matériel '+matOf(a)+' / '+matCap(a)+'. Les ponts exigent un passage disponible près d’une rivière. Les décisions de siège apparaissent pour le chef assiégeant.';
        if(canBuy(a)&&matOf(a)<matCap(a))ordre('materiel','Acquérir du matériel',matPrice(a)+' or · jusqu’à 10 unités',()=>buyMat(a));
        if(a.gch)ordre('annuler','Suspendre le chantier','Récupération partielle',()=>stopBridge(a));
        else if(bridgeSite(a))for(const [k,x] of Object.entries(GBRK))if(matOf(a)>=x.m)
          ordre('pont/'+k,x.n,x.m+' de matériel',()=>startBridge(a,k));
      }
    }else if(onglet==='doctrine'){
      const paysEffet={fra:'Cavalerie · attaque +8 %',esp:'Hors cavalerie · moral +6 %',hol:'En défense · défense +6 %',ang:'À l’étranger · moral +7 %',por:'À l’étranger · moral +7 %'};
      const doctrines=[['pays',traditions[f],paysEffet[f]],['elan','Élan','Attaque +5 %, défense −3 %'],['ligne','Ligne','Défense +5 %, attaque −3 %'],['libre','Sans doctrine','Aucun modificateur']];
      const i=choisir(doctrines.map(([k,label,txt])=>ligne(k,label,(k===(pays.doctrine||'libre')?'En vigueur   ·   ':'')+txt)));
      const [k,label,txt]=doctrines[i];
      p.detail=txt+'. Effet sur les régiments lors du transfert en bataille tactique.\n'+
        'Une réforme par mois pour tout le royaume. En 1660, la capacité des réserves et le débit des renforts doublent.';
      if(k!==(pays.doctrine||'libre')&&pays.reforme!==mois())ordre('adopter','Adopter la doctrine',label+' · 40 or',()=>{
        if(or()<40)return 'Trésor insuffisant.';
        S.gold[f]-=40;Object.assign(creer(f),{doctrine:k,reforme:mois()});
      });
    }
    return {p,options};
  }
  window.commandement150=req=>{
    if(!admis()||S.over||S.cur||NAVQ.length)return {};
    window.relever170();
    let {p,options}=construire(req);
    const cle=()=>JSON.stringify([ME(),S.day,S.gold[ME()],p.chefId,p.onglet,p.id,p.titre,p.detail,p.unite,req.pageUnites||0,p.lignes,p.corps,[...options.keys()]]);
    if(req.action){
      const ok=req.chef===p.chefId&&req.id===p.id&&dernier?.s===S&&dernier.numero===req.numero&&dernier.cle===cle()&&options.has(req.action);
      dernier=null;
      const r=ok?options.get(req.action)():'Ordre périmé. Relisez le dossier.';
      window.relever170();
      ({p,options}=construire(req));
      p.message=typeof r==='string'?r:r===false?'Ordre impossible.':'Ordre exécuté.';
    }
    p.numero=++serie;
    dernier={s:S,numero:serie,cle:cle()};
    return p;
  };
}
module.exports={installer};
