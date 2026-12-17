# BRAVE NEW WORLD · Campagne Godot 4

Le jeu démarre sur la nouvelle partie, `res://affichage/partie.tscn` (compagnie
en 1607). L’ancienne campagne reste lançable à part, le temps de comparer :
`godot --path jeu res://campagne.tscn`.

Ce projet est la base de migration de la campagne de 1607. Le chemin historique
`jeu` reste valable. Point de départ de la branche de travail,
`0c2ea5755bf28504698b209c8839e5ffa5fa83ac` sur main. Les scènes, les données
et le code d’affichage sont dans cette branche. Le jeu stable, son lanceur
et le canal de mise à jour restent indépendants.

## V110 · Comptes et chancellerie

La branche part de la V100 publiée (b610df1). Cette édition candidate conserve
le format des archives et le profil de sauvegarde de la V100. La simulation
et une partie des formulaires utilisent encore Chromium hors ligne.

- V101. [Audit des 41 mécaniques](PARITE-V101.md). Le tableau distingue le
  parcours observé, la couverture partielle, l’accès seul et les écarts.
- V102. Le moteur distingue dans les règlements les ventes transatlantiques,
  les droits de marché et les redevances. Une IA déficitaire réserve une
  partie de son or avant des dépenses facultatives. Aucun versement artificiel.
- V103. Les sources de visibilité restent dans les coordonnées de la carte,
  avec une transformation commune lors des changements de caméra.
- V104. La publication du point F5 passe par un fichier temporaire. F2 donne
  accès au secours et F9 tente la récupération si le point est invalide.
- V105. Les parcours économiques accélérés suivent les cinq couronnes dans
  le même monde. Consigner la graine, les variantes et la période de chaque
  mesure. Une trajectoire ne suffit pas à établir la difficulté du jeu.
- V106 à V108. Relief hachuré, fonds marins, places et chantiers, pavillons et
  tenues aux couleurs du pays. Le nord et les distances restent inchangés.
- V109. Le Conseil affiche les conditions de la cour, le don demandé et la
  durée avant signature. Sélection possible de 6, 12, 24 ou 60 mois.
- V110. Le livre de campagne ouvre la Chambre des comptes. Les trois
  propositions utilisent la même projection de clôture que le Conseil. Le
  passage entre hypothèses dans Godot conserve l’édit en vigueur. Seule la
  signature modifie le taux. L’ordre public évolue ensuite progressivement.

### Contrôles de la V110

Utiliser un profil isolé, BNW_PROFIL_ISOLE=oui, des chemins APPDATA,
LOCALAPPDATA, BNW_MESURES et BNW_ARCHIVES_TEST privés et la carte hors ligne.
Dans outils, valider-comptes110.cjs vérifie les cinq pays, le rejet des
commandes périmées et le taux archivé. essai_comptes110.gd exerce l’aide, le
tri, la comparaison, la signature et le retour sur la carte. Les scripts
essai_reprise104.gd et essai_cours109.gd couvrent le secours et les traités.
Les mesures comparatives doivent isoler les changements de caméra des
simulations accélérées concurrentes.

## Repère historique V100 · Les deux rives de l’Atlantique

Cette branche réunit les étapes V64 à V100 en une édition candidate Windows.
La V63 sur main sert de référence. Les instructions de jeu sont dans JOUER.txt.
L’installation et les mises à jour du canal stable restent indépendantes.

