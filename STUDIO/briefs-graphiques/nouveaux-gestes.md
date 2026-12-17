# Retouche 2 · Nouveaux gestes

**But pour le joueur.** Il voit ce que fait une troupe sans lire un panneau : elle marche, elle attend, elle charge son arme, elle tire, elle croise les piques, elle charge, elle fuit.

## État actuel

- Chaque planche a 17 colonnes : 16 phases de marche et une pose de repos (`regiment04.gd` : `POSES`, `REPOS`, fonction `pose`). `souffle` ajoute une respiration au repos.
- `outils/figurines04.cjs` demande à `miniature1607` les phases 17 à 32 pour un fantassin et 32 à 47 pour un cavalier ; il n'existe pas d'autre geste dans les planches.
- En bataille, `bataille.gd` (`rangs`) lit une planche plus petite envoyée par le jeu navigateur en base64, pas `art_militaire/`, et fait défiler les phases 1 à 4 quand `p[8]` vaut 2 (au contact) ou 3 (en mouvement) : la mêlée montre donc la marche. Un tir ou une déroute ne changent pas la pose.
- `champ07.gd` (tableau des Deux-Ponts) redéfinit `pose` et `dessiner`.
- Les ordres de feu existent déjà : feu roulant, salve, feu retenu (`bataille.gd`, table des ordres).

## Résultat attendu

Cette retouche porte sur la revue et le tableau des Deux-Ponts. La bataille montrera ces gestes à son portage dans la simulation (retouche 4) ; ne pas modifier `bataille.gd` ici.

Une seconde planche de gestes par type de troupe, à la même taille de case, avec ces séquences (4 à 8 phases chacune) :

| Troupe | Gestes |
|---|---|
| Mousquetaire | charger (bourrer, amorcer), poser le mousquet sur la fourquine et souffler la mèche, tirer avec recul, faire retraite derrière le rang |
| Piquier | pique haute au repos, pique basse en avançant (« charger la pique »), pique calée au pied contre la cavalerie |
| Cuirassier | pistolet tendu (caracole), épée haute en charge |
| Chevau-léger | arquebuse tirée de la selle, charge |
| Cadres | officier qui pointe l'épée ou la pertuisane, tambour qui bat, enseigne qui déploie son drapeau |
| Tous | touché et tombé (2 phases), fuite en regardant derrière soi |

- Les gestes du mousquetaire et du piquier suivent les planches de Jacob de Gheyn, *Wapenhandelinghe van Roers, Musquetten ende Spiessen* (1607), qui décomposent le maniement en postures numérotées : en choisir quatre à huit par séquence et donner les numéros dans la PR. Pour la cavalerie : Wallhausen, *Kriegskunst zu Pferd* (1616).
- Une fonction unique choisit le geste à partir d'un **état lu** (marche, repos, recharge, tir, mêlée, déroute) et du temps de jeu, avec le petit décalage individuel déjà utilisé (`decalages`). Dans la revue, **un seul bouton** fait défiler les gestes (la barre a déjà seize boutons).
- En pause, les gestes s'arrêtent ; à vitesse rapide, ils ne s'emballent pas (cadence plafonnée).

## Fichiers

- À toucher : `jeu/outils/figurines04.cjs`, nouvelles planches `jeu/art_militaire/<préfixe>-gestes-*.png`, `regiment04.gd` (`pose`, `dessiner`, `action`, `interface_revue`), `champ07.gd` (`pose`, `dessiner_lot`).
- À ne pas toucher : `bataille.gd`, `armees.gd` ; règles de tir, de moral et de mêlée ; l'affichage ne décide jamais qu'une troupe tire, il le lit. Si l'état lu ne dit pas « recharge » ou « tir », le noter dans la PR pour la session d'intégration au lieu de l'ajouter soi-même. `project.godot`, scène principale.

## Contraintes

Rendu Compatibility. Même taille de case et même ancrage au sol que la planche de marche, pour qu'un changement de geste ne fasse pas sauter la figurine. Chaque planche sous 1 Mo. Lisible à l'échelle 2 : un mousquetaire qui épaule et un piquier pique basse doivent se distinguer à 60 px. Style : `STUDIO/DIRECTION-ARTISTIQUE.md`. Au plus loin, rien ne change. Coût : pas plus de 10 % de temps d'image en plus à 6 000 figurines.

## Vérifier

- Tests rapides verts, plus un test sans écran qui vérifie que la fonction de choix du geste rend la bonne séquence pour chaque état et reste dans les bornes de la planche.
- Revue : une capture par geste à l'échelle 4 (planche contact), et une capture à l'échelle 2 d'une compagnie de mousquetaires en recharge à côté de piquiers pique basse.
- Trois images successives d'une salve, pour juger l'enchaînement.

## Branche

`codex/nouveaux-gestes`, PR en brouillon vers main, après la retouche 1 (netteté) et avant la retouche 3 (uniformes) : les gestes sont dessinés une fois sur la France, puis les habillages par nation reprennent le même outil pour toutes les planches.
