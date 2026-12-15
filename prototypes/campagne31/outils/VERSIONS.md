# Déployer deux éditions hors ligne dans un bac d’essai

L’outil de développement `versions.py` travaille sur des dossiers déjà décompressés.
Il n’installe rien dans Windows. Il ne modifie ni les sources, ni le jeu installé,
ni le canal de mise à jour. Le lanceur du bac utilise ses propres dossiers de
profil. Il ne recherche aucune partie sur l’ordinateur.

## Contrôler une mise à jour avec retour

Depuis la racine du dépôt, sur Windows avec Python 3.11 ou plus récent, indiquer
les deux dossiers de confiance qui contiennent chacun `Jouer.cmd` et
`empreintes.json`. Le dernier chemin doit désigner un bac neuf sous
`.verification`. Prévoir l’espace de deux copies du jeu.

```powershell
$outils = "prototypes/campagne31/outils"
$ancienne = "../BNW-V31-Godot"
$nouvelle = "../BNW-V40-Godot"
$bac = "../.verification/retour-40"
python -B "$outils/valider-versions.py" --ancienne $ancienne --nouvelle $nouvelle --bac $bac
```

Le contrôle active la V31, puis la V40, puis à nouveau la V31. Chaque fois,
il demande au lanceur sa cible sans ouvrir de fenêtre. Il vérifie aussi qu’une
empreinte inattendue ou un fichier altéré dans le bac empêche la bascule.
Les profils et les copies de parties sont comparés avant et après chaque
changement. Le compte rendu se trouve dans `validation.json` dans le bac.

Pour vérifier en plus les trois ouvertures avec les scénarios de contrôle
intégrés aux éditions portables, ajouter `--essai-jeu` à la commande, dans
un nouveau bac. Les jeux s’exécutent hors écran avec le son désactivé. Les
captures et journaux sont déposés sous `essai-1`, `essai-2` et `essai-3`.

## Contrôler chaque étape séparément

```powershell
$bac = "../.verification/manuel-40"
python -B "$outils/versions.py" verifier --source $nouvelle
python -B "$outils/versions.py" installer --bac $bac --source $ancienne --version v31
python -B "$outils/versions.py" installer --bac $bac --source $nouvelle --version v40
python -B "$outils/versions.py" retour --bac $bac
python -B "$outils/versions.py" historique --bac $bac
```

Le programme contrôle les SHA-256 avant et après copie, puis remplace
`Jouer.cmd` en une opération. Le fichier désigne une entrée du journal. En
cas d’interruption avant le remplacement, le lanceur antérieur reste actif.
Le retour vérifie la copie précédente avant de la réactiver. Chaque dossier
d’édition reste en place, y compris son propre répertoire `Archives`.
Les sauvegardes sous `profils` restent dans les dossiers choisis par chaque
édition. Ce contrôle constate leur conservation sans convertir les formats.

Les empreintes vérifient la cohérence des fichiers avec le manifeste.
Leur présence ne garantit pas la provenance d’un paquet. Si une empreinte
de confiance du fichier `empreintes.json` est disponible séparément, la
fournir avec `--empreinte` lors de la vérification ou du déploiement.
