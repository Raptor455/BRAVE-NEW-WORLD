'use strict';
const $=id=>document.getElementById(id);
const erreurs={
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
for(const id of ['godot','coop','arreter','archives','importer','telecharger','retour','verifier','raccourci']){
  $(id).onclick=()=>{
    if(modale.open)modale.close();
    bnw[id]();
  };
}
$('zip').onclick=()=>bnw.importer();
$('obtenir').onclick=()=>bnw.telecharger();
document.addEventListener('keydown',e=>{
  if(e.key==='F10' && !e.repeat && !modale.open && !$('verifier').hidden){
    e.preventDefault();
    $('verifier').click();
  }
});
const version=n=>n?'V'+n.replace(/\.0\.0$/,''):'';
bnw.ecouter(g=>{
  const occupe=['initial','choix','copie','recherche','transfert','extraction','controle','ouverture','jeu'].includes(g.phase);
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
    initial:'Détection de Godot…',
    local:g.present?'Disponible hors ligne · Coopération à deux sur ce PC':'Installe la campagne pour commencer.',
    pause:'Version précédente restaurée · Mises à jour en pause',
    pret:'Campagne à jour · Coopération à deux sur ce PC',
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
  $('natif').textContent=textes[g.phase];
  $('natif').dataset.ton=g.phase==='erreur'||g.pause?'attention':g.present&&!occupe?'ok':'attente';
  $('avance').hidden=!Number.isFinite(g.pct);
  if(!$('avance').hidden)$('avance').value=g.pct;
});
