'use strict';
const $=id=>document.getElementById(id);
const erreurs={
  invitation:'Invitation incomplète ou incorrecte. Recopie tout le code.',
  expire:'Invitation expirée. Crée une nouvelle invitation.',
  pointSalon:'Point F5 indisponible. Il faut une partie solo France 1607 hors bataille avec au moins deux généraux disponibles.',
  versionSalon:'Installe la campagne V119 ou ultérieure pour jouer en réseau.',
  reseauLocal:'Salon inaccessible. Vérifie le réseau privé, le code et les deux versions de campagne.',
  couronnes:'Choisis deux couronnes différentes.',
  conflit:'Un autre raccourci porte déjà ce nom. Il a été conservé.',
  absent:'Aucun paquet sur le canal stable. Choisis le ZIP V40.',
  ancienne:'La version proposée est plus ancienne. Ta copie est conservée.',
  limite:'Limite de requêtes atteinte. Réessaie plus tard.',
  invalide:'Fichiers non conformes. Vérifie le paquet ou réinstalle Godot.',
  disque:'Vérifie les droits et l’espace disque disponible.',
  extraction:'Extraction impossible. Vérifie tar.exe et l’espace libre.',
  demarrage:'Démarrage impossible. Vérifie les fichiers de Godot.',
  reseau:'Connexion indisponible. Réessaie plus tard.'
};
const modale=document.querySelector('dialog');
$('options').onclick=()=>modale.showModal();
$('fermer').onclick=()=>modale.close();
for(const id of ['godot','arreter','archives','importer','telecharger','retour','verifier','raccourci']){
  $(id).onclick=()=>{
    if(modale.open)modale.close();
    bnw[id]();
  };
}
$('zip').onclick=()=>bnw.importer();
$('obtenir').onclick=()=>bnw.telecharger();
document.addEventListener('keydown',e=>{
  if(e.key==='F10' && !e.repeat && !modale.open && !salon.open && !$('verifier').hidden){
    e.preventDefault();
    $('verifier').click();
  }
});
const salon=$('salon');
const nations={fra:'France',ang:'Angleterre',esp:'Espagne',hol:'Provinces-Unies',por:'Portugal'};
let actif=false,timer,compatible=false,vue='nouveau';
for(const id of ['hote','invite']){
  for(const [cle,nom] of Object.entries(nations))$(id).add(new Option(nom,cle));
}
$('invite').value='ang';
$('mode').add(new Option('France partagée · Dernier F5','reprise'));
const explication=$('partage').textContent;
function regler(){
  const partage=$('mode').value!=='cours';
  $('partage').textContent=$('mode').value==='reprise'?
    'Reprends ton dernier point F5 français. Ton partenaire commandera le deuxième général disponible. Le fichier reste sur ce PC.':explication;
  $('couronnes').hidden=partage;
  $('partage').hidden=!partage;
  for(const o of $('invite').options)o.disabled=o.value===$('hote').value;
  if($('invite').value===$('hote').value)$('invite').value=[...$('invite').options].find(o=>!o.disabled).value;
  $('creer').disabled=actif||!compatible||!$('reseau').value;
  $('entrer').disabled=actif||!compatible||!$('saisie').value.trim();
  for(const id of ['nouveau','ici','rejoindre','reseau','mode','hote','invite','saisie'])$(id).disabled=actif;
}
function choisir(id){
  vue=id;
  for(const [bouton,section] of [['nouveau','creation'],['rejoindre','entree'],['ici','local']]){
    $(bouton).setAttribute('aria-pressed',String(id===bouton));
    $(section).hidden=id!==bouton;
  }
  $('attente').hidden=id!=='attente';$('choixSalon').hidden=id==='attente';
  $('titreSalon').textContent=id==='attente'?'Salon privé ouvert':'Jouer à deux';
  $('avis').textContent=id==='ici'||id==='attente'?'':!compatible?erreurs.versionSalon:
    id==='nouveau'&&!$('reseau').value?'Aucun réseau local privé disponible.':'';
  regler();
  if(id==='rejoindre')$('saisie').focus();
}
for(const id of ['nouveau','ici','rejoindre'])$(id).onclick=()=>choisir(id);
for(const id of ['mode','hote','reseau'])$(id).onchange=regler;
$('saisie').oninput=regler;
$('saisie').onkeydown=e=>{if(e.key==='Enter'&&!e.repeat)$('entrer').click()};
$('coop').onclick=()=>{
  $('reseau').replaceChildren();
  choisir(compatible?'nouveau':'ici');salon.showModal();
  if(compatible)bnw.reseaux();
};
bnw.cartes(cartes=>{
  if(!salon.open||actif)return;
  $('reseau').replaceChildren(...cartes.map(ip=>new Option(ip,ip)));
  choisir(vue);
});
$('deux').onclick=()=>{salon.close();bnw.coop()};
$('quitterSalon').onclick=()=>salon.close();
function effacer(){
  clearInterval(timer);
  $('saisie').value=$('codeSalon').value='';
  $('copier').textContent='Copier le code';
}
salon.onclose=()=>{
  if(actif)bnw.arreter();
  actif=false;effacer();$('reseau').replaceChildren();
};
$('creer').onclick=()=>{
  actif=true;regler();
  const deux=$('mode').value==='cours',reprise=$('mode').value==='reprise';
  $('affectation').textContent=deux?'Toi · '+nations[$('hote').value]+'     /     Partenaire · '+nations[$('invite').value]:reprise?'France partagée · Reprise F5':'France partagée · Deux généraux';
  bnw.creer($('reseau').value,deux,[$('hote').value,$('invite').value],reprise);
};
$('entrer').onclick=()=>{
  actif=true;regler();
  bnw.rejoindre($('saisie').value.trim());$('saisie').value='';
};
bnw.invitation(code=>{
  if(!actif||!salon.open)return;
  choisir('attente');$('codeSalon').value=code;
  const limite=Date.now()+120000;
  function actualiser(){
    const s=Math.max(0,Math.ceil((limite-Date.now())/1000));
    $('delai').textContent='Expire dans '+Math.floor(s/60)+' min '+String(s%60).padStart(2,'0')+' s';
    if(!s)effacer();
  }
  actualiser();timer=setInterval(actualiser,500);
});
$('codeSalon').onclick=()=>$('codeSalon').select();
$('copier').onclick=async()=>{
  try{await navigator.clipboard.writeText($('codeSalon').value);$('copier').textContent='Code copié'}
  catch{$('codeSalon').select();$('avis').textContent='Appuie sur Ctrl + C pour copier.'}
};
const version=n=>n?'V'+n.replace(/\.0\.0$/,''):'';
bnw.ecouter(g=>{
  const occupe=['initial','choix','copie','recherche','transfert','extraction','controle','ouverture','jeu','invitation','connexion'].includes(g.phase);
  $('campagne').hidden=!g.present && g.phase!=='initial';
  $('installer').hidden=!$('campagne').hidden;
  $('edition').textContent=g.present?'Godot '+version(g.numero):'Godot';
  for(const id of ['godot','coop','zip','obtenir','options','archives','importer','telecharger','retour','verifier','raccourci']){
    $(id).disabled=occupe;
  }
  $('raccourci').hidden=!g.portable;
  $('arreter').hidden=!['copie','recherche','transfert','extraction','controle'].includes(g.phase);
  $('verifier').hidden=!g.enLigne || !g.present;
  $('verifier').querySelector('span').textContent=g.pause?'Mises à jour en pause':'Vérifier les mises à jour';
  $('verifier').onclick=g.pause?()=>$('options').click():()=>bnw.verifier();
  $('obtenir').hidden=$('telecharger').hidden=!g.enLigne;
  $('retour').hidden=!g.precedent;
  $('retour').textContent='Revenir à '+version(g.precedent)+' et suspendre les mises à jour';
  $('importer').hidden=g.present && g.numero!=='40.0.0';
  $('telecharger').textContent=g.pause?'Reprendre les mises à jour':g.present?'Réinstaller en ligne':'Télécharger';
  $('auto').textContent=g.pause?'Tu utilises une version de secours. Les mises à jour sont suspendues jusqu’à leur reprise ci-dessous.':
    'La version stable est vérifiée au démarrage et avec F10. Les mises à jour laissent tes sauvegardes en place.';
  $('conseil').textContent=$('importer').hidden?'Une réinstallation télécharge le paquet stable complet. Prévois 1,5 Go libres.':
    'Choisis BNW-V40-Godot.zip ou télécharge la campagne stable. Prévois 1,5 Go libres.';
  const textes={
    connexion:'Connexion au salon privé…',
    invitation:'Invitation en attente · Réseau local',
    initial:'Détection de Godot…',
    local:g.present?'Disponible hors ligne · Deux joueurs sur ce PC ou en réseau privé':'Installe la campagne pour commencer.',
    pause:'Version précédente restaurée · Mises à jour en pause',
    pret:'Campagne à jour · Deux joueurs sur ce PC ou en réseau privé',
    annule:g.present?'Opération annulée · Copie locale disponible':'Installation annulée',
    raccourci:'Raccourci prêt sur le bureau · Brave New World - Godot',
    choix:'Sélection du ZIP…',
    copie:'Vérification du ZIP…',
    recherche:'Recherche des mises à jour de Godot…',
    transfert:'Téléchargement de Godot '+version(g.cible)+' · '+g.pct+' %',
    extraction:'Extraction de la campagne…',
    controle:'Vérification des fichiers · '+g.pct+' %',
    installe:'Godot '+version(g.numero)+' est prêt à jouer',
    ouverture:'Ouverture de la campagne…',
    jeu:'Partie en cours',
    retour:g.pause?'Version de secours · Mises à jour en pause':'Partie fermée · F9 pour reprendre en solo',
    erreur:g.raison==='reseau' && g.present?'Hors ligne · Ta campagne reste disponible':erreurs[g.raison]||'Opération impossible.'
  };
  compatible=parseInt(g.numero,10)>=119;
  if(actif&&salon.open){
    if(g.phase==='jeu'){actif=false;salon.close()}
    else if(g.phase==='erreur'||g.phase==='annule'){
      actif=false;effacer();choisir(vue==='attente'?'nouveau':vue);
      $('avis').textContent=textes[g.phase];
    }else if(g.phase!=='invitation')$('avis').textContent=textes[g.phase];
  }
  $('natif').textContent=textes[g.phase];
  $('natif').dataset.ton=g.phase==='erreur'||g.pause?'attention':g.present&&!occupe?'ok':'attente';
  $('avance').hidden=!Number.isFinite(g.pct);
  if(!$('avance').hidden)$('avance').value=g.pct;
});