| Étapes | Choix dans la campagne |
| --- | --- |
| 64–66 | F3, suivre les objectifs de sa couronne, comparer les scores et situer une place connue. Choisir de poursuivre après une échéance lorsque le scénario le permet. |
| 67–70 | J, parcourir les régions révélées. N, Grand large pour comparer navigation, durée saisonnière et autonomie avant de confirmer une traversée. |
| 71–75 | F4 puis Québec guidé. F6, conduire Champlain, fonder un établissement, préparer un convoi et négocier avec les Innus pour passer l’hiver. |
| 76–78 | F7, choisir l’escorte et les dépenses d’affrètement, suivre les établissements et le commerce maritime. |
| 79–80 | F4, choisir entre France, Angleterre, Espagne, Provinces-Unies et Portugal. Reprendre et archiver une partie de la puissance choisie. |
| 81–85 | F7, inspecter généraux et armées, séparer un corps et gérer ses ressources. |
| 86–90 | F7, agir sur villes, dépôts, impôts, partis, agents et traités. Les actions dépendent des conditions de la campagne. |
| 91–94 | Groupes tactiques et postures, lecture des accès lors des assauts, détachement et patrouille d’une partie d’une flotte. |
| 95–98 | F4 puis Capitaine pour fonder sa compagnie. F7 pour la maison, les contrats, la carrière et l’intendance. |
| 99–100 | Deux postes sur un PC ou expérimentation en réseau local, partage de la France ou couronnes distinctes. Essai économique annuel sur chaque départ. |

### Essais et limites

Godot affiche la campagne, les batailles, les départs, les buts et la navigation.
Les règles de la campagne historique fonctionnent hors ligne dans le processus
Chromium embarqué. Les formulaires interactifs F7 et la création du capitaine
utilisent son rendu dans la fenêtre Godot. La lecture des entrées et le rendu
peuvent prendre un instant. Les terroirs détaillés restent concentrés en Europe.
Les parties solo et les deux modes à deux n’ont pas la même liste de commandes.
En particulier, les registres, les buts et les nouveaux départs restent en solo.

Dans outils, les essais du moteur valider-buts, valider-haute-mer, valider-guide79,
valider-depart79, valider-registres, valider-ordres91, valider-couronnes79 et
valider-reseau utilisent la campagne locale. Les scènes essai_monde100 et
essai_hiver100 vérifient la chaîne Godot, le changement de partie, la reprise
et le passage au printemps 1609. Les exécuter sur un profil de test isolé
avec les données régénérées, dont les 397 plans de l’export géographique.
La commande de contrôle complet de l’édition portable teste aussi le passage
de Paris à Port-Royal dans l’atlas.

Les fins de partie sont vérifiées par situations préparées, sans simulation de
106 ans en continu. Le transport réseau a été éprouvé en boucle locale entre
deux postes sur le même PC. Il reste à le valider sur deux PC. Une année
sans ordre par puissance est un relevé descriptif. Vérifier les finances de
l’Espagne dirigée par l’IA et la comptabilité du commerce néerlandais avant
de modifier les coefficients de l’économie.

## Repère historique V63 · Le livre de campagne

La série V57 à V63 reprend la V56 (`5826405d`) et garde les données du
scénario France 1607, l’échelle de campagne et le nord en haut. Les nouvelles
illustrations sont dessinées dans Godot avec les régiments de la partie,
les gravures originales de la carte et les nouvelles planches de navires
de `voiles.gd`. Aucun service de polices ni d’images en ligne.

- **V57**. I passe en revue le général sélectionné. Les effectifs sont
  arrondis par cumul pour retrouver le total, y compris après usure.
- **V58**. U permet de choisir la date de la prochaine pause. Les premières
  90 journées prévues au départ sont conservées pour le dernier itinéraire.
  La position et la fatigue restent des estimations, sensibles aux événements.
- **V59**. X compare les marchés français sur la carte. Les réserves et la
  simulation des projets viennent du Conseil. La signature y reste obligatoire.
- **V60**. N puis E compare cabotage et haute mer pour les ports connus du
  royaume dans le secteur. Les trajets utilisent les fonctions de navigation
  de la campagne. La marge d’eau exclut les renouvellements. L’illustration
  montre au plus cinq navires. Le détail numérique couvre toute l’escadre.
- **V61**. F2 propose une bibliothèque des exports et des copies automatiques
  créées avant un import. Le moteur vérifie le contenu choisi dans une session
  isolée, puis son empreinte à la confirmation. L’interface ne
  transmet aucun chemin. F5 reste partagé entre les éditions du même profil.
