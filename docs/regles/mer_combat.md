# Combat naval de campagne

Porté des blocs 064 (naval vivant) et 066 (amiraux, expérience) de l'ancien jeu.
Règles pures : `jeu/simulation/mer_combat_regles.gd`. Références : `node outils/regles/mer_combat.cjs`
→ `jeu/tests/references/mer_combat.json` (260 cas), test `jeu/tests/test_mer_combat.gd`.

## Force d'une flotte

Vaisseau 7, galion 5, frégate 3, sloop 1,6, flûte 0,4. Les troupes à bord ajoutent 1,2 par régiment,
sans dépasser 1,5 par navire de guerre. Le tout est multiplié par l'expérience des équipages :
0,85 + 0,3 × xp / 100 (xp de 0 à 100, +12 au vainqueur et +6 au vaincu après chaque bataille).
Une bande de pirates vaut 2,42 par navire.

## Manœuvres

- **Canonner** (bordées) : 1 + 0,25 × part des vaisseaux et frégates − 0,05 × part des galions et sloops.
- **Aborder** : 1 + 0,2 × part des galions et sloops, + 0,15 avec des troupes à bord.
- **Combat prudent** : 0,85, et les pertes des deux côtés sont multipliées par 0,55.
- Un amiral audacieux ajoute 15 % aux bordées et à l'abordage. Les pirates abordent (1,15).
- L'ordinateur canonne si ses vaisseaux et frégates sont au moins aussi nombreux que ses galions et sloops.

## Issue

Chaque camp tire sa force × manœuvre × (0,8 + 0,4 × tirage). Celui qui a la plus grosse part gagne ;
m = écart à 50 %. Le vaincu perd min(0,85 ; 0,22 + 1,5 m) de ses navires, le vainqueur
max(0,03 ; (0,3 − 0,8 m) × 0,8). Un amiral prudent réduit ses pertes d'un quart.
Une part des navires perdus par le vaincu passe au vainqueur (abordage 50 %, bordées 15 %, prudence 20 %) ;
10 % des pertes du vainqueur passent au vaincu. Le reste coule.
Les pertes suivent la règle de la mer sans biais d'arrondi (`mer_regles.gd`, `pertes`), pas le `sink` de l'ancien jeu ;
de même pour une bande de pirates (l'ancien jeu arrondissait puis ajoutait un navire au tirage : 3,5 donnait 4 ou 5, Godot donne 3 ou 4). Écart voulu.

## Se dérober

Chance = 0,35 + (allure du fuyard − allure du poursuivant) / 40, + 0,2 dans une tempête, entre 0,05 et 0,85 ;
puis manœuvrier +0,15, audacieux −0,1, prudent +0,08, vigie +0,25, poursuivant manœuvrier −0,08 ; entre 0,05 et 0,92.
Allure de combat : le navire le plus lent (km/j), × 0,75 en cabotage, × 0,8 × 0,85 l'hiver, × 0,93 l'automne,
× 1,1 pour un manœuvrier, × 0,6 dans une tempête (× 0,85 pour un navigateur). Pirates : 108 km/j (× 0,8 l'hiver).
Le vent tiré au hasard du bloc 066 est écarté : la mer de Godot a les vents du mois.

## Qui cherche le combat

Une flotte qui en poursuit une autre l'attaque toujours. Sinon, une flotte chargée de troupes ou qui a moins de
3 navires de guerre l'évite. Celle d'un joueur n'attaque que si elle a une mission (patrouille, escorte, course,
chasse aux pirates pour les pirates). Celle de l'ordinateur attaque si elle a au moins 0,9 de la force adverse.
Les pirates attaquent leur proie, ou une flotte qui a moins de 0,7 de leur force, sauf quand ils fuient.

## Butin sur les pirates

Le vainqueur prend 60 % du butin des cales et 3 or par navire pris. Une bande réduite à moins de 3 navires
est anéantie : tout son butin et 25 or de plus. Des pirates vainqueurs ajoutent à leurs cales 4 or par navire pris plus 10, et 6 par flûte et 3 par navire lourd pris.
Un amiral corsaire touche 50 % d'or de plus.
