'use strict';
// Données transmises une seule fois au moteur hors ligne, sans dupliquer l'atlas.
function source(){
  const fs=require('node:fs'),path=require('node:path');
  const texte=fs.readFileSync(path.join(__dirname,'../lieux180.gd'),'utf8');
  const table=texte.split('const LIEUX := [')[1].split(/\r?\n\]/)[0].trim().replace(/,\s*$/,'');
  const lignes=JSON.parse('['+table+']');
  const exercice=process.env.BNW_PROFIL_ISOLE==='oui'&&!!process.env.BNW_MESURES&&
    process.env.BNW_EXERCICE190==='oui'&&fs.existsSync(path.join(__dirname,'essai_190.gd'));
  return '('+installer+')('+JSON.stringify(lignes)+','+exercice+')';
}

// Exécuté dans la fermeture de la simulation. Les sept villes natives conservent
// leur souveraineté, leurs règles de siège et leurs véritables garnisons.
function installer(lignes,test){
  const forts=new Set('cherbourg saintlo bayeux caen falaise alencon evreux vernon boulogne montreuil abbeville doullens peronne saintquentin compiegne mantes'.split(' '));
  const sites=lignes.map(([id,nom,lon,lat,region,province,genre,bien])=>{
    const [x,y]=laeaF(lon,lat);
    const chef=genre==='chef',pont=genre==='pont',fort=forts.has(id);
    return {id,nom,x,y,region,province,chef,pont,fort,bien,poids:chef?6:fort?4:pont?2:1};
  });
  const secondaires=sites.filter(n=>!n.chef);
  const initial=()=>({pays:'fra',renfort:false,attaque:'',jours:0});
  function donnees(){
    if(!S.controle190)S.controle190={lieux:Object.fromEntries(secondaires.map(n=>[n.id,initial()])),nouvelle:'',dette:0};
    const d=S.controle190;
    // Les occupations locales ne sont pas des cessions diplomatiques.
    for(const n of secondaires){
      let l=d.lieux[n.id]??=initial();
      if(l.pays!=='fra'&&!atWar('fra',l.pays)){
        d.nouvelle=n.nom+' revient à la France après la paix.';
        d.lieux[n.id]=initial();
      }else if(l.attaque&&!atWar(l.pays,l.attaque)){
        l.jours=0;l.attaque='';
      }
    }
    return d;
  }
  const garnison=(n,l)=>n.fort?(l.renfort?250:150):n.pont?50:20;
  const duree=(n,l)=>n.fort?(l.renfort?12:8):2;
  const perte=n=>n.fort?3:n.pont?2:1;
  function action(req){
    const n=secondaires.find(s=>s.id===req.id);
    if(!n?.fort)return 'Seules les places fortes secondaires peuvent recevoir un renfort.';
    const d=donnees(),l=d.lieux[n.id];
    if(l.pays!==ME()||l.attaque)return 'Une place libre sous votre contrôle est requise.';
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
      lieux[n.id]={...l,fort:n.fort,garnison:n.chef?0:garnison(n,l),duree:n.chef?0:duree(n,l),
        occupe,nation:sideName(l.pays),assaillant:l.attaque?sideName(l.attaque):''};
      for(const [table,cle] of [[regions,n.region],[provinces,n.province]]){
        const t=table[cle]??={poids:{},total:0,occupes:0,sieges:0,perte:0};
        t.poids[l.pays]=(t.poids[l.pays]||0)+n.poids;
        t.total+=n.poids;
        if(occupe){t.occupes++;if(!n.chef)t.perte+=perte(n)}
        if(l.attaque)t.sieges++;
      }
    }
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
      const [lon,lat]=laeaI(a.x,a.y);
      if(lon< -2||lon>4.5||lat<47.8||lat>51.5)continue;
      let choix=null,min=16;
      const proches=[];
      for(const n of secondaires){
        const r=(a.x-n.x)**2+(a.y-n.y)**2;
        if(r<=min){min=r;choix=n}
        if(r<=64)proches.push(n);
      }
      if(choix&&!a.legs?.length)presence(choix.id,a.side,a.units.reduce((s,u)=>s+u.men,0));
      if(proches.length)proximites.push([a,proches]);
    }
    for(const n of secondaires){
      const l=d.lieux[n.id],f=forces.get(n.id)||{};
      const ennemi=Object.keys(f).filter(o=>o!==l.pays&&atWar(o,l.pays)&&
        (o==='fra'||atWar(o,'fra'))).sort((a,b)=>f[b]-f[a]||a.localeCompare(b))[0];
      if(ennemi&&f[ennemi]>garnison(n,l)+(f[l.pays]||0)){
        if(l.attaque!==ennemi){
          l.attaque=ennemi;l.jours=0;
          d.nouvelle=(n.fort?'Siège de ':'Occupation en cours à ')+n.nom+' · '+sideName(ennemi)+'.';
        }
        if(++l.jours>=duree(n,l)){
          d.lieux[n.id]={...initial(),pays:ennemi};
          if(test&&n.id==='caen'&&ennemi==='ang')window.controle190.exercice=false;
          d.nouvelle=n.nom+(ennemi==='fra'?' est libérée.':' change de mains · '+sideName(ennemi)+'.');
        }
      }else if(l.attaque){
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
        if(l.pays!==a.side&&atWar(a.side,l.pays))taux=Math.min(taux,n.pont?-.35:-.15);
        else if(!taux&&l.pays===a.side&&!l.attaque&&(n.pont||n.fort))taux=.10;
      }
      if(taux&&Number.isFinite(a.food)){
        const v=a.food+a.units.length*taux;
        a.food=taux<0?Math.max(0,v):Math.max(a.food,Math.min(armyFoodMax(a),v));
      }
    }
  }
  window.controle190={etat,jour,action,secondaires,exercice:false};
  if(test)window.exercice190=()=>{
    pwSet('fra','ang','guerre');
    const d=donnees();
    d.lieux.bretteville={...initial(),pays:'ang'};
    d.nouvelle='Exercice en Normandie · Bretteville occupée.';
    window.controle190.exercice=true;
  };
}
module.exports={source};
