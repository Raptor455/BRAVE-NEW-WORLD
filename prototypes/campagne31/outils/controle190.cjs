'use strict';
// Données transmises une seule fois au moteur hors ligne, sans dupliquer l'atlas.
function source(){
  const fs=require('node:fs'),path=require('node:path');
  const routes=[];
  const lignes=['lieux180.gd','royaume210.gd'].flatMap(f=>{
    const texte=fs.readFileSync(path.join(__dirname,'..',f),'utf8');
    routes.push(...JSON.parse('['+texte.split('const ROUTES := [')[1].split(/\r?\n\]/)[0].trim().replace(/,$/,'')+']'));
    const table=texte.split('const LIEUX := [')[1].split(/\r?\n\]/)[0].trim().replace(/,\s*$/,'');
    return JSON.parse('['+table+']');
  });
  if(new Set(lignes.map(l=>l[0])).size!==lignes.length)throw Error('Identifiant de localité en double');
  const exercice=process.env.BNW_PROFIL_ISOLE==='oui'&&!!process.env.BNW_MESURES&&
    process.env.BNW_EXERCICE190==='oui'&&fs.existsSync(path.join(__dirname,'essai_190.gd'));
  const crise=process.env.BNW_PROFIL_ISOLE==='oui'&&!!process.env.BNW_MESURES&&
    process.env.BNW_EXERCICE220==='oui'&&fs.existsSync(path.join(__dirname,'essai_220.gd'));
  return '('+installer+')('+JSON.stringify(lignes)+','+exercice+','+JSON.stringify(routes)+','+crise+')';
}

