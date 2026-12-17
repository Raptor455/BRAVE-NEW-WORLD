'use strict';
// Le même moteur de combat que bataille.html et naval.html. Seules les vues et
// la cadence sont pilotées par Godot. Le résultat de bataille ne transite jamais
// par le client, qui ne peut ni choisir le gagnant ni fournir les survivants.
const fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url');

// Dans la fermeture de la campagne, avec ses vraies armées, chefs et modèles.
function campagne() {
  let rencontre=null;
  const somme=L=>Math.round(L.reduce((a,u)=>a+u.men,0));
  const troupes=ids=>somme(bFlat(ids));
  const armee=id=>S.armies.find(a=>a.id===id);
  const vivant=a=>!a.g && !a.ship && !a.dead && a.units.length;
  const ami=id=>S.armies.find(a=>a.id===id&&isMine(a)&&vivant(a));
  const escadre=()=>S.fleets.find(a=>a.side===ME()&&shipsN(a)>0);
  const comparer=(a,b)=>Math.abs(strength(a)-strength(b));
  // Les exercices gardent l'opposition historique quand elle est possible,
  // y compris si le joueur a choisi l'autre camp au lancement.
  const adversaire=u=>S.armies.filter(a=>a.side===(ME()==='esp'?'fra':'esp')&&vivant(a))
    .sort((a,b)=>comparer(a,u)-comparer(b,u))[0];
  const adversaireMer=()=>S.fleets.find(a=>a.side===(ME()==='ang'?'fra':'ang')&&shipsN(a)>0);
  const date=()=>{const d=cal(Math.floor(S.day));return (d.dm===1?'1er':d.dm)+' '+MONTHS[d.mo]+' '+d.year};
  // Même disponibilité que les commandes de siège de la campagne. Le joueur
  // ne peut désigner ni la ville ni la garnison depuis la fenêtre tactique.
  function siege(a) {
    if(!a||a.at==null||a.legs.length||a.bande||S.over||S.cur||NAVQ.length)return null;
    const i=a.at,n=N[i],s=S.siege[n.id];
    if(n.col||!s)return null;
    const sortie=insideOf(a);
    if(sortie?s.side===a.side:s.side!==a.side||!cityHostile(i,a.side))return null;
    const eux=sortie?besiegers(i,s.side):shutIn(i);
    if(!eux.length)return null;
    const parMer=n.port&&S.block[n.id]?.side!==s.side;
    return {ville:n.n,chef:a.name,sortie,forces:[somme(a.units),somme(eux.flatMap(e=>e.units))],
      duree:Math.max(0,Math.ceil((s.need-s.d)*(parMer?2:1))),gele:!!s.gel,ration:!!s.rat};
  }
  function engager(id) {
    const a=ami(id), s=siege(a);
    if(!s)return false;
    if(s.sortie)sortie(a,a.at);else assault(a,a.at);
    return true;
  }
  function situation(id) {
    if(S.cur){
      const b=S.cur, attaque=isMine(armee(b.att[0])), A=attaque?b.att:b.def, D=attaque?b.def:b.att;
      return {mode:'terre',titre:battleTitle(b),ami:armee(A[0]).name,ennemi:armee(D[0]).name,
        depart:[troupes(A),troupes(D)],attaque,date:date()};
    }
    if(NAVQ.length){
      const e=NAVQ[0], A=pMine(e.init)?e.init:e.other, D=A===e.init?e.other:e.init;
      return {mode:'mer',titre:cap1(ZONES[zoneOf(A.o.x,A.o.y)].loc),ami:pName(A),ennemi:pName(D),
        depart:[nv3Tot(A),nv3Tot(D)],attaque:A===e.init,date:date()};
    }
    const a=ami(id), f=escadre();
    return {mode:'exercice',date:date(),id,siege:siege(a),
      terre:a&&adversaire(a)?[a.name,somme(a.units),adversaire(a).name]:null,
      mer:f&&adversaireMer()?[f.name,Math.round(shipsN(f)),adversaireMer().name]:null};
  }
  function ouvrir({mode,id}){
    const info=situation(id), exercice=info.mode==='exercice';
    if(!exercice&&mode!==info.mode||exercice&&!info[mode])return null;
    let cfg;
    if(mode==='terre'){
      // L'exercice lit une copie avec le seul général choisi, sans sauvegarde,
      // guerre, téléportation ou consommation de vivres dans la partie.
      const partie=S, enregistrer=save, modal=closeModal;
      try{
        if(exercice){
          S=structuredClone(S);
          const a=ami(id),d=adversaire(a);
          d.x=a.x;d.y=a.y-1;d.inG=a.inG=false;
          S.cur={att:[a.id],def:[d.id],node:nearestNode(a.x,a.y,()=>true).i,
            x:a.x,y:a.y-.5,rf:1,arr:{}};
        }
        const b=S.cur, attaque=isMine(armee(b.att[0]));
        save=()=>{};closeModal=()=>{};
        // Tous les enrichissements du jeu sont passés avant ce crochet.
        window.__dive38=p=>{cfg={...p,st:{bnw:S.bnw,day:S.day}}};
        go3D(attaque);
        if(!cfg)throw Error('Liaison de terrain absente');
        const {cx,cy,ex}=cfg.t.f;
        const [l,p]=laeaI(cx,cy),[r,q]=laeaI(cx+ex[0],cy+ex[1]);
        cfg.nord=Math.atan2((p-q)*NORD_Y,(r-l)*NORD_X);
        if(!exercice)rencontre={mode,b,attaque};
      } finally { delete window.__dive38; S=partie; save=enregistrer; closeModal=modal; }
    } else {
      if(exercice){
        const f=escadre(), ennemi=adversaireMer();
        cfg=nv3Cfg(nvP('f',f),nvP('f',{...ennemi,x:f.x,y:f.y}));
      }else{
        const e=NAVQ[0], me=pMine(e.init)?e.init:e.other, foe=me===e.init?e.other:e.init;
        if(!pAlive(me)||!pAlive(foe))return null;
        cfg=nv3Cfg(me,foe);
        rencontre={mode,e,me,foe};
      }
    }
    return {cfg,exercice,date:info.date};
  }
  function retour(res){
    // Un seul passage autorisé, même en cas de double clic ou de réponse tardive.
    const r=rencontre;
    if(!r || (r.mode==='terre'?S.cur!==r.b:NAVQ[0]!==r.e))return null;
    rencontre=null;
    let avant,apres;
    if(r.mode==='terre'){
      const p=r.attaque?r.b.att:r.b.def, e=r.attaque?r.b.def:r.b.att;
      avant=[troupes(p),troupes(e)];
      const fiables=(ids,L)=>Array.isArray(L)&&L.length===bFlat(ids).length&&
        L.every(v=>Number.isSafeInteger(v)&&v>=0);
      if(!fiables(p,res.p)||!fiables(e,res.e))throw Error('Registres incohérents');
      finishBattle({attWin:r.attaque?res.win:!res.win,A:r.attaque?res.p:res.e,D:r.attaque?res.e:res.p,
        pille:res.pille});
      apres=[troupes(p),troupes(e)];
    }else{
      avant=[nv3Tot(r.me),nv3Tot(r.foe)];
      NAVQ.shift();
      nv3Apply(r.me,r.foe,res);
      closeModal();navNext();
      apres=[r.me,r.foe].map(p=>pAlive(p)?nv3Tot(p):0);
    }
    S.paused=true;computeVis();
    return {avant,apres};
  }
  function deleguer(){
    if(S.cur)finishBattle(autoResolve(S.cur));
    else if(NAVQ.length){
      const e=NAVQ.shift();
      if(pAlive(e.init)&&pAlive(e.other))nvFight(e.init,e.other,aiTac(e.init),aiTac(e.other));
      closeModal();navNext();
    }
    S.paused=true;computeVis();
  }
  window.__front38={situation,ouvrir,retour,deleguer,engager};
}

