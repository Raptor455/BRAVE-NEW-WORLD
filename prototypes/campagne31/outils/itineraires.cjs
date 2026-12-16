'use strict';
// La carte ne décide ni de la vitesse ni du passage. Chaque tronçon est
// calculé avec les fonctions de la campagne, au moment de l'ordre.
function installer(){
  const longueur=(origine,legs)=>{
    let km=0,avant=origine;
    for(const l of legs){km+=Math.hypot(avant.x-l.x,avant.y-l.y);avant=l}
    return km;
  };
  // Les deux modes de commandement emploient le même réseau et les mêmes sorties.
  window.route200=(a,b,localite)=>{
    const calculer=b=>{
      let direct=plan(a,b.x,b.y,b.i);
      let sortie=null;
      // Une localité exige une arrivée précise. Comparer les sorties de
      // route praticables, avec les mêmes ponts, barrages et vitesses.
      if(localite){
        const d=(p,q)=>Math.hypot(p.x-q.x,p.y-q.y);
        if(direct?.legs.length&&d(direct.legs.at(-1),b)>.1)direct=null;
        if(!direct||longueur(a,direct.legs)>d(a,b)*1.45){
          const candidats=[];
          for(const e of EDGES){
            if(!e.cv||e.type==='mer'||edgeClosed(e))continue;
            let precedent=null;
            for(const [x,y] of e.cv){
              const p={x,y};
              if(d(p,b)>80||(precedent&&d(p,precedent)<5))continue;
              precedent=p;
              candidats.push({p,e,score:d(a,p)+1.5*d(p,b)});
            }
          }
          const essais=new Map();
          let n=0;
          for(const {p,e} of candidats.sort((u,v)=>u.score-v.score).slice(0,100)){
            if((essais.get(e)||0)>=2||d(a,p)<.1)continue;
            const fin=horsLegs(p.x,p.y,b.x,b.y);
            if(!fin?.length||legsBlocked(p.x,p.y,fin))continue;
            essais.set(e,(essais.get(e)||0)+1);
            const debut=plan(a,p.x,p.y,null);
            if(debut?.legs.length&&d(debut.legs.at(-1),p)<.001){
              const legs=[...debut.legs,...fin],days=legsCost(a,a.x,a.y,legs);
              if((!direct||days<direct.days)&&!legsBlocked(a.x,a.y,legs)){
                direct={legs,days};
                sortie={p,fin};
              }
            }
            if(++n>=8)break;
          }
        }
      }
      return {direct,sortie};
    };
    let {direct,sortie}=calculer(b);
    // À l'ouest de l'Orne, le grand réseau s'arrête avant le Cotentin.
    // Essayer le relais de Bayeux, en contrôlant les deux parties du trajet.
    if(localite&&!direct){
      const [x,y]=laeaF(-.702,49.276);
      if(Math.hypot(x-b.x,y-b.y)<90&&ownerAt(x,y)===a.side&&exKnown(a.side,x,y)){
        const fin=horsLegs(x,y,b.x,b.y);
        if(fin?.length&&!legsBlocked(x,y,fin)){
          const relais=calculer({x,y,i:null});
          if(relais.direct?.legs.length){
            const legs=[...relais.direct.legs,...fin];
            if(!legsBlocked(a.x,a.y,legs)){
              direct={legs,days:legsCost(a,a.x,a.y,legs)};
              sortie={p:relais.sortie?.p||{x,y},fin:[...(relais.sortie?.fin||[]),...fin]};
            }
          }
        }
      }
    }
    // Le grand réseau ne rejoint pas toutes les vallées du royaume.
    // En dernier recours, tenter une approche depuis un autre lieu accessible.
    if(localite&&!direct){
      const distance=(p,q)=>Math.hypot(p.x-q.x,p.y-q.y);
      const relais=window.controle190.prochesDe(b.x,b.y,130)
        .concat(window.europe240?.prochesDe?.(b.x,b.y,130)||[])
        .filter(n=>distance(n,b)>.3&&exKnown(a.side,n.x,n.y)&&ownerAt(n.x,n.y)===a.side)
        .sort((u,v)=>(distance(u,a)+1.8*distance(u,b))-(distance(v,a)+1.8*distance(v,b)));
      let tentatives=0;
      const approches=[];
      for(const n of relais.slice(0,30)){
        const fin=horsLegs(n.x,n.y,b.x,b.y);
        if(!fin?.length||legsBlocked(n.x,n.y,fin))continue;
        approches.push({n,fin});
        const via=calculer({x:n.x,y:n.y,i:null});
        if(via.direct?.legs.length){
          const legs=[...via.direct.legs,...fin];
          if(!legsBlocked(a.x,a.y,legs)){
            direct={legs,days:legsCost(a,a.x,a.y,legs)};
            sortie={p:via.sortie?.p||{x:n.x,y:n.y},fin:[...(via.sortie?.fin||[]),...fin]};
            break;
          }
        }
        if(++tentatives>=4)break;
      }
      // Seconde escale seulement pour les vallées sans accès direct.
      if(!direct&&approches.length){
        let essais=0;
        for(const p of relais.slice(0,30)){
          if(approches.some(q=>q.n===p))continue;
          const chemins=[];
          for(const {n,fin} of approches){
            if(distance(p,n)>85)continue;
            const liaison=horsLegs(p.x,p.y,n.x,n.y);
            if(liaison?.length&&!legsBlocked(p.x,p.y,liaison))chemins.push([...liaison,...fin]);
          }
          if(!chemins.length)continue;
          const via=calculer({x:p.x,y:p.y,i:null});
          if(via.direct?.legs.length){
            for(const fin of chemins){
              const legs=[...via.direct.legs,...fin];
              if(legsBlocked(a.x,a.y,legs))continue;
              direct={legs,days:legsCost(a,a.x,a.y,legs)};
              sortie={p:via.sortie?.p||{x:p.x,y:p.y},fin:[...(via.sortie?.fin||[]),...fin]};
              break;
            }
          }
          if(direct||++essais>=6)break;
        }
      }
    }
    return {direct,sortie};
  };
  window.itineraire36=(req,{chefs,villes,proj,date,etat,lon,lat,terrain,godot})=>{
    const refus=refus=>({schema:1,refus});
    const a=S.armies.find(u=>u.id===req.id);
    if(!a||!chefs.includes(a.id)||a.dead||a.ship||!isMine(a))return refus('Commandement indisponible.');
    if(req.type==='allure'||req.type==='camp'){
      if(req.jour!==S.day)return refus('Le temps a avancé. Vérifiez la position du général.');
      if(req.type==='allure'){
        if(!['norm','force'].includes(req.valeur))return refus('Allure inconnue.');
        a.pace=req.valeur==='force'?'force':undefined;
      }else{
        if(a.camp||a.legs.length||a.inG||(a.at!=null&&ownerN(a.at)===a.side&&!N[a.at].col))
          return refus('Un camp nécessite une halte en campagne.');
        window.missions200?.manuel(a);
        a.camp={t:S.day+1,ok:false,x:a.x,y:a.y};
        log(a.name+' établit un camp fortifié.');
      }
      return etat(false);
    }
    if(req.type==='halte'){
      window.missions200?.manuel(a);
      a.legs=[];
      a.target=null;
      return {...etat(false),halte:a.id};
    }
    if(req.allure!=null&&!['norm','force'].includes(req.allure))return refus('Allure inconnue.');
    const destination=villes.find(n=>n.id===req.vers);
    const p=req.point;
    const libre=!destination&&req.vers===''&&Array.isArray(p)&&p.length===2&&
      p.every(Number.isFinite)&&terrain(p)&&Number.isFinite(req.zoom)&&req.zoom>=.38&&req.zoom<=64;
    if(!destination&&!libre)return refus('Destination inconnue.');
    let b=destination;
    if(libre){
      const [x,y]=laeaF(lon+p[0]/NORD_X,lat-p[1]/NORD_Y);
      if(x<0||x>=11400||y<0||y>=14700||!exKnown(ME(),x,y)||!isLand(x,y))
        return refus('Cette destination est en mer ou hors de la zone connue.');
      b={x,y,i:null,n:'En campagne',id:''};
    }
    const localite=libre&&typeof req.localite==='string'&&/^[a-z0-9_-]{1,48}$/.test(req.localite)?req.localite:'';
    const o=libre?(localite?ownerAt(b.x,b.y):null):ownerN(b.i);
    const etranger=!!o&&o!==ME();
    if(etranger&&req.type==='ordre'&&req.autorisation!==o)
      return refus('Confirmez explicitement la marche hors du royaume.');
    if(!libre&&a.at===b.i&&!a.legs.length)return refus('Cette armée est déjà sur place.');
    if(a.mut)return refus('Les soldats refusent de marcher.');
    if(req.type==='ordre'&&req.jour!=null&&req.jour!==S.day)
      return refus('Le temps a avancé. Préparez à nouveau la marche.');
    const z=view.s;
    try{
      // Le rayon d'accroche des routes dépend du zoom du joueur, y compris
      // pour la seconde vérification déclenchée par Entrée.
      if(libre)view.s=req.zoom;
      const {direct,sortie}=window.route200(a,b,localite);
      if(!direct||!direct.legs.length)return refus('Aucun passage ouvert.');
      const via=req.via&&villes.find(n=>n.id===req.via);
      if(req.via&&(!via||via.i===b.i||via.i===a.at||ownerN(via.i)!==ME()))
        return refus('Choisissez pour étape une autre ville française.');
      const prevoir=(premier,second,escale)=>{
        const legs=second?[...premier.legs,...second.legs]:premier.legs;
        const jours=premier.days+(second?.days||0);
        // Godot simule les changements d'allure et la fatigue à partir des
        // segments du vrai chemin. Aucune mutation pendant la comparaison.
        let base;
        if(godot){
          const marche={...a,fat:0,pace:undefined};
          let avant=a;
          const troncons=legs.map(l=>{
            const km=Math.hypot(l.x-avant.x,l.y-avant.y);
            const vitesse=pace=>legSpeed({...marche,pace},l.type,l.tf,avant.x,avant.y);
            const normal=vitesse(undefined),force=vitesse('force');
            avant=l;
            return [km,normal,force,l.type!=='mer',l.type==='col'?4:['hors','chemin'].includes(l.type)?1.5:0];
          });
          if(troncons.every(t=>t[1]>0&&t[2]>0&&Number.isFinite(t[1]+t[2])))
            base={troncons,origine:proj(a.x,a.y),vivres:foodDays(a),fatigue:a.fat||0,allure:req.allure||a.pace||'norm'};
        }
        return {id:a.id,vers:b.id,nom:b.n,...(localite?{localite}:{}),via:escale?.id||'',point:libre?p:null,zoom:libre?req.zoom:null,
          autorisation:etranger?o:null,pays:etranger?FAC[o]?.n||o:'',hostile:etranger&&!!hostileSides(ME(),o),
          km:longueur(a,legs),ligne:Math.hypot(b.x-a.x,b.y-a.y),route:legs.map(l=>proj(l.x,l.y)),
          base,jours,vivres:foodDays(a)-jours,arrivee:date(S.day+jours),jour:S.day};
      };
      const transit=n=>{
        const premier=plan(a,n.x,n.y,n.i);
        if(!premier?.legs.length)return null;
        const second=plan({...a,x:n.x,y:n.y,at:n.i,legs:[],inG:false},b.x,b.y,b.i);
        return second?.legs.length?{premier,second}:null;
      };
      const trajet=via?transit(via):null;
      if(via&&!trajet)return refus('Cette étape est inaccessible.');
      const prevu=via?prevoir(trajet.premier,trajet.second,via):prevoir(direct);
      if(req.type==='apercu'){
        if(via){
          prevu.comparaison=prevoir(direct);
        }else if(!libre&&!etranger){
          // Proposer un autre axe français. Écarter les villes déjà traversées.
          const distance=n=>Math.hypot(a.x-n.x,a.y-n.y)+Math.hypot(b.x-n.x,b.y-n.y);
          const candidats=villes.filter(n=>ownerN(n.i)===ME()&&n.i!==a.at&&n.i!==b.i&&
            !direct.legs.some(l=>Math.hypot(n.x-l.x,n.y-l.y)<1)).sort((u,v)=>distance(u)-distance(v));
          for(const n of candidats.slice(0,4)){
            const t=transit(n);
            if(!t)continue;
            prevu.comparaison=prevoir(t.premier,t.second,n);
            break;
          }
        }
        return {schema:1,prevu};
      }
      const cible=via||sortie?.p||b;
      if(!order(a,cible.x,cible.y,cible.i))return refus('Le passage est désormais fermé.');
      window.missions200?.manuel(a);
      if(sortie&&!via)a.legs.push(...sortie.fin);
      if(req.allure)a.pace=req.allure==='force'?'force':undefined;
      if(via){
        a.legs.push(...trajet.second.legs);
        a.target=b.i;
      }
      return {...etat(false),ordre:prevu};
    } finally {view.s=z}
  };
}
module.exports={installer};
