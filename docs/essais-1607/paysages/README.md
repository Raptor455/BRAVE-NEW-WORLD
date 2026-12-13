# Paysages de 1607

## Parcours de relecture

Démarrer avec l’Espagne le 1er mars 1607. Ouvrir la planche nord avec N ↑, choisir Milan et zoomer. Au centre de la ville, ouvrir la fiche illustrée et ses onglets. Sélectionner ensuite la garnison par son fanion. Les raccourcis des menus sont conservés. Sur un écran étroit, la barre de navigation revient en haut.

| Milan | Base 20cec59 | Refonte |
|---|---|---|
| ×0,58 | [Avant](avant-0.58.jpg) | [Après](apres-0.58.jpg) |
| ×1,1 | [Avant](avant-1.1.jpg) | [Après](apres-1.1.jpg) |
| ×3 | [Avant](avant-3.jpg) | [Après](apres-3.jpg) |

[Accueil](accueil.jpg) · [Milan sélectionnée](milan-ville.jpg) · [Routes et bourgs](detail.jpg) · [Naples](naples.jpg) · [Diplomatie](diplomatie.jpg) · [Atlas](atlas.jpg) · [Fenêtre de 900 × 660](compact.jpg) · [Essai de siège simulé](siege-test.jpg)

## Sources et limites

La gravure du port dans `carte/art/port-1607.jpg` est une illustration originale générée avec OpenAI pour le jeu, convertie en JPEG. Le port est imaginaire. Le dossier carte est déjà distribué par l’installeur. Les autres dessins sont produits en Canvas à partir des données du jeu. Les captures proviennent de Chromium. Les blasons du jeu sont conservés.

Les villes se dessinent à partir du niveau urbain, des constructions visibles et d’un indice de densité. Pour les villes coloniales promues, on exploite les habitants du lieu quand le relevé existe. Ailleurs, la réserve mobilisable sert d’approximation. Les panoramas sont stylisés, sans restitution monument par monument. Les quais et les voiles suggèrent l’activité portuaire. La flotte jouable conserve son propre rendu et ses commandes.

Le terrain conserve ses coordonnées et le réseau de circulation existant. Les charrettes et voyageurs sont décoratifs et suivent le temps de campagne sur les routes terrestres ouvertes. Les moulins animent une partie des bourgs. Les champs changent de teinte selon la saison locale. Les régiments restent des carrés. Les tentes, fumées et marques sur les murs représentent la progression du siège, sans nouvelle règle de dégâts. Les cartes tactiques et les règles de bataille restent hors de cette modification.

## Reproduction

Depuis la racine, avec les dépendances du contrôle du dépôt et les données de carte.

```sh
python3 outils/assembler.py --verifier
node outils/controle/controle.js seul=milan
node outils/controle/controle.js seul=paysages
node outils/controle/controle.js seul=1607
node outils/controle/deux-monde.js
VUES=paris-zoom3 node outils/mesure/vues-carte.js outils/mesure/rapport/paris
```

Le contrôle paysages utilise un profil jetable. Il injecte un siège de 24 jours sur 30 pour capturer le rendu, puis supprime cette donnée avant de rejoindre Naples. Il ne teste pas la résolution d’un siège complet.