// Partie terrestre, dans la fermeture du jeu de bataille (y compris ses
// crochets de campagne, de relève, de terrain, de moral et de recrutement).
function terre() {
  const pilote=window.__pilote, brume=window.__brume;
  const total=L=>Math.round(L.reduce((a,m)=>a+m,0));
  const depart=[CAMP.b.p,CAMP.b.e].map(L=>total(L.map(c=>c.men)));
  const {depTick,applyForm}=window.__manoeuvres38;
  const visible=u=>!u.dead&&!u.pend&&!u.fled&&(!u.side||brume.seenBy(0,u));
  const choisir=ids=>{
    selected.clear();
    const membres=new Set(Array.isArray(ids)?ids:[]);
    for(const u of units)if(!u.side&&!u.dead&&!u.routing&&!u.pend&&!u.fled&&membres.has(u.id))selected.add(u);
  };
  // Le moteur web reste l'unique arbitre des compatibilités, des transitions
  // et de la portée de l'ordre (régiment ou carré choisi avec Alt).
  const ps=window.__psIA;
  const actionsPS=ps&&window.__capacites91?{
    'ps:roul':[1,()=>ps.applyFire('roul')], 'ps:salve':[1,()=>ps.applyFire('salve')],
    'ps:hold':[1,()=>ps.applyFire('hold')], 'ps:cycle':[1,window.__cycle91],
    'ps:h':[2,ps.applyH], 'ps:dig':[4,ps.applyDig], 'ps:carac':[8,ps.applyCarac]
  }:{};
  function postures(u){
    const mask=actionsPS['ps:h']&&!u.side&&!u.routing?window.__capacites91(u):0;
    if(!mask)return null;
    return [mask,u.fire||'roul',!!u.wantH,!!u.wantDig||!!u.fort||u.dig>0,!!u.wantCarac,
      Math.round((u.herisson||0)*100),Math.round((u.dig||0)*100)];
  }
  const fond=()=>{
    const c=document.createElement('canvas'),g=c.getContext('2d'),s=.4;
    c.width=2320;c.height=1840;
    const M=[s,0,0,s,1300*s,1300*s];
    if(!window.__sol38){
      const support=window.__manoeuvres38.support();
      g.drawImage(support,100*s,100*s,support.width*5*s,support.height*5*s);
    }
    // Une seule lecture du sol issu de battleTerrain, sans ordres ni troupes.
    // Les tuiles du jeu sont construites progressivement.
    const t=performance.now();
    do{
      g.setTransform(1,0,0,1,0,0);
      if(window.__sol38){g.fillStyle='#a7ac78';g.fillRect(0,0,c.width,c.height)}
      window.__sol2d?.(g,M,1,s);
    }while(window.__sol38?.pending&&performance.now()-t<5500);
    return c.toDataURL('image/jpeg',.91).split(',')[1];
  };
  // Quatre poses de déplacement et une pose d'arrêt. Les troupes de
  // l'atelier gardent leur coupe, leurs teintes et leur étendard.
  const figurines=()=>{
    const groupes={},planches={};
    for(const u of units){
      const id=u.reg??u.id;
      if(groupes[id])continue;
      const modele=(u.side?CAMP.b.e:CAMP.b.p)[u.ci]?.x, habit=modele?.ps?modele.gear:null;
      const cle=[u.side,u.type,habit?.id||0].join('/');
      groupes[id]=[u.label,u.T.name,!!modele,cle];
      if(planches[cle])continue;
      const c=document.createElement('canvas'),g=c.getContext('2d');
      const k=u.T.kind==='art'?'art':['cav','lcav'].includes(u.T.kind)?'cav':'inf';
      const simple=k==='inf'&&!habit;
      const taille=simple?160:96, largeur=simple?taille*1.08:taille;
      c.width=5*taille;c.height=taille;
      for(let i=0;i<5;i++){
        const phase=i===0?0:k==='inf'?17+4*(i-1):2*(i-1);
        const im=miniature1607(u.type,PAL[u.side].blk,k,phase,1,0,'rang',false,i,habit);
        g.drawImage(im,i*taille+(taille-largeur)/2,0,largeur,taille);
      }
      planches[cle]={png:c.toDataURL().split(',')[1],
        drapeau:habit?pavillon1607(habit).toDataURL().split(',')[1]:''};
    }
    return {groupes,planches};
  };
  let rapport=null, auto=false, horloge=0;
  function avancer(n){
    if(!started){pilote.dep.end();begin()}
    for(let k=0;k<n&&!ended;k++){
      if(auto&&horloge<=0){window.__iaB.tick(0);horloge=8}
      step(.1);rt+=.1;horloge--;
    }
  }
  function transmettre(req){
    const debut=req.action==='ouvrir';
    let sol;
    if(debut){sol=fond();if(!pilote.dep.on)pilote.dep.start()}
    const {action,ids=[],cible,x,y,cle,n}=req;
    if(action==='pas')avancer(n);
    else if(action==='auto')auto=!auto;
    else if(action==='ordre'&&!ended){
      pilote.alt=!!req.alt;choisir(ids);
      const but=units.find(u=>u.id===cible&&u.side&&visible(u));
      if(Object.hasOwn(actionsPS,cle)){
        const [mask,agir]=actionsPS[cle];
        if(typeof agir==='function'&&ps.targets(u=>window.__capacites91(u)&mask).length){
          auto=false;agir();
        }
      }else if(cle==='attaque'&&started&&but){auto=false;orderAttack(but,false)}
      else if(cle==='marche'&&Number.isFinite(x)&&Number.isFinite(y)){auto=false;orderMove({x,y},false)}
      else if(cle==='halte'){auto=false;halt()}
      else if(['hold','push','back'].includes(cle)){auto=false;pilote.stance(cle)}
      else if(['ligne','rangs2','rangs3','croissant','tenaille','coin','damier','orbe','colonne'].includes(cle)){
        auto=false;applyForm(cle);
      }
      depTick();
    }
    brume.computeVis();
    const listes=units.filter(visible);
    const camps=pilote.kamp?.s.map(k=>[k.c.x,k.c.y,k.w,k.d,Math.atan2(k.t.y,k.t.x),k.looted])||[];
    const donnees={temps:time,auto,brume:brume.on,camps,
      disponibles:total(units.filter(u=>!u.side&&!u.dead&&!u.fled).map(u=>u.men)),
      pieces:listes.map(u=>[u.id,u.reg??u.id,u.side,Math.round(u.x),Math.round(u.y),Math.round(u.ang*1000),
        Math.round(u.men),Math.round(u.morale),u.routing?1:u.contacts.length?2:u.moving?3:0,
        u.T.kind,u._form||'',u._st||'',destination(u),postures(u)])};
    function destination(u){
      if(u.side)return null;
      const o=u.order||u._pendO;
      if(o?.type==='move')return [Math.round(o.x),Math.round(o.y)];
      if(o?.type==='attack'&&o.target&&visible(o.target))return [Math.round(o.target.x),Math.round(o.target.y)];
      return null;
    }
    // Les remparts, les postes et la progression sont calculés par la ville
    // du moteur, sur le même repère que ses unités et le sol remis à Godot.
    const ville=window.__villes;
    if(ville?.MODE==='assaut'){
      const lieu=p=>ville.P2F(p.x,p.y).map(v=>Math.round(v*ville.G));
      const pt=ville.P.pt;
      donnees.place={nom:pt.n,p:lieu(pt),rayon:pt.r*ville.G,defense:ville.DEFS===0,
        tenue:Math.min(1,ville.cap),postes:ville.POSTS.map(p=>[...lieu(p),p.g.broken?1:p.held/12]),
        entrees:ville.GAPS.filter(p=>p.kind==='breche'||p.broken).map(lieu)};
    }
    if(debut) {
      Object.assign(donnees,{...figurines(),depart,sol,zone:pilote.dep.zone,pays:PAL.map(p=>p.n),
        titre:CAMP.b.title,angle:CAMP.nord||0});
    }
    if(ended&&!rapport){
      const win=$('endT').textContent==='Victoire';
      // campReturn regroupe les carrés et traite également déroute et renforts.
      campReturn(win);
      const res=window.__rapport38;
      rapport={win:win?0:1,reste:[total(res.p),total(res.e)],res};
    }
    if(rapport)donnees.rapport=rapport;
    return donnees;
  }
  window.__tactique38=transmettre;
}

