# Bataille Pike & Shot : portage, limites et points à trancher

Complément de [bataille.md](bataille.md). Rien ici n'est encore décidé : ce sont des constats et des propositions pour la vague 2.

## Comment les références sont produites

`outils/regles/bataille-moteur.cjs` lit les blocs gelés de `src/bataille` et n'en garde que les morceaux de règle, dans l'ordre où
l'ancien jeu les empile : `002` (base), `013` (carrés, fuite, multiplicateurs des ordres de combat), `026` (contacts), `024`
(effectifs), `025` (cohésion, fatigue), `031` (Pike & Shot), `035` (équilibrage). Aucun code de règle n'est recopié : si un bloc
change, `--verifier` échoue. Tout tourne sous Node 22, sans Chromium ni page html.

- `node outils/regles/bataille.cjs` : 81 cas unitaires, quelques secondes.
- `node outils/regles/bataille-mini.cjs` : 3 batailles × 20 graines, environ 1 min 40.

## Comment comparer le portage Godot

- **Cas unitaires** (`bataille.json`) : égalité à 0,000 001 près. Le hasard y est fixé à 0,5, donc chaque nombre sort de la formule
  du cahier. Les cas « dans le temps » (hérisson, retranchement, choc, mêlée de dix secondes, caracole, ralliement) demandent le même
  pas de 0,1 s et le même ordre de traitement dans le pas : caracole (choix de l'ordre) ; contacts, élan, mêlée ; puis par carré
  fuite ou marche, tir ; projectiles ; séparation ; fatigue ; fumée, hérisson, dragons, choc contre les piques, retranchements.
- **Mini-batailles** (`bataille-mini.json`) : comparer aux fourchettes de `sur_20_graines` (vainqueur le plus fréquent, durée, pertes
  entre le minimum et le maximum). Le résultat exact par graine ne peut pas être retrouvé par un autre moteur : il faudrait
  reproduire chaque tirage dans le même ordre, y compris des tirages purement décoratifs de l'ancien jeu (étincelles, poussière,
  place des figurines) mêlés aux règles. Le nouveau moteur aura son propre hasard à graine, séparé du dessin.
- Dans la bataille symétrique `feu-de-ligne`, le camp 0 gagne 13 fois sur 20. C'est compatible avec le hasard sur 20 tirages, mais
  le camp 0 est aussi traité le premier à chaque pas. À surveiller dans le portage : aucun camp ne doit être avantagé par l'ordre de calcul.

## Hors références

Ces règles existent dans l'ancien jeu mais ne sont pas chargées par l'outil. Elles sont décrites ici avec leurs constantes.

