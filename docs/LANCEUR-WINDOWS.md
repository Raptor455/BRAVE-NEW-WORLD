# Brave New World · Lanceur Windows V41.1

## Ouvrir la campagne Godot

Le lanceur propose uniquement la France du 1er mars 1607. **Jouer en solo**
ouvre la campagne en pause à Paris. **À deux** lance deux fenêtres sur ce PC.
Chaque joueur commande son général. L’hôte contrôle le temps. Quitter Godot
ramène à l’accueil. Une installation ne démarre aucune partie.

- **Édition portable** — conserver le dossier complet, y compris `resources`.
  Ouvrir `Brave New World.exe`. Le bouton **Ajouter au bureau** crée un
  raccourci vers cette copie sans écraser un autre lien du même nom. Si l’ancien
  raccourci ciblait déjà ce fichier, il peut être conservé.
- **Installation Windows** — l’installateur contient la campagne et ses moteurs.
  Le raccourci créé par l’installateur suit le répertoire choisi.
- **Sans connexion** — la copie fournie et la dernière version activée restent
  utilisables. La première ouverture vérifie plusieurs milliers de fichiers.

Le jeu Classique a été retiré de l’interface et des fichiers jouables du lanceur.
Les ressources partagées comprennent l’illustration du port et les polices.
Godot V40 s’appuie encore sur une copie interne de la simulation du monde
dans Chromium sans fenêtre. Ne pas supprimer les fichiers du moteur.
Voir le [périmètre jouable de la campagne](../prototypes/campagne31/BILAN-V40.md).

## Parties et archives

Le profil Godot de la V40 reste utilisé. En solo, **F5** remplace le point de
sauvegarde et **F9** le recharge. Les exports du lanceur se trouvent dans
`Archives Godot` sous le profil Windows de Brave New World. Les exports d’une
ancienne édition autonome restent dans son dossier `Archives`.

Pour importer une partie compatible, ouvrir **Sauvegardes et installation**,
puis **Ouvrir les archives Godot**. Y déposer une copie de confiance nommée
`Importer.json`. Utiliser **F2** en solo. L’import est limité à la France de
1607, hors bataille et avant la fin de partie. Le lanceur ne supprime et ne
convertit pas les anciennes parties du profil Classique. Revenir à une version
antérieure du jeu ne convertit pas les parties non plus.

## Fonctionnement de F10

Au démarrage et avec **F10**, le lanceur cherche une édition Godot plus
récente dans la dernière publication stable du dépôt. Une mise à jour de la
campagne vérifie les empreintes avant de l’activer. Un nouveau moteur natif
ou une modification du programme du lanceur nécessitent une nouvelle
livraison du programme. Un ancien lanceur à deux jeux ne reçoit donc pas
l’interface V41.1 par F10.

1. Les versions de la campagne sont comparées numériquement, indépendamment
   du numéro de l’installeur. Une préversion, deux paquets concurrents ou
   un lot plus ancien ne sont jamais installés automatiquement.
2. Le lanceur télécharge le ZIP complet sur demande ou à la détection
   d’une mise à jour. Il vérifie la taille et le SHA-256 publié par GitHub,
   puis utilise `tar.exe` de Windows pour l’extraction dans un dossier privé.
   Compter environ 1,5 Go libres pour le transfert de la campagne actuelle.
3. L’empreinte du manifeste figure dans le nom de l’archive. Le lanceur
   vérifie le manifeste, les fichiers et les deux exécutables de référence.
   La confiance repose sur la publication du dépôt GitHub et HTTPS. Il n’y
   a pas de signature indépendante. Le ZIP local historique est accepté
   uniquement avec les empreintes originales de `BNW-V40-Godot.zip`.
4. Le remplacement du fichier `godot-v1/actif.json` termine l’activation.
   Les exports et les profils sont hors des répertoires de lots. Le jeu
   fourni sert de secours si les fichiers vérifiés du profil sont invalides.
   Un transfert annulé ou refusé avant activation laisse la version courante
   intacte. Un nouveau transfert reprend depuis le début.
5. Après une mise à jour, **Sauvegardes et installation** propose un retour
   à la version précédente. Ce choix suspend les mises à jour pour ne pas
   réinstaller le lot écarté. **Reprendre les mises à jour** recherche et
   réinstalle le paquet stable. La réinstallation en ligne dépend de sa
   présence sur le canal stable.

## Distribution et vérifications

Le workflow Windows produit une campagne depuis les sources avec
`installeur/fabriquer-godot.py` dans une machine jetable. Ce script récupère
les outils de référence et leurs licences, prépare le monde hors ligne,
exécute les exports géographiques et utilise `portable.py`. Le script
`ajouter-godot.cjs` copie le lot complet après la création du lanceur et
vérifie les fichiers avant la fabrication de l’installeur.

Avancer la constante `VERSION` dans `installeur/paquet-godot.py` à chaque
nouvelle livraison de campagne. La version du contenu livré est 40.0.0.
La publication inclut `BNW-Godot-v1-<version>-<sha256-du-manifeste>.zip`
et `BNW-jeu-godot-v1.json`, qui signale le changement de format aux anciens
clients. Le ZIP contient `BNW-Godot/empreintes.json` et les fichiers du
lot. La PR ne publie rien. Les règles existantes de validation de main et
de diffusion stable continuent de s’appliquer.

```sh
python3 outils/assembler.py --verifier
node --test outils/controle/maj.test.js outils/controle/diagnostic.test.js
node outils/controle/controle.js seul=1607
```

Sur une copie Windows de test, exécuter
`"Brave New World.exe" --verifier-lanceur`. Ce mode utilise un profil temporaire
hors écran sans réseau. Il vérifie l’interface et la présence de la campagne
sans démarrer de partie. Codes de sortie 0 en cas de succès, 1 pour une erreur
et 2 si le délai est dépassé. Le workflow d’essai vérifie également la cible
du raccourci, l’absence du lanceur historique dans le paquet, l’intégrité de
l’édition installée et la conservation d’une partie témoin après mise à niveau.