function mer(){
  const somme=m=>Object.values(m||{}).reduce((a,b)=>a+b,0);
  const depart=S.stat.map(l=>somme(l.start));
  let auto=false;
  window.__tactique38=req=>{
    const {action,cle,cible,x,y,n,ids=[]}=req;
    if(action==='pas'){
      if(!started)begin();
      for(let i=0;i<2*n&&!S.ended;i++)step();
    }else if(action==='auto'){
      auto=!auto;window.__naval.aiBoth(auto);
    }else if(action==='ordre'&&!S.ended){
      auto=false;window.__naval.aiBoth(false);
      selectSet(squads.filter(q=>!q.side&&ids.includes(q.id)),false);
      const but=squads.find(q=>q.id===cible&&q.side&&!q.dead);
      if(cle==='attaque'&&but)orderAttack(but,false);
      else if(cle==='marche'&&Number.isFinite(x)&&Number.isFinite(y))orderMove(clampMap(x,y),false);
      else if(cle==='halte')halt();
      else if(cle==='ligne'||cle==='colonne')setForm(cle);
      else if(cle==='feu'||cle==='abordage')setMode(cle);
      else if(cle==='voile'||cle==='allure')setSails(cle==='voile'?1:2);
    }
    const donnees={temps:S.time,auto,vent:windName(),angleVent:WIND.from,
      disponibles:ships.filter(s=>!s.side&&isAlive(s)).length,
      pieces:ships.filter(isAlive).map(s=>[s.id,s.sq.id,s.side,Math.round(s.x),Math.round(s.y),Math.round(s.h*1000),
        Math.round(s.hp/s.T.hp*100),Math.round(100*s.sq.morale),s.sq.routing?1:s.state==='grap'?2:s.v>0?3:0,
        s.T.key,s.sq.form,s.sq.mode,destination(s.sq),s.sq.sails,Math.round(s.mar),Math.round(s.mar0)])};
    function destination(q){
      const o=q.order;
      if(q.side||!o)return null;
      if(o.type==='move')return [Math.round(o.x),Math.round(o.y)];
      if(o.type==='attack'&&o.target?.anc)return [Math.round(o.target.anc.x),Math.round(o.target.anc.y)];
      return null;
    }
    if(action==='ouvrir'){
      const groupes={};
      for(const q of squads)groupes[q.id]=[q.name,q.T.name,false];
      Object.assign(donnees,{depart,groupes,pays:CFG.sides.map(p=>NAT[p.nat].name),titre:CFG.place,iles:LAND});
    }
    if(S.ended){
      const res=results();
      donnees.rapport={res,win:res.winner,
        reste:res.sides.map(l=>somme(l.start)-somme(l.sunk)-somme(l.capt)-somme(l.ground)),
        prises:res.sides.map(l=>somme(l.prize))};
    }
    return donnees;
  };
}

