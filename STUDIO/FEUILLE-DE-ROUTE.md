# Feuille de route après la V110

**Propositions à arbitrer · Studio 1.0**. Le dernier périmètre jouable décrit ici est la [V110](HISTORIQUE.md). Les pistes suivantes n’attribuent aucune version, date ou tâche. Vérifier les décisions du fil courant avant de reprendre une piste.

## Priorités proposées

| Piste | Choix pour le joueur et conséquence attendue | Démonstration attendue |
|---|---|---|
| 1. Suivre la santé des comptes | Identifier ce qui explique le solde avant de lever l’impôt. Distinguer un mauvais mois d’un déficit durable réduirait les décisions prises sur une seule clôture. | Comparer plusieurs trajectoires des cinq couronnes avec le [contrôle économique](../prototypes/campagne31/outils/valider-equilibre105.cjs). Conserver graine, durée, pas, pays inactif et variante. Examiner ventes, droits et redevances avant tout changement de coefficient. |
| 2. Relier dépôt, convoi et armée | Choisir entre payer une livraison et interrompre la marche avant la pénurie. | Rejouer une livraison du départ à la réception. Charger un point en cours de route, puis vérifier le débit, les rations reçues et l’absence de double livraison. L’[audit](../prototypes/campagne31/PARITE-V101.md) classe le circuit terrestre en accès seul. |
| 3. Rendre les transports maritimes plus prévisibles | Répartir transports et escorte selon les places et les réserves. Un détour doit rendre son coût en vivres visible. | Avec la [marine](../prototypes/campagne31/marine.gd), tester embarquement, séparation, escale, reprise et débarquement. Recompter les hommes et les navires à chaque étape. |
| 4. Étendre la coopération | Après validation du réseau local, décider si deux joueurs doivent pouvoir se partager une bataille. Le partage donnerait à chacun la responsabilité d’une formation. | D’abord reproduire sur deux machines les ordres, la déconnexion et la reprise. Traiter l’attribution des unités en bataille comme une décision distincte. Voir les [limites](BUGS-CONNUS.md). |

## Conditions de comparaison

Pour une migration d’écran vers Godot, rejouer le même acte depuis le même point. Comparer aperçu, coût, refus d’une commande périmée, résultat et reprise. Vérifier que l’annulation laisse la campagne intacte lorsque la commande est un aperçu.

Pour un changement de rendu, appliquer le [protocole visuel](DIRECTION-ARTISTIQUE.md). Séparer les simulations accélérées des essais graphiques. Le [micro-banc du masque](../prototypes/campagne31/outils/essai_110_masque.gd) mesure une opération de caméra. Mesurer à part la cadence sur le parcours complet avant d’annoncer un gain global.

À la prochaine passation, déplacer les livraisons vérifiées dans l’[historique](HISTORIQUE.md) et indiquer pour chaque piste conservée sa première preuve manquante.
