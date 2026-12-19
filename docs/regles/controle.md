# Contrôle des provinces

Cahier du domaine `controle` (rattrapage de la V250, fil R2). Règles pures : `jeu/simulation/controle_regles.gd` (réseau, présence, front, pertes) et `sieges_regles.gd` (un site seul, phase d'une province, ordres de place, voir [sieges.md](sieges.md)). Domaine branché : `jeu/simulation/controle.gd`. Références : `jeu/tests/references/controle.json` (4 règles, 30 cas), produites par `node outils/regles/controle.cjs` (`--verifier` pour contrôler). Tests : `test_controle.gd` (références) et `test_controle_partie.gd` (partie).

## D'où viennent les valeurs

Le moteur européen V240-V250, `jeu/outils/europe240.cjs`, tourne tel quel dans un bac à sable Node, sur son vrai catalogue (`jeu/atlas240.gd`). Le moteur V190 de la France (`controle190.cjs`) est déjà la source de `sieges.json`.

## Une seule règle pour toute l'Europe

La V250 avait deux moteurs : la France (V190, réserves, régions) et le reste de l'Europe (V240, sans réserve). Godot n'en garde qu'un, celui de la V240 généralisé : chaque site a pour souverain son pays de 1607 (`pays` dans `localites.json`), chaque pays a son réseau, et les réserves de garnison (10 or, 100 hommes, trois par pays) sont ouvertes à tous.

## Ce qui se passe chaque jour

1. La paix rend au souverain les sites occupés et lève les investissements sans guerre.
2. Une armée de campagne arrêtée sur un site secondaire pèse sur lui (ses hommes, par camp). Elle l'investit si elle dépasse garnison + défenseurs + appui ; il tombe au bout de sa durée ([sieges.md](sieges.md)). Sans supériorité, deux jours sont perdus par jour.
3. Une province est disputée dès qu'un de ses lieux est occupé ou assiégé. Elle perd alors de la stabilité (1 par jour, 2 occupée, 3 conquise, moins 1 si la présence est amie, moins 1 avec secours) et de la population tous les cinq jours de front (sans secours, jamais sous 40). Sept jours de calme referment le front ; stabilité +1 par jour (+2 avec secours), population +1 tous les trois jours (chaque jour avec secours).
4. Le souverain perd chaque mois : 3 or par fort occupé, 2 par passage, 1 par autre lieu, plus 1 si la province est occupée, 2 si conquise, plus un trouble par seuil franchi (stabilité sous 75, population sous 90). Cumulé chaque jour, prélevé par trentièmes entiers dans la limite du trésor.

## Réseau et appui

Les lignes partent des villes de campagne ouvertes et suivent les liaisons de `localites.json` sans passer une frontière ni un lieu fermé (occupé ou assiégé). Un site relié à un autre fort par trois liaisons ouvertes au plus reçoit 50 hommes d'appui ; un site tenu par son souverain reçoit aussi 10 hommes par point de présence amie (armées à 16 km : 1 point dès 100 hommes, 2 dès 1 000, 3 dès 3 000 ; les ennemies retranchent). Un fort du souverain coupé de ses lignes perd deux jours de siège. Priorité (lieux regagnés si on rouvre ce lieu) et impact (lieux perdus s'il ferme) servent au registre.

## Ordres

| Commande | Données | Effet |
|---|---|---|
| `place_ordre` | `pays`, `lieu`, `action` : `ameliorer`, `renforcer`, `retirer` | Fort tenu et libre : niveau II pour 40 or, III pour 70 ; réserve 10 or ; retrait sans remboursement |
| `province_secours` | `pays`, `province` | 15 or : +12 stabilité, +4 population, 30 jours de secours |

## Différences assumées avec la V250

- Une armée pèse sur le site où elle s'arrête (graphe de marche), non sur le plus proche à 4 km.
- L'effet des sites sur les vivres des armées voisines (V190 : +0,10 ou −0,15/−0,35 jour par jour) n'est pas encore branché : il revient au domaine du ravitaillement.
- L'exercice de Normandie et les poches de controle190 (points d'articulation) ne sont pas repris : la priorité et l'impact suivent la V240.