async function charger(page,{cfg,exercice,date},mode) {
  const naval=mode==='mer', fichier=path.join(process.env.BNW_MONDE,naval?'naval.html':'bataille.html');
  let texte=fs.readFileSync(fichier,'utf8');
  const substituer=(repere,modif)=>{
    if(!texte.includes(repere))throw Error('Moteur incompatible, repère '+repere);
    texte=texte.replace(repere,()=>modif);
  };
  // Fichiers intacts sur disque. Le pas est celui du banc de bataille du jeu,
  // le rendu et les commandes passent dans Godot. Aucune boucle concurrente.
  if(naval)substituer('intro();updCamera();requestAnimationFrame(frame);',
    'intro();updCamera();('+mer+')();');
  else{
    // Cette extension facultative lit les prédicats du bloc 033 en mémoire.
    // Une ancienne édition dépourvue de ce bloc conserve ses ordres usuels.
    const reperePS='window.__psIA={doctrine:';
    // Un tercio est mixte. Le moteur vérifie aussi le type du carré
    // individuel dans setFire. Les autres carrés ne doivent ni afficher ce
    // choix avec Alt, ni remettre le cycle collectif au début après une salve.
    if(texte.includes(reperePS))substituer(reperePS,`
      window.__capacites91=u=>isPS(u)&&okv(u)?
        (canFire(u)&&gunT(u.T)?1:0)|(canH(u)?2:0)|(canDig(u)?4:0)|(canCarac(u)?8:0):0;
      window.__cycle91=()=>{
        const tous=targets(canFire),actifs=tous.filter(u=>window.__capacites91(u)&1);
        if(tous.length===actifs.length)return cycleFire();
        if(actifs.length)applyFire(FIRES[(FIRES.indexOf(fireOf(actifs)||'hold')+1)%FIRES.length]);
      };`+reperePS);
    substituer('window.__pilote={',
      'window.__manoeuvres38={depTick,applyForm,support:()=>{if(!GBG)buildGround();return GBG}};window.__pilote={');
    substituer('if(pays&&SOL){','window.__sol38=SOL;if(pays&&SOL){');
    const marque="if(INTRO){document.body.classList.add('intro');$('end').hidden=true;";
    substituer(marque,'window.__rapport38=res;return;'+marque);
    const i=texte.lastIndexOf('requestAnimationFrame(frame);');
    if(i<0)throw Error('Boucle de bataille introuvable');
    texte=texte.slice(0,i)+'('+terre+')();'+texte.slice(i+'requestAnimationFrame(frame);'.length);
  }
  const url=pathToFileURL(fichier).href;
  const t=await page.context().browser().newPage({viewport:{width:1600,height:900},offline:true});
  try{
    if(exercice)await t.addInitScript(()=>{
      let g=16070301;
      Math.random=()=>((g=(Math.imul(1664525,g)+1013904223)>>>0)/4294967296);
    });
    const erreurs=[];
    t.on('pageerror',e=>{erreurs.push(e);console.error(e.stack?.slice(0,600)||e.message)});
    await t.route(url,r=>r.fulfill({contentType:'text/html; charset=utf-8',body:texte}));
    const charge=JSON.stringify(cfg);
    const cle=naval?'#n='+Buffer.from(charge).toString('base64url'):'#c='+encodeURIComponent(charge);
    await t.goto(url+cle,{timeout:30000});
    await t.waitForFunction(()=>typeof window.__tactique38==='function',null,{timeout:30000});
    if(erreurs.length)throw erreurs[0];
    return {t,exercice,date,mode};
  }catch(e){await t.close();throw e}
}

