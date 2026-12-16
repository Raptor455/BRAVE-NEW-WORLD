'use strict';
// Une source de données pour le jeu et pour la carte. Les trois tables
// sont lues sur disque au démarrage, jamais dans une archive de partie.
function source(){
  const fs=require('node:fs'),path=require('node:path');
  const texte=fs.readFileSync(path.join(__dirname,'..','atlas240.gd'),'utf8');
  const table=k=>JSON.parse('['+texte.split('const '+k+' := [')[1].split(/\r?\n\]/)[0].trim().replace(/,$/,'')+']');
  const test=process.env.BNW_PROFIL_ISOLE==='oui'&&!!process.env.BNW_MESURES&&
    process.env.BNW_EXERCICE240==='oui'&&fs.existsSync(path.join(__dirname,'valider-europe240.cjs'));
  return '('+installer+')('+JSON.stringify(table('LIEUX'))+','+JSON.stringify(table('ROUTES'))+','+test+')';
}

function installer(lignes,routes,test){
  const sites=lignes.map(([id,nom,lon,lat,origine,province,genre,bien,niveau=0])=>{
    const [x,y]=laeaF(lon,lat),chef=genre==='chef',pont=genre==='pont',fort=!chef&&niveau>0;
    return {id,nom,x,y,origine,province,chef,pont,fort,niveau,bien,voisins:new Set(),
      poids:chef?6:fort?4:pont?2:1};
  });
  const parId=new Map(sites.map(n=>[n.id,n])),groupes=new Map(),secteurs=new Map(),cases=new Map();
  const cle=(x,y)=>Math.floor(x/16)+'/'+Math.floor(y/16);
  for(const n of sites){
    if(!groupes.has(n.province))groupes.set(n.province,[]);
    groupes.get(n.province).push(n);
    if(!secteurs.has(n.origine))secteurs.set(n.origine,[]);
    secteurs.get(n.origine).push(n);
    if(!n.chef){
      const k=cle(n.x,n.y);
      if(!cases.has(k))cases.set(k,[]);
      cases.get(k).push(n);
    }
  }
  for(const chaine of routes)for(let i=1;i<chaine.length;i++){
    const a=parId.get(chaine[i-1]),b=parId.get(chaine[i]);
    // Pas de ravitaillement automatique en traversant une frontière.
    if(a.origine!==b.origine)continue;
    a.voisins.add(b);b.voisins.add(a);
  }
  const init=(n,pays=n.origine,niveau=n.niveau)=>({pays,niveau,attaque:'',jours:0});
  function donnees(){
    const d=S.europe240??={lieux:{},provinces:{},dettes:{},nouvelle:''};
    for(const [nom] of groupes)d.provinces[nom]??={stabilite:100,population:100,joursFront:0,accalmie:0,secours:0};
    for(const n of sites){
      if(n.chef)continue;
      const l=d.lieux[n.id]??=init(n);
      if(l.pays!==n.origine&&!atWar(l.pays,n.origine))d.lieux[n.id]=init(n,n.origine,l.niveau);
      else if(l.attaque&&(!atWar(l.attaque,l.pays)||(l.attaque!==n.origine&&!atWar(l.attaque,n.origine))))
        d.lieux[n.id]=init(n,l.pays,l.niveau);
    }
    return d;
  }
  // Indexer les lignes par couronne. Une seule modification locale invalide
  // uniquement le pays concerné. Aucune destination de marche n'est modifiée.
  const caches=new Map();
  function reseau(code,groupe,lieux){
    const ferme=n=>lieux[n.id].occupe||lieux[n.id].attaque;
    const signature=groupe.filter(ferme).map(n=>n.id).join('/');
    if(caches.get(code)?.signature===signature)return caches.get(code).infos;
    function parcourir(changer){
      const ouverts=n=>n===changer?!!ferme(n):!ferme(n);
      const file=groupe.filter(n=>n.chef&&ouverts(n));
      const lignes=new Map(file.map(n=>[n,[n.id]]));
      for(const n of file)for(const v of n.voisins)if(ouverts(v)&&!lignes.has(v)){
        lignes.set(v,[...lignes.get(n),v.id]);
        file.push(v);
      }
      return lignes;
    }
    const lignes=parcourir(),infos=new Map();
    for(const n of groupe){
      const ligne=lignes.get(n)||[],relie=!!ligne.length;
      let priorite=0,impact=0,appui='',rempart=[];
      if(ferme(n))priorite=Math.max(0,parcourir(n).size-lignes.size-1);
      else if(relie&&n.voisins.size>1)impact=Math.max(0,lignes.size-parcourir(n).size-1);
      if(n.fort&&relie){
        const vus=new Set([n]),file=[[n,[]]];
        for(const [u,chemin] of file){
          if(u!==n&&u.fort){appui=u.nom;rempart=chemin;break}
          if(chemin.length<3)for(const v of u.voisins)if(!vus.has(v)&&lignes.has(v)){
            vus.add(v);file.push([v,[...chemin,v.id]]);
          }
        }
      }
      infos.set(n,{relie,ligne,source:parId.get(ligne[0])?.nom||'',priorite,impact,
        front:!!ferme(n)||[...n.voisins].some(ferme),appui,rempart,appuiBonus:appui?50:0});
    }
    caches.set(code,{signature,infos});
    return infos;
  }
  function presence(){
    const forces=new Map(),zones=new Map(),proches=[];
    function ajouter(table,n,a,men){
      if(!table.has(n))table.set(n,{});
      const f=table.get(n);
      f[a.side]=(f[a.side]||0)+men;
    }
    for(const a of S.armies){
      if(a.g||a.ship||a.dead||a.inG||a.mut||!a.units?.length||!isMajor(a.side))continue;
      let min=16,choix=null;
      const men=a.units.reduce((s,u)=>s+u.men,0),liste=[];
      for(let x=-1;x<=1;x++)for(let y=-1;y<=1;y++){
        for(const n of cases.get(cle(a.x+16*x,a.y+16*y))||[]){
          const r=(a.x-n.x)**2+(a.y-n.y)**2;
          if(r>256)continue;
          if(men>=100&&(a.side===n.origine||atWar(a.side,n.origine)))
            ajouter(zones,n,a,men>=3000?3:men>=1000?2:1);
          if(r<=min){choix=n;min=r}
          if(r<=144)liste.push([n,r]);
        }
      }
      if(choix&&!a.legs?.length)ajouter(forces,choix,a,men);
      if(liste.length)proches.push([a,liste]);
    }
    return {forces,zones,proches};
  }
  const dominant=f=>Object.keys(f).sort((a,b)=>f[b]-f[a]||a.localeCompare(b))[0]||'';
  const prix=l=>l.niveau===1?40:l.niveau===2?70:0;
  function etat(d=donnees(),troupes=presence()){
    const lieux={},provinces={},pays={};
    for(const n of sites){
      const siege=S.siege[n.id];
      const l=n.chef?{...init(n,ownerN(NI[n.id])||n.origine),attaque:siege?.side||'',jours:Math.floor(siege?.d||0)}:d.lieux[n.id];
      lieux[n.id]={...l,fort:n.fort,occupe:l.pays!==n.origine,nation:sideName(l.pays),renfort:false,
        assaillant:l.attaque?sideName(l.attaque):'',cout:prix(l)};
    }
    for(const [code,groupe] of secteurs){
      for(const [n,info] of reseau(code,groupe,lieux)){
        const l=lieux[n.id],zone=troupes.zones.get(n)||{},chef=dominant(zone);
        Object.assign(l,info);
        // Ne pas révéler les formations étrangères hors du contact local.
        l.influence=chef===ME()||zone[ME()]||l.attaque===chef?chef:'';
        const points=Object.entries(zone).reduce((s,[id,q])=>s+(id===code?q:-q),0);
        l.influenceLocale=l.influence?Math.max(-3,Math.min(3,points)):0;
        if(l.attaque&&l.liaison?.length&&l.liaison.every(id=>infos.get(parId.get(id)).relie)){
          l.appui=parId.get(l.liaison.at(-1)).nom;
          l.appuiBonus=50;
        }
        if(!n.chef&&l.pays===code)l.appuiBonus+=Math.min(3,Math.max(0,points))*10;
        l.garnison=n.chef?0:(n.fort?50+100*l.niveau:n.pont?50:20)+l.appuiBonus;
        l.duree=n.chef?(S.siege[n.id]?.need||0):n.fort?
          (l.dureeFixe??(4+4*l.niveau-(l.pays===code&&!l.relie?2:0))):2;
      }
    }
    function bilan(groupe){
      const poids={},origine=groupe[0].origine;
      let occupes=0,isoles=0,sieges=0,total=0,perte=0;
      for(const n of groupe){
        const l=lieux[n.id];
        poids[l.pays]=(poids[l.pays]||0)+n.poids;
        total+=n.poids;
        if(l.attaque)sieges++;
        if(l.occupe){occupes++;if(!n.chef)perte+=n.fort?3:n.pont?2:1}
        else if(!l.attaque&&!l.relie)isoles++;
      }
      const pays=dominant(poids),part=Math.round(100*poids[pays]/total);
      const conteste=!!(occupes||sieges);
      const majorite=pays!==origine&&2*poids[pays]>total;
      const conquise=majorite&&!sieges&&4*poids[pays]>=3*total&&
        groupe.every(n=>!(n.chef||n.fort)||lieux[n.id].pays===pays);
      const phase=conquise?'Conquise':majorite?'Occupée':conteste?'Contestée':'Sûre';
      return {origine,pays,nation:sideName(pays),part,conteste,phase,occupes,isoles,sieges,total,perte};
    }
    for(const [nom,groupe] of groupes){
      const p=provinces[nom]={...bilan(groupe),...d.provinces[nom]};
      p.surcout=p.phase==='Conquise'?2:p.phase==='Occupée'?1:0;
      p.trouble=p.conteste?Number(p.stabilite<75)+Number(p.population<90):0;
      p.perte+=p.surcout+p.trouble;
      p.aidePossible=p.origine===ME()&&!p.secours&&(p.stabilite<100||p.population<100)&&S.gold[ME()]>=15;
    }
    for(const [code,groupe] of secteurs){
      const p=pays[code]=bilan(groupe),liste=Object.values(provinces).filter(q=>q.origine===code);
      p.perte=liste.reduce((s,q)=>s+q.perte,0);
      p.joursFront=Math.max(...liste.map(q=>q.joursFront));
      for(const k of ['stabilite','population'])p[k]=Math.round(liste.reduce((s,q)=>s+q[k],0)/liste.length);
    }
    return {lieux,provinces,pays,nouvelle:d.nouvelle};
  }
  function action(req){
    const n=parId.get(req.id);
    if(!n)return 'Lieu inconnu.';
    const d=donnees(),p=d.provinces[n.province];
    if(req.action==='secours'){
      if(!etat(d).provinces[n.province].aidePossible)return 'Secours indisponibles.';
      S.gold[ME()]-=15;
      p.stabilite=Math.min(100,p.stabilite+12);
      p.population=Math.min(100,p.population+4);
      p.secours=30;
      return d.nouvelle=n.province+' · secours distribués.';
    }
    const l=d.lieux[n.id];
    if(req.action!=='ameliorer'||!n.fort||l.pays!==ME()||l.attaque)return 'Place libre sous votre contrôle requise.';
    const cout=prix(l);
    if(!cout||!(S.gold[ME()]>=cout))return 'Travaux indisponibles.';
    S.gold[ME()]-=cout;
    l.niveau++;
    return d.nouvelle=n.nom+' · fortifications achevées.';
  }
  function jour(){
    const d=donnees(),t=presence(),avant=etat(d,t);
    let changement=false;
    for(const n of sites){
      if(n.chef)continue;
      const l=d.lieux[n.id],f=t.forces.get(n)||{},v=avant.lieux[n.id];
      const attacker=Object.keys(f).filter(o=>o!==l.pays&&atWar(o,l.pays)&&(o===n.origine||atWar(o,n.origine)))
        .sort((a,b)=>f[b]-f[a]||a.localeCompare(b))[0];
      if(attacker&&f[attacker]>v.garnison+(f[l.pays]||0)){
        if(l.attaque!==attacker){
          l.attaque=attacker;l.jours=0;l.dureeFixe=v.duree;l.liaison=v.rempart;
          changement=true;
        }
        if(++l.jours>=l.dureeFixe){
          d.lieux[n.id]=init(n,attacker,l.niveau);
          d.nouvelle=n.nom+' · '+sideName(attacker);
          changement=true;
        }
      }else if(l.attaque){
        l.jours=Math.max(0,l.jours-2);
        if(!l.jours){d.lieux[n.id]=init(n,l.pays,l.niveau);changement=true}
      }
    }
    const apres=changement?etat(d,t):avant;
    for(const [nom,p] of Object.entries(apres.provinces)){
      const q=d.provinces[nom];
      if(p.conteste){
        q.joursFront++;
        q.accalmie=0;
        const intensite=1+p.surcout;
        let points=0;
        for(const n of groupes.get(nom))
          for(const [id,v] of Object.entries(t.zones.get(n)||{}))points+=id===p.origine?v:-v;
        q.stabilite=Math.max(0,q.stabilite-Math.max(0,intensite-Math.sign(points)-(q.secours?1:0)));
        if(q.joursFront%5===0&&!q.secours)q.population=Math.max(40,q.population-intensite);
      }else{
        if(q.joursFront&&++q.accalmie>=7)q.joursFront=q.accalmie=0;
        q.stabilite=Math.min(100,q.stabilite+(q.secours?2:1));
        if(q.secours||Math.floor(S.day)%3===0)q.population=Math.min(100,q.population+1);
      }
      if(q.secours)q.secours--;
    }
    for(const [code,p] of Object.entries(apres.pays)){
      if(!Number.isFinite(S.gold[code]))continue;
      const dette=(d.dettes[code]||0)+p.perte;
      S.gold[code]-=Math.min(Math.max(0,S.gold[code]),Math.floor(dette/30));
      d.dettes[code]=dette%30;
    }
    for(const [a,liste] of t.proches){
      let taux=0;
      for(const [n,r] of liste){
        const l=apres.lieux[n.id];
        if(l.pays!==a.side&&r<=64&&atWar(a.side,l.pays))taux=Math.min(taux,n.pont?-.35:-.15);
        else if(taux>=0&&l.pays===a.side&&l.relie)
          taux=Math.max(taux,(n.pont||n.fort) ? .1 : .05);
      }
      if(taux&&Number.isFinite(a.food)){
        const v=a.food+a.units.length*taux;
        a.food=taux<0?Math.max(0,v):Math.max(a.food,Math.min(armyFoodMax(a),v));
      }
    }
  }
  // Approches pour le planificateur, qui vérifie ensuite chaque tronçon.
  const prochesDe=(x,y,r)=>sites.filter(n=>!n.chef&&(n.x-x)**2+(n.y-y)**2<=r*r);
  window.europe240={etat,action,jour,prochesDe,secondaires:sites.filter(n=>!n.chef)};
  if(test)window.exercice240=()=>{
    pwSet('ang','fra','guerre');
    donnees().lieux.kingston240=init(parId.get('kingston240'),'fra');
  };
}
module.exports={source};
