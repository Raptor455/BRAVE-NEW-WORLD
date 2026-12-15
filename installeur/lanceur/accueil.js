'use strict';
const $=s=>document.querySelector(s);
const erreurs={
  limite:'Trop de vérifications sur cette connexion. Réessayez plus tard.',
  invalide:'Le fichier reçu est incomplet ou invalide. La version locale est conservée.',
  format:'Cette publication nécessite un nouveau lanceur ou 7-Zip pour Windows.',
  disque:'Vérifiez les droits d’écriture et l’espace disque disponible.',
  extraction:'Impossible de lire le paquet. La version locale est conservée.',
  reseau:'Connexion indisponible. Vous pouvez jouer avec la version locale.'
};
let annulation=false;
$('#verifier').onclick=()=>annulation?bnw.annuler():bnw.verifier();
$('#jouer').onclick=()=>bnw.jouer();
document.addEventListener('keydown',e=>{
  if (e.key==='F10' && !e.repeat && !annulation) { e.preventDefault(); $('#verifier').click(); }
});
bnw.ecouter(({phase,version,raison,cible,taille,pct})=>{
  const transfert=phase==='transfert';
  const attente=['recherche','transfert','controle','ouverture'].includes(phase);
  const erreur=phase==='erreur';
  const local=phase==='local' || phase==='secours' || erreur;
  const messages={
    recherche:['Recherche de mises à jour…','Vérification de la dernière version stable.'],
    transfert:['Mise à jour en cours · '+pct+' %','Version '+cible+'   ·   '+(taille/1048576).toFixed(1).replace('.',',')+' Mo'],
    controle:['Vérification des fichiers…','Préparation de la version '+cible+'.'],
    pret:['Le jeu est à jour','La dernière version stable est prête.'],
    installe:['Mise à jour terminée','La version '+version+' est prête à jouer.'],
    erreur:[raison==='reseau'?'Mode hors ligne':'Mise à jour indisponible',erreurs[raison]||erreurs.reseau],
    secours:['Version de secours','Le jeu fourni avec le lanceur reste disponible.'],
    local:['Version locale','Vous pouvez jouer sans connexion.'],
    ouverture:['Ouverture du jeu…','Chargement de la carte du monde.']
  };
  const [titre,message]=messages[phase];
  $('#etat').textContent=titre;
  $('#message').textContent=message;
  $('#version').textContent='Version '+version;
  $('#marque').setAttribute('d',attente?'M16 8v9l5 3':local?'M16 10v1m0 5v6':'M9 16l5 5 9-10');
  $('progress').hidden=!transfert;
  if(transfert) $('progress').value=pct;
  $('#jouer').disabled=attente;
  $('#jouer span').textContent=local?'Jouer hors ligne':'Jouer';
  annulation=attente && phase!=='ouverture';
  $('#verifier').hidden=phase==='secours';
  $('#verifier').disabled=phase==='ouverture' || phase==='secours';
  $('#verifier span').textContent=annulation?'Annuler et rester hors ligne':local?'Réessayer':'Vérifier les mises à jour';
  document.body.dataset.mode=attente?'attente':local?'local':'pret';
});