- **V62**. Y règle quatre pauses facultatives pour la session. Les 60 derniers
  avis suivent la reprise F5. Les exports de campagne restent compatibles avec
  le format existant et ne contiennent pas le journal de l’interface Godot.
- **V63**. F1 ouvre cinq chapitres illustrés. Les boutons rejoignent l’écran
  du jeu sans ordre automatique. Tab affiche la liste des commandes.

### Vérifier les nouveaux parcours

Dans un profil isolé, renseigner `BNW_PROFIL_ISOLE=oui`, `BNW_MESURES` et
`BNW_ARCHIVES_TEST`. Utiliser un répertoire neuf pour chaque parcours.
Avec le monde et les dépendances de test, exécuter la commande suivante
en remplaçant le nom du script pour chaque essai.

```
godot --path jeu --position -30000,-30000 --resolution 1600x900 --audio-driver Dummy --script res://outils/essai_campagne60.gd
```

Les contrôles dédiés sont `essai_campagne60.gd` (revue, date et marchés),
`essai_escales60.gd`, `essai_bibliotheque61.gd`, `essai_depeches62.gd`
et `essai_livre63.gd`. Le contrôle Node
`node jeu/outils/valider-archives.cjs` vérifie en plus
les copies modifiées, les pages du catalogue et la lecture dans le moteur web.

## V56 · Atlas du royaume

Cette branche part de la V55 (`7208d47d`). La carte, les vignettes des villes
et le panneau des armées reprennent les couleurs des figurines. Les soldats
affichés aux portes représentent les régiments du chef sélectionné et
n’ajoutent aucune unité. L’escorte s’efface si la place manque. Les petits
clochers et moulins signalent des bourgs de la carte. Le dessin est symbolique.
En approchant, les plans détaillés reprennent le relais.

En France le 1er mars 1607, sélectionner Sully à Paris puis appuyer sur E.
Les cercles et les distances indiquent les kilomètres à vol d’oiseau dans
la projection de campagne. Un clic gauche sur Rouen ou son nom ouvre la
fiche, un clic droit prépare directement la marche. Comparer ensuite le
trajet direct et le détour par Amiens avant de confirmer. Les règles de
marche, les coordonnées et les sauvegardes sont inchangées.

Pour tester sur une copie avec le monde de campagne et le moteur configurés,
renseigner `BNW_MESURES` et `BNW_ARCHIVES_TEST` dans un profil isolé. Exécuter
`godot --path jeu --resolution 1600x900 --position -30000,-30000 --audio-driver Dummy --script res://outils/essai_carte56.gd`.
Le parcours vérifie les noms, l’escorte, les cercles, le changement de chef,
la préparation et l’annulation d’un ordre puis le départ vers Rouen.

## Base V51 à V55

La branche part de la V50 intégrée à main (`44aa4a47`). Les sauvegardes F5
gardent le schéma 1 et le même emplacement. F2 exporte une copie de la campagne
solo avant de remplacer le point de reprise. Les comptes sont des prévisions.

| Étape | Effet et périmètre |
| --- | --- |
| V51 | Le relief reste en mémoire à caméra fixe. Déplacement, zoom, secteur, souveraineté ou touche K renouvellent le fond. Les unités et le brouillard restent indépendants. |
| V52 | L’atlas charge les données par blocs et conserve les quatre derniers secteurs détaillés. Les coordonnées projetées et les distances de campagne restent inchangées. |
| V53 | En solo, Godot propose les positions des chefs du joueur au pas de 1/64 de jour. Le moteur vérifie étape, direction, vitesse et distance. Il prend le relais sur données périmées, passage de frontière de tronçon, paquet trop long, arrêt ou changement de conditions. Coopération et IA gardent le calcul historique. |
| V54 | G puis V ouvre les vivres. Choisir une ville pour comparer les ateliers, ou une armée pour comparer les trains. Signer engage la dépense. Les prévisions de stock, prix, charges, échéances et autonomie sont calculées en GDScript. Les échanges effectifs, les revenus de carte et la validation des décisions restent dans la simulation. |
| V55 | Le scénario Godot ignore les animations du menu invisible. L’inspection d’une archive solo emploie un contexte jetable dans le navigateur déjà ouvert. Le calcul initial des provinces est préparé avec la carte. Node et Chromium restent nécessaires et sont fournis hors ligne. |