| Règle | Où | Ce qu'elle fait | Pourquoi hors références |
|---|---|---|---|
| Déroute générale et poursuite | `013`, fin du bloc | Après 20 s, un camp lâche pied s'il lui reste moins de 42 % de ses hommes en état de combattre (ou moins de 55 % avec un moral moyen sous 34 %), s'il n'a pas au moins 15 % d'hommes de plus que l'autre et s'il n'attend plus de renforts ; le vainqueur poursuit 22 s, puis vient le bilan. | Mêlée à l'interface et aux messages. C'est pourtant elle qui fixe les pertes d'une bataille : sans elle, les mini-batailles vont jusqu'au dernier carré (70 à 75 % de pertes). À porter tôt. |
| Tenir, pousser, repli : déplacements | `013` | Tenir : le carré ne recule pas et ne poursuit pas. Pousser : il avance de 13 % de sa vitesse, pousse l'ennemi (qui perd 0,7 de moral par seconde), sauf si celui-ci tient. Repli : il recule à 40 % de sa vitesse, perd 0,2 de moral par seconde, l'ennemi suit. | Seuls les multiplicateurs de pertes sont dans les références. |
| Relève des rangs | `013` | Le second rang remplace un carré du premier qui faiblit (moins de 50 % d'effectif ou de 35 % de moral). | Comportement automatique, proche de l'IA. |
| Chaîne de commandement | `012` | Près de son général (320 m, 420 m pour le chef), un carré engagé regagne 0,35 de moral par seconde (+0,05 par étoile). Si le général tombe ou fuit : −15 de moral pour son corps, −10 pour toute l'armée si c'est le chef. | Dépend des corps envoyés par la campagne. |
| Renforts | `012`, `015` | Un régiment reçu avec une heure d'arrivée attend hors du champ et entre par le bord qui fait face à la position réelle de son armée. Une armée sans troupe sur le champ appelle ses renforts aussitôt. | Voir « Batailles en instance » ci-dessous. |
| Embuscade | `012` | L'arrière-garde surprise commence isolée, moral ×0,8. | Dépend de la campagne. |
| Brume, vue et surprise | `014` | On ne tire que sur ce qu'on voit. Un carré caché depuis moins de 12 s qui arrive au contact retire 18 de moral à ses victimes, avec un élan ×1,25. | Dépend de la vue, à porter avec elle. |
| Champ généré : gué, marais, pente | `023` | Dans l'eau d'un gué : pertes ×1,3, vitesse ×0,45. Marais : ×1,15, vitesse ×0,42. Pente : de −12 % à +18 % selon la différence de hauteur. | Demande le terrain généré. Les références n'ont que collines et forêts rondes. |
| Villes et assauts | `020`, `021` | Remparts, échelles, brèches. | Autre chantier (sièges). |
| Camps et pillage | `013` | Camp de chaque armée, pillage. | Autre chantier. |
| IA | `027`, `033` | Plan de bataille, doctrine de feu, hérisson automatique. | Ce n'est pas une règle : les mini-batailles suivent un plan fixe écrit dans l'outil. |
| Résolution automatique | campagne, blocs `092`, `093` | Bataille sans la jouer. | Relève de la campagne. |

## Bizarreries de l'ancien moteur, à trancher avant de porter

1. **L'artillerie fond sous la mousqueterie.** Les pertes sont divisées par le nombre de carrés puis multipliées par le facteur
   d'effectif. Pour l'infanterie cela fait ÷10 ×2 ; pour une batterie ÷4 ×4. Un seul rang de mousquetaires à 90 m tue la moitié
   des servants d'une pièce (`tir-sur-canon` : 12 hommes, 6,2 après le tir). Proposition : dans le portage, exprimer les pertes en
   fraction du carré et donner à l'artillerie sa propre résistance.
2. **Les « hommes d'origine ».** Toutes les formules comptent dans une unité héritée (régiment de 600) puis convertissent.
   Proposition : garder les mêmes résultats mais écrire les formules directement en fraction d'effectif du carré, ce que le cahier
   prépare (`X / m0`).
3. **Un carré sorti du champ est perdu en entier** au retour vers la campagne, alors que le code prévoyait 70 % : le test « mort »
   passe avant le test « a fui ». À décider : des fuyards rejoignent-ils leur régiment après la bataille ?
4. **Le boulet part du centre de la pièce pour la distance, de la bouche pour la trajectoire** : 11 m d'écart, sans effet visible.
   À unifier.
5. **La cavalerie qui marche arrive aussi vite que celle qui court sur 60 m** (`charge-elan`) : l'accélération domine. La course ne
   compte que pour le bonus de charge.
6. **Les chevau-légers échappent au réglage « fuite »** (×0,6 en déroute) : oubli probable du bloc 035.
7. **Le tercio en hérisson garde 30 % de pertes en plus au tir** même pour ses mousquetaires abrités, qui ne tirent plus. Voulu ?
8. **Fin de bataille** : dans la règle de base, la bataille finit même si les fuyards pouvaient encore se rallier.

## Batailles en instance séparée, avec renforts en cours de route

Décision du 16 décembre, telle que résumée dans le brief : la bataille se joue dans sa propre instance pendant que la campagne
continue, et des armées peuvent la rejoindre en route. Ce que cela change par rapport à l'ancien moteur :

1. **État propre et complet.** Aujourd'hui la bataille vit dans des variables globales d'une page. Il faut un objet « bataille »
   autonome : carrés, projectiles, fumée, vent, retranchements, horloge, graine. Il se sauvegarde et se recharge en entier, et
   plusieurs batailles peuvent tourner en même temps.
2. **Hasard à graine, par bataille**, séparé du dessin. C'est la condition du serveur qui fait foi et des tests.
3. **Ordres en commandes.** Marcher, attaquer, courir, mode de feu, hérisson, creuser, caracole, tenir, pousser, repli : chacun
   devient une commande sérialisable datée par le pas de simulation. La liste est celle du cahier, section 6.
4. **Horloge liée à la campagne.** Aujourd'hui les renforts arrivent à une heure fixée au lancement. Il faut une règle de
   conversion entre le temps de bataille et le temps de campagne, pour qu'une armée qui marche sur la carte entre sur le champ quand
   elle y arrive vraiment, et par le bord qui correspond à sa route (la règle du bord existe déjà : direction de l'armée vue du
   centre du champ).
5. **Entrée et sortie en cours de bataille.** Ajouter des régiments à une bataille commencée (découpage en carrés, placement au
   bord, ordre de marche vers le champ) et en retirer (retraite ordonnée : un camp doit pouvoir quitter le champ sans être détruit,
   ce que l'ancien moteur ne sait pas faire).
6. **Fin de bataille à revoir.** « Plus aucun carré en état de combattre » ne suffit plus si des renforts sont en route : la
   bataille ne se termine que si aucun renfort ne peut arriver avant la fin de la poursuite. La déroute générale (42 %) doit compter
   les renforts attendus.
7. **Résultat rendu à la campagne par l'instance**, jamais par le client : pertes par régiment, fuyards, prisonniers, durée,
   vainqueur. Le lien actuel (retour de la somme des carrés) se garde, corrigé du point 3 des bizarreries.
8. **Bataille non regardée.** Une instance que personne ne regarde doit donner le même résultat que si on la regardait : même
   moteur, sans affichage, en accéléré. La résolution automatique de la campagne (blocs `092` et `093`) pourrait alors disparaître,
   à condition qu'une bataille coûte peu : aujourd'hui la recherche de cibles et la séparation des carrés comparent beaucoup de
   paires, il faudra une grille.
9. **Seize joueurs.** Un régiment est commandé par un joueur ou par l'IA ; un allié qui arrive en renfort garde ses carrés. Le
   moteur ne connaît que deux camps : garder deux camps par bataille, avec plusieurs commandants par camp.

## Ordre de portage proposé

1. Types et carrés (table des types, découpage, tercio) et `pertes` : cas `pertes-*`, `deroute-*`.
2. Corps à corps, flanc, élan, multiplicateurs : cas `melee-*`, `charge-elan`.
3. Tir des armes à feu, fumée, ligne de tir : cas `tir-*`.
4. Artillerie : cas `canon-*`.
5. Déplacement, contacts, séparation, fuite et ralliement, fatigue : cas dans le temps.
6. Hérisson, retranchement, dragons, caracole.
7. Déroute générale et poursuite, puis les trois mini-batailles.
8. Instance, commandes, renforts.
