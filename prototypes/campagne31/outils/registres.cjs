'use strict';
// Les registres sont les véritables fenêtres de la campagne hors ligne.
// La scène Godot fixe les rubriques et rend l'image du panneau interactif.
// Les événements restent bornés au panneau actif, aucun sélecteur ou script
// ne provient de la requête. Un numéro d'écran interdit les doubles dépenses.
function installer(){
  const feuille=document.createElement('style');
  feuille.textContent=`
  body.bnw100{--bzL:#e5bd7d;--bzD:#0a1924;--tx:#fff3db;--muted:#aac5c9;--gold:#ebc887;--text:#f9f0dd;--line:#435963}
  body.bnw100 #modal{background:transparent!important;z-index:19990!important}
  body.bnw100 :is(#mcard,#side){
    position:fixed!important;inset:76px auto auto 258px!important;width:1320px!important;height:758px!important;
    max-width:none!important;max-height:none!important;overflow:auto!important;transform:none!important;opacity:1!important;
    box-sizing:border-box!important;border:1px solid #8d7654!important;box-shadow:none!important;margin:0!important;
    padding:23px 29px!important;background:linear-gradient(112deg,#112b38,#0d212d 82%)!important;color:#f9f0dd!important;
    scrollbar-color:#d0ae73 #0c202c;scrollbar-width:auto;transition:none!important;animation:none!important;
    --pan2:#0f2935;--panel:#0f2935;--tx:#fff3db;--bzL:#e5bd7d;--bzD:#0a1924;--muted:#b6cbd1;--gold:#ebc887;--text:#f9f0dd;--line:#425763}
  body.bnw100 #modal #mcard{min-width:1320px!important;min-height:758px!important;max-width:1320px!important;max-height:758px!important}
  body.bnw100:has(#modal:not([hidden])) #side{visibility:hidden!important}
  body.bnw100 :is(#mcard,#side) button:not(.go,.on,:disabled){background-color:#1a3944;color:#f6e5bd}
  body.bnw100 #side{display:block!important;z-index:19988!important;padding-inline:110px!important}
  body.bnw100 #side:before,body.bnw100 #mcard:before,body.bnw100 #mcard:after{display:none!important}
  body.bnw100 :is(#mcard,#side) :is(button,select,input,textarea){font-size:max(14px,1em);border-color:#697979;border-radius:3px}
  body.bnw100 :is(#mcard,#side) :is(select,input,textarea){background:#102833;color:#f7ebce}
  body.bnw100 :is(#mcard,#side) h2{color:#f1cb8d}
  body.bnw100 :is(#mcard,#side) :is(input,select,textarea):focus{outline:2px solid #f1cb8d}
  body.bnw100 :is(#mcard,#side) button:not(.go,.on,:disabled):hover{background:#345260!important}
  body.bnw100 #bnwListe{position:fixed;z-index:20000;max-height:405px;overflow-y:auto;width:420px;border:1px solid #d7b372;box-shadow:0 8px 26px #0009;background:#132f3d;padding:5px}
  body.bnw100 #bnwListe button{display:block;text-align:left;width:100%;padding:9px 14px;background:#143543;color:#fbeed2;border:none;font:16px "Segoe UI"}
  body.bnw100 #bnwListe button.on,body.bnw100 #bnwListe button:hover{background:#e6c07f;color:#0d2230}
  body.bnw100 #tip{display:none!important}`;
  document.head.append(feuille);
  const couronne={armee:'side',ville:'side',lieux:'bColonies',site:'coScout',atlantique:'bAtlantique',
    commerce:'bSea',nations:'bDip',diplomatie:'bCours23',villes:'bEco',partis:'bPol',agents:'bAg',
    generaux:'bGen',chroniques:'bChr',flotte:'bAmiral',journal:'journal'};
  const compagnie={armee:'side',maison:'c6open',carriere:'cfCareer',missions:'cfJobs',camp:'cfCamp',recit:'cfLog'};
  let vue=0,rubrique='',depart=false,ancienne=null;
  const racine=()=>$('bnwListe')||(!$('modal').hidden?$('mcard'):$('side'));
  function retirer(){
    $('bnwListe')?.remove();document.body.classList.remove('bnw100');
    if(!$('modal').hidden)closeModal();
    depart=false;rubrique='';ancienne=null;
  }
  function fermer(motif=''){
    const nouvelle=depart&&ancienne!==S&&!!S.compagnie;
    const lieu=sel?.a&&!sel.a.dead&&sel.a.side===ME()?sel.a:null;
    const n=sel?.n!=null?N[sel.n]:null;
    const t=lieu||n;
    const point=t&&exKnown(ME(),t.x,t.y)?[t.x,t.y]:null;
    const suite={fin:true,nouvelle,motif,point,chef:lieu?.id||0};
    retirer();return suite;
  }
  function ouvrir(req){
    if(depart||req.cle!=='creation')retirer();
    const a=S.armies.find(a=>a.id===req.chef&&!a.dead&&a.side===ME());
    const id=(S.compagnie?compagnie:couronne)[req.cle];
    if(req.cle==='creation'){
      if(!$('cfGo')||$('modal').hidden)return fermer('Création indisponible.');
      depart=true;ancienne=S;
    }else{
      if(!Object.hasOwn(S.compagnie?compagnie:couronne,req.cle))return fermer('Rubrique indisponible.');
      if(req.cle==='ville'){
        const n=N[NI[req.ville]]||N[a?.at];
        if(!n||!exKnown(ME(),n.x,n.y))return fermer('Sélectionnez une ville sur la carte.');
        sel={n:n.i};
      }else sel=a?{a}:null;
      preview=null;
      if(req.cle==='armee'&&!a)return fermer('Sélectionnez une armée sur la carte.');
      if(id==='side'){renderSide();$('side').scrollTop=0}
      else if(id==='journal')openJournal();
      else if($(id))$(id).click();
      else return fermer('Cette commande est indisponible.');
    }
    rubrique=req.cle;
    document.body.classList.add('bnw100');
    racine().scrollTop=0;
  }
  function liste(select){
    const r=select.getBoundingClientRect(),box=document.createElement('div');
    box.id='bnwListe';box.style.left=Math.min(1130,Math.max(270,r.left))+'px';
    box.style.top=Math.min(398,Math.max(86,r.bottom))+'px';
    for(const [i,o] of Array.from(select.options).entries()){
      const b=document.createElement('button');b.type='button';b.textContent=o.text;b.disabled=o.disabled;
      b.classList.toggle('on',o.selected);
      b.onclick=()=>{box.remove();select.selectedIndex=i;
        for(const k of ['input','change'])select.dispatchEvent(new Event(k,{bubbles:true}))};
      box.append(b);
    }
    document.body.append(box);
    const option=box.querySelector('button.on');if(option)box.scrollTop=Math.max(0,option.offsetTop-126);
  }
  function intervenir(r){
    const root=racine(),x=r.x+258,y=r.y+76;
    if(r.action==='texte'){
      const el=document.activeElement;
      if(!root.contains(el)||!el.matches('input[type=text],input:not([type]),input[type=number],textarea,input[type=search]'))return;
      const t=el.value;
      if(r.touche==='tout'){el.select();el.dataset.tout='1';return}
      const tout=el.dataset.tout==='1';delete el.dataset.tout;
      const i=tout?0:(el.selectionStart??t.length),j=tout?t.length:(el.selectionEnd??t.length);
      const debut=r.touche==='effacer'&&i===j?Math.max(0,i-1):i;
      const texte=typeof r.texte==='string'?r.texte.slice(0,64):'';
      el.value=(t.slice(0,debut)+texte+t.slice(j)).slice(0,el.maxLength>0?el.maxLength:180);
      if(el.type!=='number')el.setSelectionRange(debut+texte.length,debut+texte.length);
      el.dispatchEvent(new Event('input',{bubbles:true}));
      el.dispatchEvent(new Event('change',{bubbles:true}));
      return;
    }
    if(!Number.isFinite(x)||!Number.isFinite(y)||x<258||x>=1578||y<76||y>=834)return;
    let el=document.elementFromPoint(x,y);
    if(!el||!root.contains(el)){
      if(root.id==='bnwListe')root.remove();
      return;
    }
    if(r.action==='roule'){
      while(el!==root&&(!/(scroll|auto)/.test(getComputedStyle(el).overflowY)||el.scrollHeight<=el.clientHeight))el=el.parentElement;
      el.scrollTop+=Math.sign(r.sens||0)*196;return;
    }
    if(r.action!=='clic'||el.closest('a,button:disabled,[disabled],input[type=file]'))return;
    if(el.closest('#cfCancel,#stCont,#mNew,#stGo,#cfMenu,#nvMenu,#stMp'))return fermer();
    const champ=el.closest('input,select,textarea');
    if(champ){
      champ.focus();
      if(champ.tagName==='SELECT'){liste(champ);return}
      if(champ.type==='range'){
        const rect=champ.getBoundingClientRect(),p=Math.max(0,Math.min(1,(x-rect.left)/rect.width));
        champ.value=Number(champ.min||0)+(Number(champ.max||100)-Number(champ.min||0))*p;
        for(const k of ['input','change'])champ.dispatchEvent(new Event(k,{bubbles:true}));
        return;
      }
      if(!['radio','checkbox','button','submit'].includes(champ.type)){champ.select();champ.dataset.tout='1';return}
    }
    const creation=el.closest('#cfGo');
    const localiser=el.closest('[data-suivre]');
    const convoi=localiser&&S.com?.cv?.find(c=>c.side===ME()&&c.charte&&c.id===Number(localiser.dataset.suivre));
    const actif=sel?.a?.id;
    const modale=!$('modal').hidden;
    el.dispatchEvent(new MouseEvent('click',{view:window,bubbles:true,cancelable:true,clientX:x,clientY:y,button:0}));
    if(creation&&ancienne!==S&&S.compagnie)return fermer();
    if(S.cur||NAVQ.length)return fermer();
    if(convoi&&$('modal').hidden)return {...fermer(),situer:[convoi.x,convoi.y]};
    if(modale&&$('modal').hidden&&sel?.a&&actif!==sel.a.id&&sel.a.side===ME())
      return {...fermer(),situer:[sel.a.x,sel.a.y]};
    if(modale&&$('modal').hidden&&!$('bnwListe')&&!(sel?.v!=null||sel?.fort!=null||sel?.a||sel?.n!=null))
      return fermer();
  }
  // Les trois hypothèses utilisent les fonctions de revenu actives en 1607.
  // Comparer ne fait pas avancer le calendrier et rétablit toujours le taux.
  function comptes(){
    ecoInit();
    const villes=N.filter(n=>!n.col&&ownerN(n.i)===ME()&&exKnown(ME(),n.x,n.y));
    const actif=S.tax,regimes={};
    const projection=marches22.calcul(marches22.moisSuivant(),marches22.present());
    try{
      for(const taux of ['bas','norm','haut']){
        S.tax=taux;
        const bilan=marches22.compte(ME(),projection),i=bilan.I,e=bilan.engagements[1];
        regimes[taux]={recettes:i.inc+Math.max(0,e),depenses:i.up+Math.max(0,-e),solde:bilan.solde,
          villes:villes.map(n=>{
            const q=S.bq[n.id];
            return {id:n.id,nom:n.n,region:regOf(n)||'',ordre:Math.round(S.ord[n.id]??ordTarget(n)),
              cible:Math.round(ordTarget(n)),revenu:townIncome(n),port:!!n.port,
              travaux:q&&BLD[q.k]?BLD[q.k].n+' · '+Math.ceil(q.d)+' j':'',
              equipement:Object.keys(BLD).filter(k=>bl(n.id,k)).map(k=>BLD[k].n+(bl(n.id,k)>1?' '+bl(n.id,k):''))};
          })};
      }
    }finally{S.tax=actif}
    return {vue:++vue,rubrique,or:S.gold[ME()],actif,regimes,commerce:window.comptes102?.(ME())||{}};
  }
  function fiscalite(r){
    if(r.action==='ouvrir'){
      if(S.compagnie||depart)return fermer('Registre réservé aux couronnes.');
      retirer();rubrique='comptes';
    }else{
      if(r.vue!==vue)return {attendre:true};
      if(r.action==='signer'&&['bas','norm','haut'].includes(r.taux)){
        S.tax=r.taux;
        renderAll();
      }
      if(r.action==='localiser'){
        const n=N[NI[r.ville]];
        if(n&&!n.col&&ownerN(n.i)===ME()&&exKnown(ME(),n.x,n.y))
          return {...fermer(),situer:[n.x,n.y]};
      }
    }
    return comptes();
  }
  window.registres100=r=>{
    try{
      if(r.action==='fermer')return fermer();
      if(r.action==='ouvrir'?r.cle==='comptes':rubrique==='comptes')return fiscalite(r);
      if(r.action==='ouvrir'){
        const fin=ouvrir(r);if(fin)return fin;
      }else{
        if(!rubrique||vue!==r.vue)return {attendre:true};
        const fin=intervenir(r);if(fin)return fin;
      }
      if(depart&&ancienne!==S&&S.compagnie)return fermer();
      if(depart&&$('modal').hidden)return fermer('Création annulée.');
      const root=racine(),el=document.activeElement;
      const entree=root.contains(el)&&el?.matches('input[type=text],input:not([type]),input[type=number],textarea,input[type=search]');
      return {vue:++vue,rubrique,entree:!!entree,bas:root.scrollTop+root.clientHeight<root.scrollHeight-2,
        haut:root.scrollTop>1,or:S.gold[ME()],titre:(root.querySelector('h2')?.innerText||'').slice(0,80)};
    }catch(e){console.error('Registre de campagne',e.message);return fermer('Cette opération a été interrompue. Vérifiez la situation sur la carte.')}
  };
}

function relier(page,commander){
  return async req=>{
    const r=await commander(req);
    if(r.registres?.vue&&!r.registres.regimes){
      try{
        const image=await page.screenshot({type:'png',clip:{x:258,y:76,width:1320,height:758},timeout:5500});
        r.registres.png=image.toString('base64');
      }catch{
        const retour=await commander({type:'registres',action:'fermer'});
        retour.registres.motif='Impossible de dessiner le registre. Rouvrez-le depuis la carte.';
        return retour;
      }
    }
    return r;
  };
}
module.exports={installer,relier};