// Exécuté dans la fermeture de la simulation. Les villes natives conservent
// leur souveraineté, leurs règles de siège et leurs véritables garnisons.
function installer(lignes,test,routes,crise){
  const forts=new Set('cherbourg saintlo bayeux caen falaise alencon evreux vernon boulogne montreuil abbeville doullens peronne saintquentin compiegne mantes'.split(' '));
  const sites=lignes.map(([id,nom,lon,lat,region,province,genre,bien,niveau=forts.has(id)?1:0])=>{
    const [x,y]=laeaF(lon,lat);
    const chef=genre==='chef',pont=genre==='pont',fort=niveau>0;
    return {id,nom,x,y,region,province,chef,pont,fort,bien,niveau,poids:chef?6:fort?4:pont?2:1};
  });
  const secondaires=sites.filter(n=>!n.chef);
  // Réseau local, distinct des routes de marche. La source virtuelle relie
  // tous les chefs-lieux français libres. Une seule traversée donne le chemin
  // le plus court en relais, sans privilégier une capitale.
  const voisins=new Map(sites.map(n=>[n.id,new Set()]));
  const noms=new Map(sites.map(n=>[n.id,n.nom]));
  const chefs=sites.filter(n=>n.chef);
  for(const chaine of routes){
    for(let i=1;i<chaine.length;i++){
      const a=chaine[i-1],b=chaine[i];
      voisins.get(a).add(b);
      voisins.get(b).add(a);
    }
  }
  const fortsLocaux=new Set(secondaires.filter(n=>n.fort).map(n=>n.id));
  // Retourner un seul partenaire, même si trois forts entourent la ville.
  function liaison(id,lignes){
    if(!fortsLocaux.has(id)||!lignes.has(id))return [];
    const file=[[id]],vus=new Set([id]);
    for(const chemin of file){
      if(chemin.length>3)continue;
      for(const v of voisins.get(chemin.at(-1))){
        if(vus.has(v)||!lignes.has(v))continue;
        const suite=[...chemin,v];
        if(fortsLocaux.has(v))return suite;
        file.push(suite);
        vus.add(v);
      }
    }
    return [];
  }
  let cache;
  function reseau(d){
    const fermes=new Set();
    for(const n of chefs)if((ownerN(NI[n.id])||'fra')!=='fra'||S.siege[n.id])fermes.add(n.id);
    for(const n of secondaires){
      const l=d.lieux[n.id];
      if(l.pays!=='fra'||l.attaque)fermes.add(n.id);
    }
    const cle=[...fermes].join('/');
    if(cache?.cle===cle)return cache;
    const ouverts=chefs.map(n=>n.id).filter(id=>!fermes.has(id));
    const file=ouverts.slice(),lignes=new Map(file.map(id=>[id,[id]]));
    for(const id of file){
      for(const v of voisins.get(id))if(!fermes.has(v)&&!lignes.has(v)){
        lignes.set(v,[...lignes.get(id),v]);
        file.push(v);
      }
    }
    // Points d’articulation. Une branche n'est perdue que si elle n'a
    // aucune autre voie vers l'un des chefs (racine commune '').
    const ordre=new Map(),bas=new Map(),impact=new Map();
    const depots=new Set(ouverts);
    function visiter(id,parent){
      const num=ordre.size;
      ordre.set(id,num);
      let retour=depots.has(id)?0:num,taille=1,perdus=0;
      for(const v of id?voisins.get(id):ouverts){
        if(v===parent||fermes.has(v))continue;
        if(ordre.has(v))retour=Math.min(retour,ordre.get(v));
        else{
          const t=visiter(v,id);
          taille+=t;
          retour=Math.min(retour,bas.get(v));
          if(bas.get(v)>=num)perdus+=t;
        }
      }
      bas.set(id,retour);
      impact.set(id,perdus);
      return taille;
    }
    visiter('',null);
    // Les poches isolées peuvent toucher plusieurs fois le même verrou.
    // Ne compter chacune qu'une fois par chemin de réouverture.
    const priorite=new Map(),vus=new Set();
    for(const {id} of secondaires){
      if(fermes.has(id)||lignes.has(id)||vus.has(id))continue;
      const poche=[id],bord=new Set();
      vus.add(id);
      for(const p of poche)for(const v of voisins.get(p)){
        if(fermes.has(v))bord.add(v);
        else if(!vus.has(v)){vus.add(v);poche.push(v)}
      }
      for(const v of bord)if(chefs.some(n=>n.id===v)||[...voisins.get(v)].some(u=>lignes.has(u)))
        priorite.set(v,(priorite.get(v)||0)+poche.length);
    }
    const infos=new Map();
    for(const {id} of sites){
      const ligne=lignes.get(id)||[];
      infos.set(id,{rempart:liaison(id,lignes),relie:ligne.length>0,source:noms.get(ligne[0])||'',ligne,
        front:fermes.has(id)||[...voisins.get(id)].some(v=>fermes.has(v)),
        priorite:priorite.get(id)||0,impact:impact.get(id)||0});
    }
    return cache={cle,infos,lignes};
  }
  // La même grille sert aux vivres, au contrôle et aux généraux de l'IA.
  function indexer(points){
    const grille=new Map(),cellule=v=>Math.floor(v/24);
    for(const n of points){
      const cle=cellule(n.x)+'/'+cellule(n.y);
      if(!grille.has(cle))grille.set(cle,[]);
      grille.get(cle).push(n);
    }
    return (x,y,rayon)=>{
      const r=[];
      for(let i=cellule(x-rayon);i<=cellule(x+rayon);i++)
        for(let j=cellule(y-rayon);j<=cellule(y+rayon);j++)
          for(const n of grille.get(i+'/'+j)||[])
            if((x-n.x)**2+(y-n.y)**2<=rayon*rayon)r.push(n);
      return r;
    };
  }
  const prochesDe=indexer(secondaires);
  // Profil calculé une fois par province à partir des activités de l'atlas.
  const profils=new Map();
  for(const n of sites){
    if(!profils.has(n.province))profils.set(n.province,{activites:{},forts:0,ponts:0});
    const p=profils.get(n.province);
    if(n.fort)p.forts++;
    if(n.pont){p.ponts++;continue}
    const secteur=/drap|lin\b|fil|toile|textile|soie|laine|velours/i.test(n.bien)?'Textile':
      /pêche|sel\b|port\b|marine|huître|marais|navire|morue/i.test(n.bien)?'Littoral':
      /marché|foire|commerce|négoce|relais|échange|péage/i.test(n.bien)?'Échanges':
      /fer\b|forge|bois|papier|cuir|pierre|verre|mine|métal|ardoise|tannerie|faïence/i.test(n.bien)?'Artisanat':'Terroirs';
    p.activites[secteur]=(p.activites[secteur]||0)+(['ville','chef'].includes(n.genre)?2:1);
  }
  for(const [province,p] of profils){
    const economie=Object.keys(p.activites).sort((a,b)=>p.activites[b]-p.activites[a])[0]||'Échanges';
    const militaire=p.forts>=2?'Bastions':p.ponts?'Passages':'Milices';
    const rayon=p.forts>=2?12:p.ponts?10:8;
    const perteOuverte=['Littoral','Échanges','Textile'].includes(economie)?2:1;
    profils.set(province,{economie,militaire,rayon,perteOuverte,effet:'Bourg −'+perteOuverte+' or/mois · vivres '+rayon+' km'});
  }
  const initial=(niveau=0)=>({niveau,pays:'fra',renfort:false,attaque:'',jours:0});
  function donnees(){
    if(!S.controle190)S.controle190={lieux:Object.fromEntries(secondaires.map(n=>[n.id,initial(n.niveau)])),nouvelle:'',dette:0};
    const d=S.controle190;
    d.fronts??={};
    // Les occupations locales ne sont pas des cessions diplomatiques.
    for(const n of secondaires){
      const l=d.lieux[n.id]??=initial(n.niveau);
      if(!Number.isInteger(l.niveau)||l.niveau<n.niveau||l.niveau>3||!n.fort)l.niveau=n.niveau;
      if(l.pays!=='fra'&&!atWar('fra',l.pays)){
        d.nouvelle=n.nom+' revient à la France après la paix.';
        d.lieux[n.id]=initial(l.niveau);
      }else if(l.attaque&&!atWar(l.pays,l.attaque)){
        l.jours=0;l.attaque='';delete l.coupe;delete l.liaison;l.pression=0;
      }
    }
    return d;
  }
  const garnison=(n,l)=>n.fort?50+100*l.niveau+(l.renfort?100:0):n.pont?50:20;
  // Une ligne ne peut traverser une place assiégée. Son état la veille
  // fixe donc la durée du siège, y compris après rechargement.
  const duree=(n,l,reseauLocal)=>n.fort?4+4*l.niveau+(l.renfort?4:0)-
    (l.pays==='fra'&&(l.attaque?l.coupe:!reseauLocal.lignes.has(n.id))?2:0):2;
  const perte=n=>n.fort?3:n.pont?2:profils.get(n.province).perteOuverte;
  const cout=l=>l.niveau===1?40:l.niveau===2?70:0;
  function action(req){
    if(req.action==='secours'){
      const lieu=sites.find(n=>n.id===req.id);
      if(!lieu||ME()!=='fra')return 'Secours réservés à la France.';
      const d=donnees(),civil=d.fronts[lieu.province];
      if(!civil||!aider(civil))return 'Aide déjà versée ou province rétablie.';
      if(!(S.gold.fra>=15))return 'Il faut 15 or pour envoyer des secours.';
      S.gold.fra-=15;
      civil.stabilite=Math.min(100,civil.stabilite+12);
      civil.population=Math.min(100,civil.population+4);
      civil.secours=30;
      return d.nouvelle=lieu.province+' · secours pour 30 jours.';
    }
    const n=secondaires.find(s=>s.id===req.id);
    if(!n?.fort)return 'Seules les places fortes secondaires peuvent recevoir un renfort.';
    const d=donnees(),l=d.lieux[n.id];
    if(l.pays!==ME()||l.attaque)return 'Une place libre sous votre contrôle est requise.';
    if(req.action==='ameliorer'){
      const prix=cout(l);
      if(!prix)return 'La place est déjà au niveau III.';
      if(!(S.gold[ME()]>=prix))return 'Il faut '+prix+' or pour ces travaux.';
      S.gold[ME()]-=prix;
      l.niveau++;
      return d.nouvelle=n.nom+' · fortifications de niveau '+(l.niveau===2?'II':'III')+'.';
    }
    if(req.action==='retirer'&&l.renfort){
      l.renfort=false;
      return d.nouvelle='Réserve retirée de '+n.nom+'.';
    }
    if(req.action!=='renforcer'||l.renfort)return 'Ordre de garnison sans effet.';
    if(secondaires.filter(s=>d.lieux[s.id].pays===ME()&&d.lieux[s.id].renfort).length>=3)
      return 'Trois réserves déjà déployées.';
    if(!(S.gold[ME()]>=10))return 'Il faut 10 or pour lever une réserve.';
    S.gold[ME()]-=10;
    l.renfort=true;
    return d.nouvelle=n.nom+' reçoit 100 hommes de réserve.';
  }
  const territoires=new Map();
  for(const n of sites){
    if(!territoires.has(n.province))territoires.set(n.province,[]);
    territoires.get(n.province).push(n);
  }
  // L'influence ne transfère jamais le contrôle. Le rayon de capture reste
  // de 4 km et une armée en marche ne peut investir une place.
  function influence(){
    const carte=new Map();
    for(const a of S.armies){
      if(a.g||a.ship||a.dead||a.inG||a.mut||!a.units?.length||!isMajor(a.side))continue;
      if(a.side!=='fra'&&!atWar('fra',a.side))continue;
      const hommes=a.units.reduce((total,u)=>total+u.men,0);
      if(hommes<100)continue;
      const points=(a.side==='fra'?1:-1)*(hommes>=3000?3:hommes>=1000?2:1);
      for(const n of prochesDe(a.x,a.y,18))carte.set(n.id,(carte.get(n.id)||0)+points);
    }
    for(const [id,points] of carte)carte.set(id,Math.max(-3,Math.min(3,points)));
    return carte;
  }
  // Un fort bénéficie de 50 hommes d'appui au premier contact et pendant
  // le siège (les relais intermédiaires peuvent encore être interrompus).
  function soutien(n,l,r,points){
    if(l.pays!=='fra'||n.chef)return 0;
    const lien=l.attaque?l.liaison:r.infos.get(n.id).rempart;
    const actif=lien?.length&&lien.slice(1).every(v=>r.lignes.has(v));
    return (actif?50:0)+Math.max(0,points)*10;
  }
  const vie=()=>({joursFront:0,accalmie:0,stabilite:100,population:100,secours:0});
  const aider=c=>!c.secours&&(c.stabilite<100||c.population<100);
  function evolution(c,phase,points){
    if(phase.nom!=='Sûre'){
      c.joursFront++;
      c.accalmie=0;
      const intensite=1+phase.surcout;
      // Les secours préviennent le déplacement des foyers. La présence
      // amie atténue l'usure journalière, la pression adverse l'accroît.
      c.stabilite=Math.max(0,c.stabilite-Math.max(0,intensite-Math.sign(points)-(c.secours?1:0)));
      if(!c.secours&&c.joursFront%5===0)c.population=Math.max(40,c.population-intensite);
    }else{
      if(c.joursFront&&++c.accalmie>=7)c.joursFront=c.accalmie=0;
      c.stabilite=Math.min(100,c.stabilite+1+(c.secours?1:0));
      if(c.secours||Math.floor(S.day)%3===0)c.population=Math.min(100,c.population+1);
    }
    if(c.secours)c.secours--;
  }
  const trouble=(c,phase)=>phase.nom==='Sûre'?0:
    Number(c.stabilite<75)+Number(c.population<90);
  function phases(d){
    const resultats=new Map();
    for(const [province,groupe] of territoires){
      const poids=new Map(),places=new Set();
      let siege=false,total=0;
      for(const n of groupe){
        const pays=n.chef?ownerN(NI[n.id])||'fra':d.lieux[n.id].pays;
        if(n.chef||n.fort)places.add(pays);
        if(n.chef?S.siege[n.id]:d.lieux[n.id].attaque)siege=true;
        poids.set(pays,(poids.get(pays)||0)+n.poids);
        total+=n.poids;
      }
      let nom=!siege&&poids.get('fra')===total?'Sûre':'Contestée',surcout=0;
      for(const [pays,part] of poids)if(pays!=='fra'&&2*part>total){
        const complete=!siege&&4*part>=3*total&&[...places].every(o=>o===pays);
        nom=complete?'Conquise':'Occupée';
        surcout=complete?2:1;
      }
      resultats.set(province,{nom,surcout,region:groupe[0].region});
    }
    return resultats;
  }
  function etat(){
    const d=donnees(),lieux={},regions={},provinces={},reseauLocal=reseau(d),forces=influence();
    for(const n of sites){
      const l=n.chef?{...initial(),pays:ownerN(NI[n.id])||'fra',attaque:S.siege[n.id]?.side||'',jours:Math.floor(S.siege[n.id]?.d||0)}:d.lieux[n.id];
      const occupe=l.pays!=='fra';
      const points=forces.get(n.id)||0;
      lieux[n.id]={...l,...reseauLocal.infos.get(n.id),influence:points,appui:soutien(n,l,reseauLocal,points),cout:cout(l),fort:n.fort,garnison:n.chef?0:garnison(n,l),duree:n.chef?(S.siege[n.id]?.need||0):duree(n,l,reseauLocal),
        occupe,nation:sideName(l.pays),assaillant:l.attaque?sideName(l.attaque):''};
      for(const [table,cle] of [[regions,n.region],[provinces,n.province]]){
        const t=table[cle]??={poids:{},total:0,occupes:0,sieges:0,perte:0,isoles:0,surcout:0};
        t.poids[l.pays]=(t.poids[l.pays]||0)+n.poids;
        t.total+=n.poids;
        if(occupe){t.occupes++;if(!n.chef)t.perte+=perte(n)}
        if(l.attaque)t.sieges++;
        if(!occupe&&!l.attaque&&!lieux[n.id].relie)t.isoles++;
      }
    }
    for(const [nom,p] of profils)Object.assign(provinces[nom],p);
    for(const t of [...Object.values(regions),...Object.values(provinces)]){
      const ordre=Object.keys(t.poids).sort((a,b)=>t.poids[b]-t.poids[a]||a.localeCompare(b));
      t.pays=ordre[0];t.nation=sideName(t.pays);
      t.part=Math.round(100*t.poids[t.pays]/t.total);
      t.conteste=ordre.length>1||t.sieges>0;
      delete t.poids;
    }
    for(const [nom,phase] of phases(d)){
      const p=provinces[nom];
      p.phase=phase.nom;
      p.surcout=phase.surcout;
      const c=d.fronts[nom]||vie();
      Object.assign(p,c,{aidePossible:ME()==='fra'&&aider(c),trouble:trouble(c,phase)});
      p.perte+=phase.surcout+p.trouble;
      regions[phase.region].perte+=phase.surcout+p.trouble;
      regions[phase.region].surcout+=phase.surcout;
    }
    return {lieux,regions,provinces,nouvelle:d.nouvelle,renforts:secondaires.filter(n=>d.lieux[n.id].pays===ME()&&d.lieux[n.id].renfort).length};
  }
  // Une armée immobile n'investit que la localité la plus proche.
  function jour(){
    const d=donnees(),avant=reseau(d),forces=new Map(),proximites=[];
    const points=influence();
    const presence=(id,pays,nombre)=>{
      if(!forces.has(id))forces.set(id,{});
      const f=forces.get(id);
      f[pays]=(f[pays]||0)+nombre;
    };
    if(test&&window.controle190.exercice)presence('caen','ang',1500);
    for(const a of S.armies){
      if(a.g||a.ship||a.dead||a.inG||a.mut||!a.units?.length||!isMajor(a.side))continue;
      let choix=null,min=16;
      const proches=prochesDe(a.x,a.y,12);
      for(const n of proches){
        const r=(a.x-n.x)**2+(a.y-n.y)**2;
        if(r<=min){min=r;choix=n}
      }
      if(choix&&!a.legs?.length)presence(choix.id,a.side,a.units.reduce((s,u)=>s+u.men,0));
      if(proches.length)proximites.push([a,proches]);
    }
    for(const n of secondaires){
      const l=d.lieux[n.id],f=forces.get(n.id)||{};
      const ennemi=Object.keys(f).filter(o=>o!==l.pays&&atWar(o,l.pays)&&
        (o==='fra'||atWar(o,'fra'))).sort((a,b)=>f[b]-f[a]||a.localeCompare(b))[0];
      if(ennemi&&f[ennemi]>garnison(n,l)+(f[l.pays]||0)+soutien(n,l,avant,points.get(n.id)||0)){
        l.pression=f[ennemi];
        if(l.attaque!==ennemi){
          if(n.fort&&l.pays==='fra')l.liaison=avant.infos.get(n.id).rempart;
          l.coupe=n.fort&&l.pays==='fra'&&!avant.lignes.has(n.id);
          l.attaque=ennemi;l.jours=0;
          d.nouvelle=(n.fort?'Siège de ':'Occupation en cours à ')+n.nom+' · '+sideName(ennemi)+'.';
        }
        if(++l.jours>=duree(n,l,avant)){
          d.lieux[n.id]={...initial(l.niveau),pays:ennemi};
          if(test&&n.id==='caen'&&ennemi==='ang')window.controle190.exercice=false;
          d.nouvelle=n.nom+(ennemi==='fra'?' est libérée.':' change de mains · '+sideName(ennemi)+'.');
        }
      }else if(l.attaque){
        l.pression=0;
        l.jours=Math.max(0,l.jours-2);
        if(!l.jours){l.attaque='';delete l.coupe;delete l.liaison;d.nouvelle='L’investissement de '+n.nom+' est levé.'}
      }
      if(d.lieux[n.id].pays!=='fra')d.dette+=perte(n);
    }
    for(const [nom,p] of phases(d)){
      if(p.nom==='Sûre'&&!d.fronts[nom])continue;
      const c=d.fronts[nom]??=vie();
      const pression=territoires.get(nom).reduce((s,n)=>s+(points.get(n.id)||0),0);
      evolution(c,p,pression);
      d.dette+=p.surcout+trouble(c,p);
    }
    if(d.dette>=30){
      const cout=Math.floor(d.dette/30);
      S.gold.fra-=Math.min(cout,Math.max(0,S.gold.fra));
      d.dette%=30;
    }
    const apres=reseau(d);
    for(const [a,proches] of proximites){
      let taux=0;
      for(const n of proches){
        const l=d.lieux[n.id];
        const profil=profils.get(n.province),distance=(a.x-n.x)**2+(a.y-n.y)**2;
        if(l.pays!==a.side&&distance<=64&&atWar(a.side,l.pays))taux=Math.min(taux,n.pont?-.35:-.15);
        else if(taux>=0&&l.pays===a.side&&!l.attaque&&distance<=profil.rayon**2&&
          (a.side!=='fra'||apres.lignes.has(n.id)))
          taux=Math.max(taux,(n.pont||n.fort) ? .10 : profil.militaire==='Milices' ? .05 : 0);
      }
      if(taux&&Number.isFinite(a.food)){
        const v=a.food+a.units.length*taux;
        a.food=taux<0?Math.max(0,v):Math.max(a.food,Math.min(armyFoodMax(a),v));
      }
    }
  }
  window.controle190={indexer,prochesDe,etat,jour,action,secondaires,exercice:false};
  if(crise)window.exercice220=()=>{
    pwSet('fra','ang','guerre');
    const d=donnees();
    d.lieux.valognes={...initial(),pays:'ang'};
    d.nouvelle='Cotentin · Valognes occupée, Cherbourg isolée.';
  };
  if(test)window.exercice190=()=>{
    pwSet('fra','ang','guerre');
    const d=donnees();
    d.lieux.bretteville={...initial(),pays:'ang'};
    d.nouvelle='Exercice en Normandie · Bretteville occupée.';
    window.controle190.exercice=true;
  };
}
module.exports={source};