`geographie.cjs` produit aussi `donnees/provinces55.json`. Pour le régénérer
seul, ajouter `--provinces`. Il contient les séries de cases, les voies et les ponts
avant la création des courbes de navigation, la liste ordonnée des villes
et les empreintes de l’édition hors ligne. Si le fichier manque, si
l’une des signatures diffère ou si les coordonnées changent, le jeu refait
le calcul normal. Le format du monde et les pages assemblées sont inchangés.

### Contrôles V51 à V55

Sur une copie de test avec profil et `BNW_MESURES` distincts, utiliser les
options Godot ci-dessous. Mesurer le rendu hors écran en 1600 × 900 avec
le pilote graphique, jamais en mode headless. Éviter les essais concurrents
pour les chronométrages. Les intervalles mesurent les fins de rendu.

- `--script res://outils/chronometre51.gd` produit quatre séries de douze secondes.
- `--headless --script res://outils/essai_carte52.gd` mesure les chargements de la carte et vérifie ses données.
- `--headless -- --v55` compare trois itinéraires avec et sans le calcul de marche natif, puis éprouve le repli et la halte.
- `--script res://outils/essai_conseil54.gd` contrôle les prévisions et les décisions du Conseil.
- `node jeu/outils/essai_provinces55.cjs` compare grille, contours, frontières, routes, lieux, voisinages et ponts des deux démarrages avec le même `BNW_MONDE`.
- `--headless -- --annee` vérifie douze clôtures, le Conseil, F5 et F9 sur une campagne lancée en mars 1607.

## V42 à V50

La V41 concernait le lanceur. Les étapes suivantes portent sur la campagne.
Le format F5/F9 reste le schéma 1. Le journal local fait partie du point F5
et ne voyage pas dans les archives de simulation JSON.

| Étape | Fonction dans la campagne | Code |
| --- | --- | --- |
| V42 | Démarrage de la simulation pendant la préparation de la carte, réutilisation du masque en pause, détection des ruptures et relance solo | campagne.gd, liaison.gd, terrain.gd |
| V43 | Calendrier et projections de marche en GDScript | calendrier.gd, outils/itineraires.cjs |
| V44 | Sélection des escadres par capacité, rôle et distance | marine.gd |
| V45 | Comparaison des édits et recherche dans les marchés | conseil.gd |
| V46 | Registre des combats joués et suivi des sièges | bataille.gd |
| V47 | Courbes topographiques sur le relief du jeu, touche K | relief.gdshader |
| V48 | Comparaison des routes et des allures avant validation, Tab et Q | etat_major.gd |
| V49 | Pause au début de la journée suivante ou à sept jours | campagne.gd, registre.gd |
| V50 | Journal des marches, filtre et retour à la carte, touche U | registre.gd |

### Simulation et contrôles

Le mode natif reçoit les vitesses de chaque tronçon à fatigue nulle et simule
les changements de journée. Il arrondit la fin au pas de 1/64 de jour.
L’itinéraire reste celui de la campagne. Les réserves affichées supposent
une absence de ravitaillement. La simulation réelle reste déterminante pour
les événements, l’hiver, les pénuries, les relais et les unités personnalisées.
Le calcul des chemins, les règles de la campagne et le traitement des ordres
utilisent toujours Node et Chromium hors ligne. Le changement d’allure
ne s’applique qu’après acceptation de l’ordre.

Sur une copie de test avec un profil neuf et le répertoire BNW_MESURES
distinct, ajouter `-- --v50` aux options du banc hors écran. Le parcours
contrôle trois marches de Sully, l’annulation, le journal, les deux échéances
et le point de reprise. Le relevé est écrit dans `v50.json`. Le mode
`-- --complet` vérifie entre autres l’import, les frontières et le bivouac.
Le mode `-- --cadences` conserve les quatre trajectoires de référence.

