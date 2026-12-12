'use strict';

// Aucun accès au jeu ou aux sauvegardes. F10 consulte l'état sans lancer deux téléchargements.
function surveiller(updater, nom, ui) {
  let etat='repos', manuel=false, version='', dialogue=false, detail='';
  const titre=t=>ui.titre(nom+'   ·   '+t+'   ·   F10');
  const afficher=async(message,texte,pret=false)=>{
    if(dialogue)return;
    dialogue=true;
    try{
      const {response}=await ui.avertir({type:'info',title:nom,message,detail:texte,
        buttons:pret?['Redémarrer maintenant','Plus tard']:['Fermer'],defaultId:pret?1:0,cancelId:pret?1:0});
      if(pret&&response===0)updater.quitAndInstall(false,true);
    }catch(e){console.warn('[maj]',e.message)}
    finally{dialogue=false}
  };
  function echec(){
    if(etat==='pret'||etat==='erreur')return;
    etat='erreur';titre('Vérification impossible');
    if(manuel)afficher('Mise à jour indisponible','Vérifiez votre connexion et réessayez avec F10. La partie peut continuer.');
    manuel=false;
  }
  function proposer(){
    afficher('La version v'+version+' est prête.','Sauvegardez votre partie avant de redémarrer. « Plus tard » installe la mise à jour à la fermeture.',true)
  }
  if(updater){
    updater.autoDownload=true;updater.autoInstallOnAppQuit=true;
    updater.on('error',echec);
    updater.on('update-not-available',()=>{
      if(etat==='pret')return;
      etat='repos';titre('À jour');
      if(manuel)afficher('Aucune nouvelle version publiée.',nom+' est installé.');
      manuel=false
    });
    updater.on('update-available',info=>{
      version=info.version;etat='chargement';detail='Téléchargement de v'+version;titre(detail)
    });
    updater.on('download-progress',p=>{
      if(etat!=='chargement'||!Number.isFinite(p.percent))return;
      detail='Téléchargement de v'+version+' · '+Math.round(p.percent)+' %';titre(detail)
    });
    updater.on('update-downloaded',info=>{
      version=info.version;etat='pret';manuel=false;titre('v'+version+' prête');proposer()
    });
  }
  async function verifier(explicite=false){
    if(etat==='pret'){if(explicite)proposer();return}
    if(etat==='chargement'){if(explicite)afficher(detail,'Le jeu continue de fonctionner pendant le téléchargement.');return}
    manuel=manuel||explicite;
    if(etat==='recherche')return;
    etat='recherche';titre('Recherche de mise à jour');
    if(!updater){echec();return}
    try{
      const r=await updater.checkForUpdates();
      if(r?.downloadPromise)await r.downloadPromise;
      if(etat==='recherche')echec()
    }catch{echec()}
  }
  return {verifier}
}
module.exports={surveiller};