async function brancher({ev,page},commander) {
  await ev('('+campagne+')()');
  let actif=null, enCours=null;
  const reponse=bataille=>({schema:1,bataille});
  const situation=async id=>page.evaluate(id=>window.__front38.situation(id),id);
  async function appel(req){
    const r=await commander(req);
    if(!r.combat)return r;
    enCours=await situation();
    return reponse({...enCours,phase:'choix'});
  }
  async function fermer(){
    const essai=actif?.exercice??true;
    if(actif)await actif.t.close();
    actif=null;enCours=null;
    if(essai)return reponse({phase:'ferme'});
    return appel({type:'retourCombat'});
  }
  return async req=>{
    if(req.type!=='bataille'){
      if(!actif&&!enCours||['secteur','sonde'].includes(req.type))return appel(req);
      return {schema:1,refus:'Une bataille est en cours.'};
    }
    try{
      const {action,mode,id}=req;
      if(!actif){
        if(action==='choix'){
          enCours=await situation(id);
          return reponse({...enCours,phase:'choix'});
        }
        if(!enCours)return reponse({phase:'ferme'});
        const essai=enCours.mode==='exercice';
        if(action==='retour'&&essai)return fermer();
        if(action==='siege'&&essai&&enCours.siege&&req.confirmer===true){
          const ok=await page.evaluate(id=>window.__front38.engager(id),enCours.id);
          if(!ok)return reponse({...enCours,phase:'choix',erreur:'Cette opération est devenue indisponible.'});
          enCours=null;
          return appel({type:'retourCombat'});
        }
        if(action==='deleguer'&&!essai){
          await page.evaluate(()=>window.__front38.deleguer());
          enCours=null;
          return appel({type:'retourCombat'});
        }
        if(action!=='ouvrir'||!['terre','mer'].includes(mode))return reponse({...enCours,phase:'choix'});
        const cfg=await page.evaluate(args=>window.__front38.ouvrir(args),{mode,id:enCours.id});
        if(!cfg)return reponse({...enCours,phase:'choix',erreur:'Cette rencontre est devenue indisponible.'});
        actif=await charger(page,cfg,mode);
      }else if(action==='retour'&&(actif.exercice||actif.bilan))return fermer();
      if(actif.bilan)return reponse(actif.bilan);
      if(action==='pas'&&(!Number.isInteger(req.n)||req.n<1||req.n>100))
        return {schema:1,refus:'Durée de bataille incorrecte.'};
      const r=await actif.t.evaluate(cmd=>window.__tactique38(cmd),req);
      const vue={phase:'jeu',...r,mode:actif.mode,exercice:actif.exercice,date:actif.date};
      if(r.rapport){
        const {res,...bilan}=r.rapport;
        if(!actif.exercice)bilan.campagne=await page.evaluate(res=>window.__front38.retour(res),res);
        vue.rapport=bilan;
        actif.bilan=vue;
      }
      return reponse(vue);
    }catch(e){
      console.error('Tactique',String(e.stack||e).slice(0,800));
      if(actif)await actif.t.close().catch(()=>{});
      actif=null;
      return reponse({...enCours,phase:'choix',erreur:'Impossible de charger le combat. Relancez ou déléguez.'});
    }
  };
}

module.exports={brancher};
