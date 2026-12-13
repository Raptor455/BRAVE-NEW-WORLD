# Le code du jeu, bloc par bloc

`index.html` (la campagne) et `bataille.html` sont découpés ici en un fichier par bloc,
à chaque repère `/* ===== NOM ===== */` du code :

- `src/campagne/` : 132 blocs de index.html (décembre 2026)
- `src/bataille/` : 36 blocs de bataille.html
- `ordre.txt` dans chaque dossier : l'ordre exact d'assemblage

Les pages à la racine restent celles que le site et l'appli publient. `src/` en est
l'exact reflet : `python3 outils/assembler.py --verifier` le contrôle à chaque envoi.

## Modifier un module

1. Partir de la dernière version de `main`.
2. Modifier le bloc concerné dans `src/…/NNN-nom.part` (ou ajouter un fichier et
   l'inscrire à sa place dans `ordre.txt`).
3. `python3 outils/assembler.py` : refait index.html et bataille.html.
4. `python3 outils/assembler.py --verifier`, puis les contrôles ci-dessous.
5. Envoyer les blocs et les pages ensemble, sur une branche, en pull request brouillon vers `main`
   (voir `AGENTS.md`). Ne pas modifier `VERSION.txt` sans accord.

Plus besoin de rejouer les patch.py des différents modules dans un ordre précis : chaque
bloc est déjà à sa place dans la dernière version.

## Quand une page arrive d'ailleurs (zip, ancien patch.py)

`python3 outils/decouper.py` refait `src/` à partir des pages de la racine. C'est l'inverse
exact d'assembler.py : les deux sens donnent le même résultat à l'octet près.

`naval.html` n'est pas découpé : c'est une page à part, plus petite, sans chaîne de patchs.

## Contrôler

Tout ce qui suit est rejoué à chaque pull request par `.github/workflows/controle.yml`.

Sans navigateur, quelques secondes chacun :

- `node outils/controle/communautes.js` : communautés (fondation, croissance, fort, refuge, sérialisation).
- `node outils/controle/atlantique.js` : règles de la Compagnie de l'Atlantique (bloc 153).
- `node outils/controle/juridictions.js` : juridictions de 1607 (bloc 150).
- `node outils/controle/exploration.js` : voile d'exploration et migration des anciennes sauvegardes.
- `node outils/controle/atelier1607.js` et `couleurs1607.js` : modèles de régiments et couleurs des puissances.
- `node --test outils/controle/maj.test.js outils/controle/diagnostic.test.js` : lanceur Windows.

Dans un navigateur (Node 22, Playwright 1.63.0, Chromium, `NODE_PATH=outils/controle/node_modules` ;
hors ligne, `CONTROLE_LIB=<dossier>` comme l'explique l'en-tête de `controle.js`) :

- `node outils/controle/controle.js` : le passage complet. `seul=<étape>` n'en joue qu'une
  (peuples, an, bataille, guide, deux, trois, puissances, joueur, naval, monde, 1607, lieux, commerce, nations, colonie).
- `node outils/controle/controle.js seul=milan` et `seul=atlantique` : essais en jeu, hors du passage complet.
- `node outils/controle/deux-monde.js` : partie à deux sur la carte du monde en 1607 (hôte France, invité Angleterre,
  20 jours synchronisés, ordre de l'invité reçu par l'hôte).
- `node outils/controle/atlantique-reprise.js` : un convoi sauvegardé en mer puis repris, page rechargée (3 minutes).

Pour brancher un nouveau test dans la CI, ajouter son nom à la liste `TESTS` de l'étape voulue de `controle.yml`.

À la demande seulement, hors CI : `seul=projection` (WebGL 2, mesure de rendu), `seul=plaine` et
`seul=godot` (prototype Godot, binaire dans `GODOT`), `outils/controle/windows.js` (joué par
`.github/workflows/essai-windows.yml` sur une machine Windows jetable).

## Mesurer

- `node outils/mesure/equilibre-1607.js [puissance=fra] [années=4]` : scénario 1607 où le joueur ne fait rien,
  relevé par trimestre et par puissance (or, villes, armées, hommes, flottes, villages, forts). La CI en joue
  un an à chaque passage, sans jamais bloquer : le relevé est dans le résumé du passage.

- `node outils/banc/essai-ps.js` et `essai-suites.js` : essais chiffrés des batailles Pike & Shot et de leurs suites
  en campagne. Rejoués par la CI avec la mesure, sans bloquer.
- `node outils/banc/banc.js` : batailles types jouées en accéléré, comparées à la résolution automatique.
- `node outils/mesure/pression.js [jours]` : une campagne de Carthage où le joueur ne fait rien,
  relevée mois par mois (or, villes perdues, sièges, armées romaines). `MESURE_AUTO=1` fait jouer
  Carthage par l'IA, pour comparer avec un joueur actif. Critère de l'étape 4 du plan de reprise :
  le joueur passif perd des villes dans l'année et son or reste sous 1 000.
- `outils/mesure/partie.js` lance une partie de test réutilisable dans d'autres mesures.
