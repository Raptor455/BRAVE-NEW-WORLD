# Compagnie de l’Atlantique

Dans une campagne solo, ouvrir **Marine → Compagnie de l’Atlantique** ou passer par **Outre-mer**. Choisir les ports, la mission et l’escorte. La carte affiche le trajet navigable avant la confirmation. Une fois le convoi parti, **Localiser** centre la carte sur lui.

![France, printemps 1607, traversée de Bordeaux à Port-Royal](essais-1607/convoi.jpg)

## Affrètements

Chaque destination accepte un départ tous les 90 jours, sans superposition. Une cargaison contient 12 balles. Le jeu utilise d’abord les produits d’Europe en réserve puis facture 2 or par balle manquante. Une escorte supplémentaire de trois navires coûte 18 or. Ce contrat ajoute une protection au calcul du commerce et ne crée pas d’escadre jouable.

| Mission | Frais fixes | À l’arrivée |
|---|---:|---|
| Greniers | 26 or | Jusqu’à 48 unités de vivres aux communautés en paix dans un rayon de 180 km. Les réserves les plus faibles en mois passent en premier. |
| Ateliers | 38 or | Les villages voisins en activité gagnent 12 points de croissance annuelle pendant 10 jours par balle reçue, sans cumul des bonus. |
| Foire | 32 or | Un traité de commerce local doit être valide au départ et à destination. Chaque lot de 6 balles offert augmente de 1 la réputation commune. |

Les conditions sont revérifiées à l’arrivée. Le reliquat va au magasin du port. Les convois subissent les mêmes tempêtes et prises que le commerce existant. Un siège, un blocus adverse ou les glaces suspendent la livraison pour 30 jours maximum. Après ce délai ou si le port change de camp, la cargaison est perdue.

Les coûts, durées et portées sont des paramètres de jeu. La carte de situation représente les côtes du jeu indépendamment du voile d’exploration, sans position de force étrangère. Les alertes de campagne signalent une disette, un débarquement suspendu ou un traité qui arrive à échéance.

## Contrôles

- `node outils/controle/atlantique.js` vérifie le devis, les restrictions multijoueur, la consommation du stock, le chargement partiel, la livraison unique, la diplomatie, les ateliers et la perte du port.
- `node outils/controle/controle.js seul=atlantique` vérifie la fenêtre, le passage à la diplomatie, le départ et la reprise de la sauvegarde. Le test fait avancer uniquement les navires de commerce pour isoler la traversée des rencontres aléatoires.
- Essai local avec Chromium 131, Node 24 et les dépendances hors ligne. Pour la France, trajet Bordeaux – Port-Royal de 5 433 km, reprise après 510 km et 12 balles en magasin en l’absence de communautés. Le même parcours a été vérifié sur les pages préparées pour le paquet hors ligne. Aucun test natif Windows.
