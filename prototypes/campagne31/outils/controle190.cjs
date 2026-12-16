'use strict';
// Données transmises une seule fois au moteur hors ligne, sans dupliquer l'atlas.
function source(){
  const fs=require('node:fs'),path=require('node:path');
  const lignes=['lieux180.gd','royaume210.gd'].flatMap(f=>{
    const texte=fs.readFileSync(path.join(__dirname,'..',f),'utf8');
    const table=texte.split('const LIEUX := [')[1].split(/\r?\n\]/)[0].trim().replace(/,\s*$/,'');
    return JSON.parse('['+table+']');
  });
  if(new Set(lignes.map(l=>l[0])).size!==lignes.length)throw Error('Identifiant de localité en double');
  const exercice=process.env.BNW_PROFIL_ISOLE==='oui'&&!!process.env.BNW_MESURES&&
    process.env.BNW_EXERCICE190==='oui'&&fs.existsSync(path.join(__dirname,'essai_190.gd'));
  return '('+installer+')('+JSON.stringify(lignes)+','+exercice+')';
}

// Exécuté dans la fermeture de la simulation. Les villes natives conservent
// leur souveraineté, leurs règles de siège et leurs véritables garnisons.
function installer(lignes,test){
  const forts=new Set('cherbourg saintlo bayeux caen falaise alencon evreux vernon boulogne montreuil abbeville doullens peronne saintquentin compiegne mantes'.split(' '));
  const sites=lignes.map(([id,nom,lon,lat,region,province,genre,bien,niveau=forts.has(id)?1:0])=>{
    const [x,y]=laeaF(lon,lat);
    const chef=genre==='chef',pont=genre==='pont',fort=niveau>0;
    return {id,nom,x,y,region,province,chef,pont,fort,bien,niveau,poids:chef?6:fort?4:pont?2:1};
  });
  const secondaires=sites.filter(n=>!n.chef);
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
    // Les occupations locales ne sont pas des cessions diplomatiques.
    for(const n of secondaires){
      const l=d.lieux[n.id]??=initial(n.niveau);
      if(!Number.isInteger(l.niveau)||l.niveau<n.niveau||l.niveau>3||!n.fort)l.niveau=n.niveau;
      if(l.pays!=='fra'&&!atWar('fra',l.pays)){
        d.nouvelle=n.nom+' revient à la France après la paix.';
        d.lieux[n.id]=initial(l.niveau);
      }else if(l.attaque&&!atWar(l.pays,l.attaque)){
        l.jours=0;l.attaque='';l.pression=0;
      }
    }
    return d;
  }
  const garnison=(n,l)=>n.fort?50+100*l.niveau+(l.renfort?100:0):n.pont?50:20;
  const duree=(n,l)=>n.fort?4+4*l.niveau+(l.renfort?4:0):2;
  const perte=n=>n.fort?3:n.pont?2:profils.get(n.province).perteOuverte;
  const cout=l=>l.niveau===1?40:l.niveau===2?70:0;
  function action(req){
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
  function etat(){
    const d=donnees(),lieux={},regions={},provinces={};
    for(const n of sites){
      const l=n.chef?{...initial(),pays:ownerN(NI[n.id])||'fra'}:d.lieux[n.id];
      const occupe=l.pays!=='fra';
      lieux[n.id]={...l,cout:cout(l),fort:n.fort,garnison:n.chef?0:garnison(n,l),duree:n.chef?0:duree(n,l),
        occupe,nation:sideName(l.pays),assaillant:l.attaque?sideName(l.attaque):''};
      for(const [table,cle] of [[regions,n.region],[provinces,n.province]]){
        const t=table[cle]??={poids:{},total:0,occupes:0,sieges:0,perte:0};
        t.poids[l.pays]=(t.poids[l.pays]||0)+n.poids;
        t.total+=n.poids;
        if(occupe){t.occupes++;if(!n.chef)t.perte+=perte(n)}
        if(l.attaque)t.sieges++;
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
    return {lieux,regions,provinces,nouvelle:d.nouvelle,renforts:secondaires.filter(n=>d.lieux[n.id].pays===ME()&&d.lieux[n.id].renfort).length};
  }
  // Une armée immobile n'investit que la localité la plus proche.
  function jour(){
    const d=donnees(),forces=new Map(),proximites=[];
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
      if(ennemi&&f[ennemi]>garnison(n,l)+(f[l.pays]||0)){
        l.pression=f[ennemi];
        if(l.attaque!==ennemi){
          l.attaque=ennemi;l.jours=0;
          d.nouvelle=(n.fort?'Siège de ':'Occupation en cours à ')+n.nom+' · '+sideName(ennemi)+'.';
        }
        if(++l.jours>=duree(n,l)){
          d.lieux[n.id]={...initial(l.niveau),pays:ennemi};
          if(test&&n.id==='caen'&&ennemi==='ang')window.controle190.exercice=false;
          d.nouvelle=n.nom+(ennemi==='fra'?' est libérée.':' change de mains · '+sideName(ennemi)+'.');
        }
      }else if(l.attaque){
        l.pression=0;
        l.jours=Math.max(0,l.jours-2);
        if(!l.jours){l.attaque='';d.nouvelle='L’investissement de '+n.nom+' est levé.'}
      }
      if(d.lieux[n.id].pays!=='fra')d.dette+=perte(n);
    }
    if(d.dette>=30){
      const cout=Math.floor(d.dette/30);
      S.gold.fra-=Math.min(cout,Math.max(0,S.gold.fra));
      d.dette%=30;
    }
    for(const [a,proches] of proximites){
      let taux=0;
      for(const n of proches){
        const l=d.lieux[n.id];
        const profil=profils.get(n.province),distance=(a.x-n.x)**2+(a.y-n.y)**2;
        if(l.pays!==a.side&&distance<=64&&atWar(a.side,l.pays))taux=Math.min(taux,n.pont?-.35:-.15);
        else if(taux>=0&&l.pays===a.side&&!l.attaque&&distance<=profil.rayon**2)
          taux=Math.max(taux,(n.pont||n.fort) ? .10 : profil.militaire==='Milices' ? .05 : 0);
      }
      if(taux&&Number.isFinite(a.food)){
        const v=a.food+a.units.length*taux;
        a.food=taux<0?Math.max(0,v):Math.max(a.food,Math.min(armyFoodMax(a),v));
      }
    }
  }
  window.controle190={indexer,prochesDe,etat,jour,action,secondaires,exercice:false};
  if(test)window.exercice190=()=>{
    pwSet('fra','ang','guerre');
    const d=donnees();
    d.lieux.bretteville={...initial(),pays:'ang'};
    d.nouvelle='Exercice en Normandie · Bretteville occupée.';
    window.controle190.exercice=true;
  };
}
module.exports={source};
