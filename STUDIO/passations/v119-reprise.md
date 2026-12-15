# v119-reprise

2026-12-15T23:00:43+00:00
Branche cycle/salons · HEAD d8503f2
Périmètre réservé installeur/lanceur, installeur/salon.test.js, prototypes/campagne31/bilan-v119.md, prototypes/campagne31/outils/passerelle.cjs, prototypes/campagne31/outils/synchro.cjs, prototypes/campagne31/outils/valider-salon119.cjs, prototypes/campagne31/reprise119.gd
État Git à la clôture (avant ajout de cette fiche)
~~~
M  installeur/lanceur/accueil.js
M  installeur/lanceur/pont.js
M  installeur/lanceur/salon.js
M  installeur/salon.test.js
M  prototypes/campagne31/bilan-v119.md
M  prototypes/campagne31/outils/passerelle.cjs
M  prototypes/campagne31/outils/synchro.cjs
M  prototypes/campagne31/outils/valider-salon119.cjs
A  prototypes/campagne31/reprise119.gd
~~~

## Fait
Nouvelle invitation France partagée depuis le point F5 local de l’hôte. Le contrôle Godot et le reclassement des deux chefs précèdent l’ouverture du port.

## Reste
Essai sur deux ordinateurs physiques. Rejouer le banc complet après intégration.

## Decision
Seul le point principal français signé par Godot est accepté. Aucune autorisation de chargement en cours de partie et aucune sauvegarde transmise à l’invité.

## Tests
Trois tests du lanceur réussis. Point créé avec session.gd dans un profil jetable au jour 1. Après reprise, deux clients au jour 2, rôles distincts, journal local absent de la réponse du partenaire, sauvegarde solo après déconnexion. Deux captures Electron hors écran de la sélection F5 et du refus sur point absent.

## Limite
Premier délai de 160 s dépassé à la fermeture du navigateur après le jour 2. Contrôles négatifs relancés avec délai élargi. Passage Studio rapide relancé. Aucune reconnexion à chaud.

## Suite
node prototypes/campagne31/outils/valider-salon119.cjs --reprise avec les variables Studio et un profil isolé.
