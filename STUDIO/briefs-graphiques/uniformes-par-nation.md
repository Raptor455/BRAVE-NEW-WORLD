# Retouche 3 · Uniformes par nation

**But pour le joueur.** Il reconnaît d'un regard à qui appartient une troupe, de loin par la couleur du carré et de l'enseigne, de près par l'écharpe, le panache et la coupe de l'habit, sans jamais confondre deux nations en guerre.

## État actuel

- `regiment04.gd` connaît quatre habillages : `PAYS` (France, Espagne, Angleterre, Saint-Empire), `PREFIXES` (`""`, `esp-`, `ang-`, `emp-`), `LIVREES` (bleu `2c52aa`, jaune `d6aa28`, rouge `c43034`, ivoire `eee4c9`). `habiller` charge les cinq planches du pays ; `fanion` et `enseigne` dessinent le drapeau de compagnie.
- `outils/figurines04.cjs` produit les planches en teignant tout l'habit de la couleur de la faction ; seule l'écharpe de l'officier à cheval change (or, rouge, blanc, noir).
- Les quatre pays ont donc la même silhouette et le même équipement, en quatre couleurs. Les Provinces-Unies, le Portugal, la Suède, le Danemark et la Savoie, présents dans le scénario 1607, n'ont pas d'habillage.
- Sur la carte, la couleur d'une troupe vient de la puissance (`armees.gd`). En bataille, `bataille.gd` (`formations`, `carre`) teinte les carrés par **camp** (bleu pour le joueur, rouge pour l'adversaire), pas par puissance. Ces deux écrans lisent des planches envoyées par le jeu navigateur, pas `art_militaire/`. `champ07.gd` (tableau des Deux-Ponts) charge les planches françaises et anglaises. Le joueur peut choisir ses propres teintes dans l'atelier (`armees.gd` : `atelier_vue`, `NUANCIER`).

## Ce que dit l'histoire

En 1607 il n'existe pas d'uniforme national. Le soldat porte un habit civil de drap (bruns, gris, chamois, rouges, verts), une cuirasse ou un buffle, et se fait reconnaître par des **signes de campagne** : écharpe, panache, croix cousue, et surtout l'enseigne de la compagnie. Seules quelques gardes et quelques compagnies habillées par leur capitaine portent une livrée.

