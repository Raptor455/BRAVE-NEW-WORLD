# Écrans simples : carte, gouvernement, diplomatie

Cahier d'écrans du fil F, vague Godot 1 (17 décembre 2026). Il prépare l'étape 5 du plan : « profond mais simple », EU4 en modèle. Rien n'est encore changé dans le jeu : les images `maquette-*` sont des **maquettes**, marquées comme telles, posées sur une vraie carte du jeu. Les images `avant-*` sont des captures réelles de la V250 (France, 1er mars 1607, campagne lancée avec son moteur).

Objectifs fixés par Baptiste : carte de 26 à **11** boutons, gouvernement de 18 à **4**, diplomatie de 15 à **6**.

## Règles communes

- **Compter.** Un bouton est une zone cliquable toujours visible à ce niveau de l'écran. Ne comptent pas : les lignes d'une liste (une armée, une puissance, un dossier), qui sont du contenu ; les infobulles ; ce qui n'apparaît qu'après un choix (panneau d'une armée choisie, confirmation d'un acte).
- **Un clic plus loin.** Toute ligne d'une fenêtre s'ouvre d'un clic sur son détail, dans la même fenêtre (bouton « ‹ » de retour en haut du détail, ou Échap).
- **Survol.** Chaque chiffre de la barre du haut et des fenêtres explique d'où il vient au survol (recettes et charges, causes de stabilité, etc.).
- **Raccourcis.** Ils restent, même pour les boutons retirés : un joueur expérimenté garde tout sous la main, le débutant ne voit que l'essentiel. Restent aussi, sans bouton : Y (dépêches), F5 (sauver), F9 (charger), R (reprise), F6 (guide), Q (allure de marche), Tab (autre armée ou autre trajet).
- **Échap.** Annule d'abord ce qui est en cours : un trajet en préparation, puis un détail ouvert, puis la fenêtre ouverte, puis le choix d'une armée. Quand il n'y a plus rien à annuler, Échap ouvre le menu ☰.
- **Fenêtres sur le côté.** Gouvernement et diplomatie s'ouvrent dans un volet à gauche de 450 px. La carte reste visible et jouable à droite. Une seule fenêtre à la fois.
- **Direction artistique.** Barre du haut en cuir sombre avec filet doré : blason, puissance, argent, date. Fenêtres en papier vieilli, titres à empattements, filets et sceaux de cire (rouge : à décider ; vert : allié ; gris : neutre). Boutons en cuir, bouton actif doré.
- **Architecture.** Les écrans lisent l'état et envoient des commandes. Aucune règle de jeu dans les scripts d'interface (voir `AGENTS.md`).

---

## 1. Écran de carte : 11 boutons

**Phrase.** Le joueur regarde la carte, suit le temps, choisit une armée et ouvre la fenêtre dont il a besoin.

| Avant | Maquette |
|---|---|
| ![Avant : écran de carte de la V250](avant-carte.jpg) | ![Maquette : écran de carte à 11 boutons](maquette-carte-comptee.jpg) |

### Compte avant