### Périmètre issu de la V40

Le [guide du joueur](JOUER.txt) décrit les deux lanceurs Windows. La partie
commence le 1er mars 1607, en France, en pause. La limite de 40 jours de
l’essai V31 est levée. Les rencontres peuvent se jouer dans Godot. Le jeu
n’est pas diffusé par F10. La première édition est réservée à la validation
du parcours en France. Les autres scénarios, les salons Internet, la carrière
de capitaine libre et l’intégralité des fenêtres de la campagne restent dans
la version stable. Une décision de diffusion demande une validation séparée.

| Étape | Code principal | Vérification reproductible |
| --- | --- | --- |
| V32 · Géographie | geographie.gd, relief.gdshader, outils/geographie.cjs | valider-cotes.cjs, comparaison LAEA de chaque ville |
| V33 · Politique | cartographe.gd, terrain.gd | capitales, provinces, inversions et mesure directe |
| V34 · Paysages | paysage.gd, relief.gdshader | plans à échelle constante, routes et couverture du terrain |
| V35 · Commandement | armees.gd, marine.gd | levées, colonnes, compagnies, embarquement et traversée |
| V36 · Interface | campagne.gd, etat_major.gd, outils/itineraires.cjs | ordre, étape, halte, annulation, recherche et fenêtres |
| V37 · Conseil | conseil.gd, outils/conseil.cjs | comparaison des registres et des décisions du jeu web |
| V38 · Batailles | bataille.gd, outils/bataille.cjs | terre et mer, exercices et retour avec pertes |
| V39 · Continuité | session.gd, outils/archives.cjs, synchro.cjs, versions.py | import sur copie, coopération et retour arrière |
| V40 · Conditionnement | outils/portable.py, JOUER.txt | ouverture hors ligne, empreintes et version précédente conservée |

Le [bilan V40](BILAN-V40.md) distingue les essais réalisés dans le jeu de
référence, la scène Godot et les deux lanceurs de l’édition Windows. Les
mesures dont le nom commence par `v40` ont précédé la correction de
l’affichage du trésor au Conseil.

## Une seule campagne

Godot 4.7.2 standard, en compatibilité OpenGL, gère les entrées, la carte,
les fenêtres et le rendu des batailles. Le processus Node ouvre le moteur
d’origine dans Chromium sans fenêtre, avec un contexte neuf, sur fichiers
locaux. La liaison privée échange des lignes JSON version 1. Les seules
commandes acceptées sont celles interprétées par les adaptateurs JavaScript.
Les fonctions sérialisées des outils s’exécutent dans la fermeture des pages
de test. Le portage ne réécrit pas les pages du joueur. En solo aucun serveur
n’écoute. En coopération deux fenêtres se raccordent à un processus local
par un tube Windows et des clés à usage unique.

La simulation conserve l’autorité sur les coûts, la visibilité, les ordres,
les chemins, les batailles, les sauvegardes et le calendrier. Les positions
d’une colonne sont interpolées entre les deux derniers états reçus. La pause
et la sauvegarde emploient les coordonnées de la simulation. Une journée vaut
18 secondes à vitesse normale. Le trajet avec étape assemble deux chemins
légaux calculés par le même planificateur. Le moteur peut les interrompre.
L’estimation au départ est révisable, notamment quand la fatigue dépasse 70.

La caméra utilise les axes nord du jeu et les ordres les kilomètres LAEA.
Le relief global à 6 km est complété par une fenêtre mobile de 6 × 6 secteurs
de 192 km, décompressée en arrière-plan. Le relief fin est à 1,5 km et le
masque côtier à 500 m. La bande orientale utilise les données spécifiques
du jeu. Les propriétaires sont actualisés depuis la simulation. Les cours
d’eau, les axes routiers et les frontières utilisent les tracés de la
campagne. Les plans transparents des villes proviennent de ses fonctions de
dessin au 1er mars et gardent leur échelle. Leur aspect initial et les motifs
de culture ne reproduisent pas encore tous les changements de saison ou
d’urbanisme du moteur web. Les JPG de la V31 restent dans Git pour référence
et ne font plus partie de l’édition jouable. Sources, attributions et limites
d’usage dans [le format de la carte](../outils/carte/FORMAT.md).

