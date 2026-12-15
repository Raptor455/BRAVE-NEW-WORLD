# Publication de Brave New World

Le canal est choisi avant la construction. Le lanceur embarqué et le manifeste public doivent porter le même canal. Une préversion ne doit jamais devenir la mise à jour automatique des joueurs.

## Choisir le parcours

| Départ | Conditions | Résultat attendu |
|---|---|---|
| Pull request | Contrôle du jeu pour chaque PR, essais Windows selon les fichiers concernés | Aucune publication. Le candidat Windows porte `essai` et reste un artefact Actions pendant sept jours. |
| Push sur `main` | Contrôle réussi sur le dépôt d’origine, titre du commit commençant exactement par `[F10] `, espace compris | Canal `stable`, publication marquée dernière version, contrôle des téléchargements. |
| Autre push sur `main` déclenchant le contrôle | Même validation, titre sans le préfixe | Canal `developpement`, préversion GitHub avec `--prerelease --latest=false`. |
| Actions → Installeur Windows → Run workflow | Sélectionner `main`. Le titre du commit ne décide pas du canal. | Case **stable** décochée par défaut pour le développement. La cocher explicitement pour une stable. |

Le titre pris en compte est celui du commit effectivement présent sur `main`, qui peut différer du titre de la PR. Le contrôle automatique des push inclut désormais `prototypes/campagne31/**`. Une modification limitée à la documentation du studio ne déclenche pas de fabrication. Le déclenchement manuel de l’installeur demeure indépendant du résultat d’un autre workflow. Avant une stable manuelle, vérifier le contrôle du même SHA.

Les préversions restent visibles dans les Releases. Le canal de développement reprend le programme d’installation et le profil Windows communs. Pour essayer une préversion, utiliser une machine jetable ou un profil de test isolé. Le [lanceur](../installeur/main.js) ne cherche de mises à jour en ligne que pour les canaux `stable` et `portable`. Il n’existe pas de flux automatique de préversions. Pour retrouver la stable après un essai, réinstaller sa distribution dans cet environnement.

## Ce qui reste obligatoire

- Le [contrôle](../.github/workflows/controle.yml) exige les six lots, même si un autre échoue. Les mesures économiques et les essais chiffrés restent indicatifs. Les vérifications de concordance des pages et la reconstruction des sources demeurent indépendantes.
- L’[essai Windows](../.github/workflows/essai-windows.yml) construit une fois le candidat de la PR puis le distribue à deux machines propres. Chaque machine compare les empreintes SHA-256 de l’EXE et de `latest.yml` avant l’installation, puis celle de l’ASAR installé à celle du candidat décompressé. Le parcours de reprise conserve la vérification de l’ancien installateur, la coupure de transfert et le retour à la sauvegarde. Le second démarrage de chaque parcours vérifie la persistance. Relancer tout le workflow si son artefact a expiré.
- L’[installeur de publication](../.github/workflows/installeur.yml) reconstruit depuis le SHA contrôlé. Il ne récupère aucun exécutable des PR. Il vérifie la tête de `main`, l’ordre des versions, le canal, l’EXE, son SHA-512, la blockmap, le manifeste et le lot Godot avant envoi. Les deux canaux partagent la numérotation historique des tags. Après une stable, le contrôle relit `releases/latest`, compare les cinq fichiers téléchargés et contrôle les empreintes GitHub du manifeste et du lot.
- Le numéro de campagne Godot dans [paquet-godot.py](../installeur/paquet-godot.py) évolue séparément du numéro de l’installateur. Une nouvelle construction du lanceur ne suffit pas à faire progresser la version de campagne reçue par F10.

## Cache et coût des essais

Les sept tâches Linux utilisent la même préparation grâce aux [ancres YAML prises en charge par Actions](https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations#yaml-anchors-and-aliases). Elles restaurent les téléchargements npm et le Chromium sans interface, avec une clé par système, architecture, version majeure de Node et version de Playwright. Seul le lot navigateur sur push de `main` remplit cette clé. Une absence de cache relance les installations ordinaires. L’installation des dépendances système reste systématique. Si un test exige le navigateur complet, revoir `--only-shell` et changer la clé.

Sur Windows, le cache npm repose sur `installeur/package-lock.json`. La campagne distribuée reçoit un navigateur neuf dans le dossier temporaire de fabrication. Les moteurs et licences continuent à être téléchargés et vérifiés. Les profils, `node_modules`, installateurs et lots du jeu restent en dehors de ces caches. Respecter les [restrictions de cache GitHub](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache), y compris le mode lecture seule possible sur `workflow_run`.

**Mesure à faire sur Actions.** Comparer sur deux passages les durées d’installation, de restauration et de transfert du candidat. [Playwright indique](https://playwright.dev/docs/ci#caching-browsers) que restaurer les navigateurs peut coûter autant que les télécharger. Le premier passage à froid peut entraîner plusieurs téléchargements parallèles. La construction Windows unique réduit le nombre de fabrications, avec deux téléchargements d’artefact supplémentaires. Aucun gain de durée n’est garanti sans mesures sur les runners.