Le chiffre 26 correspond aux boutons de `entete()` et `navigation()` de `etat_major.gd` : en-tête 9, bandeau gauche 4, bandeau haut droite 4, navigation 9. En comptant tout ce qui est visible au départ (modes de carte, sélecteur Atlas, commandement, panneau de l'armée), on arrive à **43**. La maquette passe de 43 à 11 boutons permanents.

### Les 11 boutons

| N° | Bouton | Effet | Touche |
|---|---|---|---|
| 1 | Blason de la puissance | Ouvre le **Gouvernement** | G |
| 2 | Diplomatie | Ouvre la **Diplomatie** | D |
| 3 | Armées | Ouvre l'État-major : armées de terre, escadres, recrutement, intendance. Les escadres ont leur propre onglet, qui remplace le mode Marine | F10, N |
| 4 | Journal (sceau rouge = nombre de dépêches non lues) | Journal et dépêches réunis | U |
| 5 | Pause | Met en pause, ou reprend | Espace |
| 6 | Vitesse | Un clic fait passer de ×1 à ×4 puis ×10, puis revient à ×1. Les flèches allumées indiquent la vitesse | 1, 2, 3 |
| 7 | Menu ☰ | Sauvegarder (F5), charger (F9), départ, buts, registres, batailles, compagnies, guide (F6), aide (F1), options, quitter | F2, Échap (voir plus haut) |
| 8 | Carte | Menu des vues de carte : Pays, Provinces, Relief, Routes, Fronts, Missions, Étapes, Pluie, Mesure | M |
| 9 | Loupe | Chercher un lieu | Ctrl+F |
| 10 | − | Dézoomer | − |
| 11 | + | Zoomer | + |

À côté de ces boutons, l'écran montre :
- **dans la barre du haut** : trésor et solde du mois, stabilité, hommes sous les armes, date ;
- **la liste des armées**, en haut à droite. Un clic choisit une armée, un second centre la carte sur elle ;
- **le panneau de l'armée choisie**, en bas à gauche. Il n'apparaît qu'après un choix et montre hommes, vivres, régiments, avec « Revue de l'armée » (I) et « Recruter » (T). On marche par un clic droit sur la carte.

### Ce que devient chaque bouton retiré

| Bouton actuel | Devient |
|---|---|
| CONSEIL · G | Blason (1) |
| Zone cachée Trésor (`tresor160`) | Survol du trésor ; clic sur le blason |
| Compagnies · C | Menu ☰ (touche C gardée) |
| Batailles · B | Menu ☰ (touche B gardée) |
| Partie · F2 | Menu ☰ |
| ×1, ×4, ×10 | Un seul bouton Vitesse (6) |
| ? (aide) | Menu ☰ (F1 gardée) |
| Départ · F4 | Menu ☰ |
| Buts · F3 | Menu ☰ ; le but en cours se lit au survol de la date |
| Registres · F7 | Menu ☰ |
| Couronne · F8 | Remplacée par Gouvernement (1) et Diplomatie (2) |
| Journal · U | Journal (4) |
| Vivres · X | Gouvernement, ligne « Grains » (X gardée) |
| Relief · K | Menu Carte (8) (K gardée) |
| Atlas · J | Menu Carte (8) (J gardée) |
| Auto/Relief/Pays · M | Menu Carte (8) |
| Routes · V | Menu Carte (8) (V gardée) |
| Mesure · D | Menu Carte (8). Proposition : la touche D passe à la Diplomatie, et la mesure n'a plus de touche (R est prise par la reprise). À trancher |
| Loupe | Loupe (9) |
| Pays, Provinces · Z, Région, Local, Fronts | Menu Carte (8) ; Région et Local suivent le zoom, sans bouton |
| Missions · W | Menu Carte (8) (W gardée) |
| Marine · N | Ce n'est pas une vue : N donne le commandement des escadres. Il passe dans Armées (3), onglet Escadres (N gardée) |
| Étapes · E, Pluie | Menu Carte (8) (E gardée) |
| −, + | (10), (11) |
| Europe, Paris, Rouen, Lyon | Proposition : supprimés, on va à une ville par la recherche (9) ; A recentre toujours sur l'Europe. Les touches P, O, L pourraient être libérées ou rester. À trancher |
| État-major | Armées (3) |
| Recruter | Panneau de l'armée choisie (T gardée) |
| Cartes d'armée (une par armée) | Lignes de la liste des armées (contenu, pas boutons) |
| Suivre · F | Second clic sur l'armée dans la liste (F gardée) |
| État · I | « Revue de l'armée » dans le panneau de l'armée |
| Préparer la marche vers… | Clic droit sur la carte, puis Entrée pour confirmer (règle déjà en place) |
| Halte · H, Pause/Reprendre | Panneau de l'armée en marche (H gardée) |

---

## 2. Gouvernement : 4 boutons

**Phrase.** Le joueur voit si son royaume s'enrichit ou s'appauvrit, et prend la décision qui l'attend.

| Avant (Couronne, volet de côté) | Avant (Conseil du royaume) | Maquette |
|---|---|---|
| ![Avant : Couronne](avant-gouvernement-couronne.jpg) | ![Avant : Conseil du royaume](avant-gouvernement-conseil.jpg) | ![Maquette : Gouvernement à 4 boutons](maquette-gouvernement.jpg) |

### Compte avant

Le gouvernement existe en deux fenêtres qui se recoupent : la **Couronne** (F8, volet de côté, `couronnes.gd` et `volet160.gd`) et le **Conseil du royaume** (G, grande fenêtre, `conseil.gd`). La Couronne montre 3 boutons de titre, 8 onglets, 3 outils et jusqu'à 4 ordres, soit **18**. Le Conseil montre 12 onglets, Fermer et 3 édits, soit **16**. Les deux sont fusionnés en une seule fenêtre, sur le côté.

### Les 4 boutons

| N° | Bouton | Contenu |
|---|---|---|
| 1 | Trésor (ouvert par défaut) | Or et solde du mois, recettes et charges en jauges. « À décider » : les ordres en attente, sceau rouge. « Finances » : impôt, édit des marchés, grains, commerce, armées |
| 2 | Royaume | Stabilité, autorité, succession ; les trois ordres (noblesse, clergé, bourgeoisie) ; les provinces ; les crises en cours |
| 3 | Outre-mer | Colonies, comptoirs, compagnies de commerce, flotte de commerce et convois |
| 4 | Fermer ✕ | Ferme la fenêtre (Échap ou G) |

Chaque ligne ouvre son détail d'un clic. Une décision s'y signe en deux temps, comme aujourd'hui : on lit les conditions puis on signe.

### Ce que devient chaque bouton retiré

| Bouton actuel | Devient |
|---|---|
| Onglets Trésor, Marchés, Échanges, Bilan des vivres (Conseil) | Onglet Trésor, lignes Édit des marchés, Commerce, Grains |
| Onglets États du royaume, Provinces, Succession, Crises (Conseil) | Onglet Royaume |
| Onglets Outre-mer, Intendance (Conseil) | Outre-mer ; Intendance passe dans Armées (écran de carte, 3) |
| Onglet Cours d'Europe (Conseil) | Fenêtre Diplomatie |
| Onglet Registre (Conseil) | Journal (écran de carte, 4) |
| Onglets Trésor, Décisions, Marchés (Couronne) | Onglet Trésor ; les décisions sont en tête, « À décider » |
| Onglets Intendance, Régiments (Couronne) | Armées (écran de carte, 3) |
| Onglet Escadres (Couronne) | Armées (écran de carte, 3), onglet Escadres |
| Onglet Colonies (Couronne) | Outre-mer |
| Onglet Diplomatie (Couronne) | Fenêtre Diplomatie |
| ? (aide de la Couronne) | Infobulles ; l'aide générale est dans le menu ☰ |
| ⤢ Agrandir · F11 | Supprimé : une seule taille, sur le côté |
| État-major · F10 | Armées (écran de carte, 3) |
| Provinces / Dépôts / Échanges / Synthèse, Grand conseil | Lignes des onglets |
| Sur la carte | Dans le détail d'une ligne, quand il y a un lieu à montrer |
| Registres · F7 | Menu ☰ |
| Ordres et édits (cartes d'acte) | Lignes « À décider » et détail de chaque ligne de Finances |

---

## 3. Diplomatie : 6 boutons

**Phrase.** Le joueur choisit une cour, voit ce qu'elle pense de lui, et agit sur elle : guerre ou paix, alliance, commerce, ambassade.

| Avant (Couronne) | Avant (Conseil, Cours d'Europe) | Maquette |
|---|---|---|
| ![Avant : diplomatie de la Couronne](avant-diplomatie-couronne.jpg) | ![Avant : Cours d'Europe](avant-diplomatie-conseil.jpg) | ![Maquette : Diplomatie à 6 boutons](maquette-diplomatie.jpg) |

### Compte avant

Cours d'Europe (Conseil) : sélecteur de cour 3, onglets Traités/Alliances 2, durées 4, actes 4, Fermer 1, soit **14**, et 15 avec « Rechercher » (Ctrl+F). L'onglet Diplomatie de la Couronne suit la règle de la Couronne (14 boutons fixes et ses ordres).

### Les 6 boutons

| N° | Bouton | Effet |
|---|---|---|
| 1 | Voir les nations amérindiennes / Voir les cours d'Europe | Bascule la liste |
| 2 | Déclarer la guerre (rouge), ou Proposer la paix en guerre | Conditions et coût en réputation (motif reconnu, trêve rompue…), puis signature |
| 3 | Alliance | Proposer, ou rompre, une alliance |
| 4 | Commerce | Accord commercial, accès aux ports, neutralité, embargo. On choisit l'accord et la durée (6, 12, 24 ou 60 mois) dans le détail |
| 5 | Ambassade | Envoyer un ambassadeur, cadeau, revendications |
| 6 | Fermer ✕ | Ferme la fenêtre (Échap ou D) |

Pour les nations amérindiennes, les actes 2 à 5 deviennent : Guerre ou paix, Traité, Traite (commerce des fourrures), Mission.

### Ce que devient chaque bouton retiré

| Bouton actuel | Devient |
|---|---|
| ‹ › et ▾ (sélecteur de cour) | Liste des cours, toujours visible : clic sur une ligne |
| Traités et commerce / Alliances et conflits | Supprimés : les quatre actes sont toujours visibles |
| 6, 12, 24, 60 mois | Détail de l'acte Commerce |
| Accord commercial, Accès aux ports, Neutralité, Embargo | Acte Commerce (4) |
| Actes de guerre, de paix, de ligue | Actes Guerre ou paix (2) et Alliance (3) |
| −100 / +100 (indemnité) | Détail de « Proposer la paix » |
| Accepter, Refuser, Retirer une offre | Sceau rouge sur la ligne de la cour ; on répond dans son détail |
| Rechercher (Ctrl+F) | Supprimé : sept cours tiennent dans la liste (Ctrl+F gardé pour plus tard) |
| Fermer | Fermer (6) |

---

## Ce qui reste à faire (vague 2)

1. Réaliser les trois écrans dans `jeu/affichage/`, après l'architecture (fil A). Les maquettes donnent les tailles : barre du haut de 70 px, volets de 450 × 786 px, outils de carte en bas à droite.
2. Fusionner `conseil.gd`, `couronnes.gd` et `volet160.gd` en une seule fenêtre Gouvernement, et y réunir les commandes qu'elles envoient déjà.
3. Prendre les captures après, au même cadrage que les captures avant, et vérifier le compte des boutons.
4. À trancher par Baptiste : la touche D pour la Diplomatie (aujourd'hui la Mesure, que `controle.gd` utilise aussi et qu'il faudra adapter) ; la suppression des boutons de ville et des touches P, O, L ; l'onglet Royaume, qui réunit beaucoup de choses.

## Refaire les images

- Captures avant : partie lancée avec son moteur (`BNW_NODE`, `BNW_MONDE` et données de carte, voir `.github/workflows/godot.yml`), puis `source/captures-avant.gd` en deux passes : `CAPTURES=couronne` (carte et Couronne) puis `CAPTURES=conseil`. Il écrit des PNG aux noms du cahier, à convertir en JPEG qualité 80.
- Maquettes : `node docs/interface/source/rendre.cjs docs/interface` (Playwright) réécrit directement les trois `maquette-*.jpg`. La source `source/maquette.html` pose l'interface proposée sur `source/carte-nue.jpg`, une capture de la carte sans interface. Sans `&annote=1` dans l'adresse, les numéros de boutons disparaissent.