## Reproduire une copie locale

À partir de la racine du dépôt, préparer les bibliothèques du jeu avec la
procédure de [l’édition Windows](../installeur/preparer_jeu.py). Utiliser
Node 22, Playwright 1.63.0 et son Chromium headless shell. Définir NODE_PATH
vers outils/controle/node_modules, PLAYWRIGHT_BROWSERS_PATH vers le cache
des navigateurs, BNW_NODE vers le binaire Node, GODOT vers le moteur standard
et BNW_MONDE vers une nouvelle édition hors ligne de test. Les scripts
attendent des chemins absolus. Affecter à BNW_MESURES un répertoire de sortie
neuf. Sur Windows, isoler APPDATA et LOCALAPPDATA pour les contrôles. Lancer
les essais graphiques en arrière-plan avec une fenêtre masquée.

```sh
python3 outils/assembler.py --verifier
python3 outils/hors-ligne.py "$VENDOR" "$BNW_MONDE"
node jeu/outils/geographie.cjs
node jeu/outils/terroirs.cjs
python3 jeu/outils/portable.py --help
```

L’export génère le répertoire ignoré `donnees` à partir du moteur 1607 du
même dépôt. Il est nécessaire avant la première ouverture depuis les sources.
La portable inclut ces données, la carte et les dépendances. Fournir à
portable.py Godot, Node avec son fichier LICENSE, les modules Playwright,
le cache Chromium et le répertoire contenant Godot-LICENSE.txt et
Godot-Tiers.txt. La destination doit être neuve. Les exécutables et les
parties du joueur restent hors de Git.

## Contrôles

Exécuter depuis ce dossier les scripts de `outils`. Les arguments de jeu
viennent après le séparateur `--` de Godot. Les captures utilisent une surface
1600 × 900 et le pilote audio Dummy.

| Vérification | Point d’entrée |
| --- | --- |
| Commandes de base et sauvegarde | `--controle`, puis `node outils/valider.cjs`, `--saison` pour la reprise au 1er juin |
| Carte et zoom | `--geographie`, `node outils/valider-cotes.cjs` |
| Détour, distance, allure et reprise | `--complet`, `node outils/valider-itineraires.cjs`, `node outils/valider-allures.cjs` |
| Armées et marine | `valider-armees.cjs`, `valider-marine.cjs`, `essai_armees.gd`, `essai_marine.gd`, `essai_escadres.gd` |
| Décisions | `valider-conseil.cjs`, `essai_conseil.gd` |
| Un an en France, quatre reprises | `BNW_ANNEE_CONTROLE=oui`, `BNW_MESURES` vers le sous-dossier `annee`, `--script res://outils/controle_annee.gd` sur une copie isolée |
| Rencontres | `valider-batailles.cjs`, `valider-siege.cjs`, `controle_batailles.gd -- --campagne`, `essai_rencontre.gd` |
| Archives et multijoueur | `valider-archives.cjs`, `valider-synchro.cjs`, duo avec `BNW_CONTROLE_40=1` |
| Déploiement isolé | [Scénario de retour arrière](outils/VERSIONS.md) |
| Comparaison graphique | `parcours-cadences.json`, `outils/cadences.ps1` sur une copie de test avec `outils/reference.cjs` |

Pour le contrôle d’import, fournir BNW_ARCHIVES_TEST pointant sur un dossier
de test vide. Le lanceur livré sépare les copies de test des fichiers réels.
Les anciennes sauvegardes sont des copies de confiance, France solo 1607,
hors bataille. Le serveur d’essai de deux puissances est limité à la boucle
locale. Il vérifie le protocole du jeu d’origine. La coopération de deux postes
Godot porte sur une seule France.

