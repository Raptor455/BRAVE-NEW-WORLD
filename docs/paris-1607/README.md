# V30.2 · Zoom et reprise de la carte

**France, campagne de 1607, 1ᵉʳ mars, au printemps.** Les deux versions partent de la même capitale avec la même graine. La molette vise Paris. La carte garde le nord en haut.

## Essayer la mise à jour

1. Dans l’application Windows, utiliser F10 et redémarrer après le téléchargement.
2. En pause, partir de la vue de la France, faire défiler jusqu’aux quartiers de Paris puis revenir à la vue européenne.
3. Relancer le temps à vitesse normale, s’approcher à nouveau de Paris et sélectionner la ville.
4. Si les menus répondent et que la carte paraît bloquée, choisir **Partie → Relancer la carte**. La commande conserve le cadrage et ne recharge aucune sauvegarde. Elle revient à la projection Canvas pour la session.

## Ce qui change

Les plus petites villes utilisent une silhouette commune par taille et palette. Quand la caméra se stabilise, les plans détaillés des villes d’Europe occidentale se construisent par étapes sur des surfaces séparées. Les détails se précisent sans changer le rayon au sol. L’aperçu peut rester visible brièvement en arrivant.

Le dessin des routes se limite aux tronçons qui peuvent toucher la tuile. Chaque tuile conserve ses propres ornières. Le calcul des côtes vérifie la courbe elle-même lorsque son rectangle est ambigu, ce qui évite de calculer la houle et les reflets marins dans les terres autour de Paris. Les tracés de navigation et les distances de marche sont inchangés.

Une erreur de rendu ne coupe plus la programmation de l’image suivante. Le jeu solo se met en pause et tente une relance. Deux erreurs rapprochées activent une vue de secours réduite au terrain déjà disponible, aux villes et aux contacts identifiés. Cette vue temporaire omet des informations. Revenir au rendu complet avant de donner de nouveaux ordres. Le correctif ne permet pas de récupérer une application dont le processus ou le pilote ne répond plus.

## Captures réelles du contrôle à distance

Même fenêtre de 1 920 × 1 080 et même cadrage. La capture au zoom maximal intervient après 5,6 secondes de repos supplémentaire. Pour la Seine, le délai est de 1,4 seconde. Des différences de netteté peuvent venir du nombre de tuiles prêtes. Le temps a brièvement avancé entre les deux cadrages.

| V30.1 | V30.2 |
| --- | --- |
| ![Paris, zoom 120 avant](V302-ParisAvant.jpg) | ![Paris, zoom 120 après](V302-ParisApres.jpg) |
| ![Seine, zoom 55 avant](V302-SeineAvant.jpg) | ![Seine, zoom 55 après](V302-SeineApres.jpg) |

![Menu Partie en mode de secours après deux erreurs volontaires dans le test](V302-MenuApres.jpg)

## Mesures sur le même hôte

[Comparaison automatisée](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/49268268715) entre la version stable 233.0.26 et le correctif. Les durées en millisecondes mesurent l’intervalle entre deux rappels d’animation, y compris les douze premières images à l’arrivée. Le 95ᵉ centile résume les intervalles les plus longs sans se limiter au maximum. Une seule série par version sur Chromium en environnement isolé. L’affichage dans une fenêtre Windows peut varier.

| Parcours | 95ᵉ V30.1 | 95ᵉ V30.2 | Pic V30.1 | Pic V30.2 |
| --- | ---: | ---: | ---: | ---: |
| Premier zoom sur Paris en pause | 221 | 100 | 835 | 276 |
| Retour à la vue européenne en pause | 101 | 100 | 220 | 124 |
| Approche à vitesse normale | 168 | 197 | 196 | 248 |
| Paris au zoom maximal à vitesse normale | 252 | 230 | 293 | 234 |
| Dézoom vers la France en pause | 63 | 55 | 97 | 87 |
| Retour vers la Seine en pause | 57 | 44 | 357 | 70 |

Le premier zoom progresse le plus. Sur ce serveur, le pic de l’approche intermédiaire en marche augmente de 196 à 248 ms. Le contrôle des paysages de cette comparaison a aussi signalé que les images ponctuelles des villes devaient rester synchrones. La révision suivante conserve cette obligation et réserve le dessin progressif à la carte animée.

## Contrôle du blocage

Le test de régression se lance avec `node outils/controle/controle.js seul=paris` dans l’environnement de contrôle du dépôt. Il vérifie le pivot sous le pointeur, la reprise du temps, la sélection de Paris et le contenu de la sauvegarde. Une exception est déclenchée volontairement dans le navigateur de test. Sur la V30.1, une seule tentative passe en douze rappels et le menu s’ouvre toujours. Le correctif poursuit les douze rappels, passe en mode de secours après la deuxième erreur, puis revient à la carte normale par le bouton du menu. Cette panne reproduit le symptôme. La cause précise du blocage d’origine reste inconnue.

Ces changements concernent le dessin de la campagne. Une vue politique plus lisible à grande distance reste une proposition.