Tableau **validé par Baptiste le 17 décembre 2026** (habit d'époque, signes de campagne, couleur de jeu gardée de loin). Tout écart trouvé dans les sources lui est signalé avant d'être dessiné :

| Puissance | Signe de campagne | Enseigne | Silhouette propre |
|---|---|---|---|
| France | écharpe blanche, panache blanc | croix blanche, quartiers à la couleur du régiment | chapeau à large bord, casaque |
| Espagne | écharpe rouge, croix de Bourgogne rouge cousue | croix de Bourgogne rouge sur fond clair | morion ou cabasset, fraise, trousses bouffantes |
| Portugal (union ibérique) | écharpe rouge | armes de Portugal sur fond blanc | comme l'Espagne, teintes plus sombres |
| Angleterre | croix rouge de saint Georges | croix de saint Georges au canton, champ à la couleur du capitaine | cabasset, casaque, pourpoint clair |
| Provinces-Unies | écharpe orange, panache orange | bandes orange, blanc, bleu | chapeau haut, corselet noirci, tenue sobre |
| Saint-Empire | écharpe rouge | aigle noire sur fond or | chapeau à plumes, chausses à crevés des vieux lansquenets pour quelques cadres |
| Suède | écharpe bleue | croix jaune sur bleu | habit de drap gris ou bleu, bonnet fourré l'hiver |
| Danemark | écharpe rouge et or | croix blanche sur rouge | proche de l'Empire |
| Savoie | écharpe bleue | croix blanche sur rouge | proche de la France |

Cette retouche porte sur la revue et le tableau des Deux-Ponts ; la bataille recevra les habillages à son portage dans la simulation.

L'Espagne, le Portugal, l'Empire et le Danemark partagent le rouge : c'est historique, et c'est pourquoi la **couleur de jeu** (carré vu de loin, bord d'enseigne) reste celle de la puissance dans le jeu, tandis que l'habit redevient d'époque. Les écharpes d'Angleterre, de Suède, de Danemark et de Savoie sont les moins bien attestées pour 1607 : les vérifier et le dire dans la PR.

Sources à consulter et à citer dans la PR (domaine public pour les trois premières) :
- Jacob de Gheyn, *Wapenhandelinghe van Roers, Musquetten ende Spiessen*, La Haye, 1607 : équipement du piquier, de l'arquebusier et du mousquetaire, planche par planche.
- Johann Jacobi von Wallhausen, *Kriegskunst zu Fuß* (1615) et *Kriegskunst zu Pferd* (1616) : cuirassiers, arquebusiers à cheval.
- Jacques Callot, *Les Misères et les Malheurs de la guerre* (1633) ; tableaux de Sebastiaen Vrancx et de Pieter Snayers pour les teintes.
- Keith Roberts, *Pike and Shot Tactics 1590–1660*, Osprey, 2010 ; Bouko de Groot, *Dutch Armies of the 80 Years' War*, Osprey, 2017 ; Vladimir Brnardic, *Imperial Armies of the Thirty Years' War*, Osprey, 2009–2010.
Vérifier chaque référence avant de la citer ; ne recopier aucune image sous droits.

## Résultat attendu

1. Habit d'époque varié dans une même compagnie (trois ou quatre teintes de drap tirées au hasard avec graine, comme `tons` aujourd'hui), signe de campagne commun bien visible à l'échelle 2 : écharpe en travers du buste et panache.
2. Une différence de silhouette par puissance (coiffure surtout), lisible à l'échelle 4.
3. Enseigne de compagnie conforme au tableau, lisible à l'échelle 1.
4. Les cinq puissances manquantes ont leur habillage. Le Saint-Empire reste neutre dans le scénario.
5. La couleur de jeu vue de loin ne change pas, et l'enseigne personnalisée du joueur passe toujours avant le pavillon national.

## Fichiers

- À toucher : `jeu/outils/figurines04.cjs`, `jeu/art_militaire/<préfixe>-*.png`, `regiment04.gd` (`PAYS`, `PREFIXES`, `LIVREES`, `habiller`, `fanion`, `enseigne`, `interface_revue`), `champ07.gd` (`charger`). Dans la revue, remplacer les quatre boutons de nation par **un seul bouton** qui fait défiler les puissances : neuf boutons ne tiennent pas dans la barre et Baptiste veut peu de boutons. Si la liste des habillages devient une donnée, la mettre en JSON dans le dossier des données 1607 prévu par l'architecture (`jeu/donnees/1607/`), en vérifiant qu'il est bien suivi par Git.
- À ne pas toucher : couleurs des puissances dans les données, atelier des tenues du joueur (`armees.gd`), simulation, `project.godot`, scène principale.

## Contraintes

Neuf habillages de cinq planches font 45 images, et autant de planches de gestes avec la retouche 2 (nouveaux gestes) : chacune sous 1 Mo, et le total visé sous 25 Mo (réduire les planches de cavalerie, charger un habillage à la demande comme le fait déjà `habiller`). Rendu Compatibility. Style : `STUDIO/DIRECTION-ARTISTIQUE.md`. Petits carrés inchangés. Rigueur historique sans jugement : pas de signe inventé sans le dire.

## Vérifier

- Tests rapides verts.
- Revue de 1 000 hommes, une capture par puissance aux échelles 1, 2 et 4, même cadrage, et une planche de comparaison des neuf enseignes.
- Tableau des Deux-Ponts (aujourd’hui France contre Angleterre) en vue d’ensemble, et deux compagnies espagnole et hollandaise côte à côte dans la revue : les camps se distinguent sans ambiguïté.
- Dans la PR : le tableau final des signes, avec la source de chaque ligne.

## Branche

`codex/uniformes-par-nation`, PR en brouillon vers main, après la fusion des retouches 1 (netteté) et 2 (gestes).