## Refaire les mesures de la V40

Travailler sur une extraction distincte de l’édition portable. Copier
`outils/reference.cjs` à côté de `Campagne/outils/campagne.cjs` dans cette
extraction. Employer un dossier de relevés et un profil neufs. Le script
alterne les moteurs et n’ouvre pas le jeu installé. Il passe l’option de
contrôle hors écran aux exemplaires du jeu.

```powershell
$racine = (Resolve-Path ".").Path
$campagne = (Resolve-Path "$extraction/Campagne").Path
Copy-Item -LiteralPath "$racine/outils/reference.cjs" -Destination "$campagne/outils"
& "$racine/outils/cadences.ps1" -Projet $campagne -Rapport "$rapports/cadences-finales" -Profil $profil
node outils/bilan-cadences.cjs "$rapports/cadences-finales"
```

Les jeux de données du carnet local sont conservés avec les captures.
`outils/dossier.py` reconstitue le carnet de cette livraison à partir des deux
dossiers de rapports et de l’édition testée. Les issues de bataille peuvent
changer dans une nouvelle partie. Le carnet compare les résultats réellement
constatés, avec des contrôles pour éviter de présenter une autre partie sous
les mêmes légendes.

## Historique de la V31

Les mesures de performance correspondent au moteur et au banc testés.
Une trame de rendu n’atteste pas de la présentation physique à l’écran.
Les autres fichiers de `mesures` et les chiffres ci-dessous sont ceux de la **V31**
sur une carte précalculée. Ils sont conservés comme historique.

## Première comparaison locale

Windows, Core i9-13900HK, RTX 4090 Laptop, OpenGL 3.3, pilote 621.40.
Trois séquences composites de 60 s par moteur, 1 600 × 900. Le fichier parcours.json
indique le temps en millisecondes, la cible de zoom puis la vitesse. Les deux
marches commencent à 31 s. La pluie est injectée au départ. Les captures sont
réalisées à part. Les séries brutes et le calcul sont dans mesures et outils/bilan.cjs.

| Intervalle observé à vitesse ×1, deux colonnes | Chromium 153 | Godot 4.7.2 |
| --- | ---: | ---: |
| Médiane | 16,8 ms | 16,7 ms |
| 95e centile | 47,1 ms | 18,5 ms |
| 99e centile | 76,4 ms | 20,2 ms |
| Maximum | 160 ms | 21,7 ms |
| Au-delà de 33,4 ms | 108 / 1 447 | 0 / 1 800 |

Le navigateur est mesuré au rappel suivant un dessin et Godot en fin de rendu,
avec une limite de 60 images/s. Ces sondes internes ne mesurent pas la présentation
physique à l'écran. Le navigateur recompose le décor, tandis que Godot utilise un atlas
résident et moins de couches animées. Les moteurs ont été mesurés successivement.
L'intervalle entre envoi et lecture de la réponse d'un ordre inclut l'attente
de la trame suivante. La séquence chronométrée et le contrôle de l'arrivée sont
distincts. L'arrivée de Sully a été rejouée au pas exact avec les deux généraux.

## Contrôles complémentaires

Les mesures ci-dessus concernent la première série. Le déplacement des deux
colonnes est ensuite interpolé entre les deux derniers relevés reçus, sans prédire
le pas suivant. Une pause aligne immédiatement les silhouettes sur le relevé exact.
Dans l'édition portable, à ×64 et vitesse ×1 sur 2,5 s, 136 intervalles sur 152
montrent une avancée supérieure à 0,001 pixel. Le déplacement maximal mesuré est
de 0,712 pixel. Le test de pause a réussi. Voir mesures/verification.json.

Le test de référence à trois étend deux-monde.js à un second invité espagnol
par la liaison locale de test. Les trois pages de campagne ont la même date au
jour 32 et l'hôte a reçu les ordres anglais et espagnol. Ce contrôle concerne
le jeu Web. Le résultat figure dans mesures/trois-monde.json.
