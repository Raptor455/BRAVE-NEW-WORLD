'use strict';
const $=id=>document.getElementById(id);
const erreurs={
  absent:'Paquet absent de la publication stable. Utilise le ZIP V40.',
  limite:'Trop de demandes. Réessaie plus tard.',
  invalide:'Fichiers non conformes. Choisis le ZIP V40 d’origine.',
  format:'Nouveau lanceur ou 7-Zip requis.',
  disque:'Vérifie les droits et l’espace disque.',
  extraction:'Extraction impossible. Vérifie tar.exe et l’espace libre.',
  demarrage:'Démarrage impossible. Vérifie les fichiers de Godot.',
  reseau:'Connexion indisponible. La copie locale est conservée.'
};
const modale=document.querySelector('dialog');
$('options').onclick=()=>modale.showModal();
$('fermer').onclick=()=>modale.close();
let annulation=false;
$('verifier').onclick=()=>annulation?bnw.annuler():bnw.verifier();
for(const id of ['jouer','godot','coop','arreter','archives','importer','telecharger']){
  $(id).onclick=()=>{
    if(modale.open)modale.close();
    bnw[id]();
  };
}
$('zip').onclick=()=>bnw.importer();
$('obtenir').onclick=()=>bnw.telecharger();
document.addEventListener('keydown',e=>{
  if(e.key==='F10' && !e.repeat && !modale.open && !annulation && !$('verifier').hidden){
    e.preventDefault();
    $('verifier').click();
  }
});
function afficher(id,texte,ton){
  const cible=$(id);
  if(cible.textContent!==texte)cible.textContent=texte;
  cible.dataset.ton=ton;
}
function progression(id,pct){
  $(id).hidden=!Number.isFinite(pct);
  if(!$(id).hidden)$(id).value=pct;
}
bnw.ecouter(({phase,version,raison,cible,pct,stable,portable,godot:g})=>{
  const attente=['recherche','transfert','controle','ouverture'].includes(phase);
  const local=['local','secours','erreur'].includes(phase);
  const actif=!['local','retour','installe','erreur','initial'].includes(g.phase);
  const bloque=actif || phase==='ouverture';
  const classique={
    recherche:'Recherche des mises à jour…',
    transfert:'Téléchargement de la version '+cible+' · '+pct+' %',
    controle:'Vérification de la version '+cible+'…',
    pret:portable?'Édition portable · Aucun correctif disponible':'Version stable à jour',
    installe:'Mise à jour terminée',
    erreur:raison==='reseau'?'Hors ligne · Copie locale disponible':raison==='invalide'?'Mise à jour refusée · Copie locale préservée':erreurs[raison]||'Mise à jour indisponible',
    secours:'Version de secours disponible',
    local:'Version locale · Prête à jouer',
    ouverture:'Chargement de la carte du monde…'
  };
  afficher('etat',classique[phase],phase==='erreur'?'attention':attente?'attente':'ok');
  $('version').textContent=portable?'v'+version.split('.')[0]+' · main':'v'+version;
  progression('avance-classique',phase==='transfert'?pct:null);
  $('jouer').disabled=attente||bloque;
  $('jouer').querySelector('span').textContent=local?'Jouer hors ligne':'Jouer';
  annulation=attente && phase!=='ouverture';
  $('verifier').hidden=phase==='secours'||!stable;
  $('verifier').disabled=bloque;
  $('verifier').querySelector('span').textContent=annulation?'Annuler la mise à jour classique':'Mises à jour classiques';
  $('verifier').querySelector('kbd').hidden=annulation;
  const natif={
    initial:'Détection de Godot…',
    local:g.present?'Disponible hors ligne · À deux sur ce PC':'Installer la V40 · ZIP de 365 Mo',
    choix:'Sélection du ZIP…',
    copie:'Vérification du ZIP…',
    recherche:'Recherche de Godot V40…',
    transfert:'Téléchargement de Godot · '+g.pct+' %',
    extraction:'Extraction de la campagne…',
    controle:'Vérification du jeu · '+g.pct+' %',
    installe:'Godot est prêt à jouer',
    ouverture:'Ouverture de la campagne…',
    jeu:'Partie en cours',
    retour:'Partie fermée · F9 pour reprendre en solo',
    erreur:erreurs[g.raison]||'Godot indisponible. Vérifie le ZIP V40.'
  };
  afficher('natif',natif[g.phase],g.phase==='erreur'?'attention':g.present&&!actif?'ok':'attente');
  progression('avance',g.pct);
  $('campagne').hidden=!g.present && g.phase!=='initial';
  $('installer').hidden=!$('campagne').hidden;
  for(const id of ['godot','coop','zip','obtenir','options','archives','importer','telecharger']){
    $(id).disabled=bloque||g.phase==='initial';
  }
  $('arreter').hidden=!['copie','recherche','transfert','extraction','controle'].includes(g.phase);
});
