# Inventaire des mécaniques et plan de portage

Rédigé le 17 décembre 2026 sur main `794f588` (V250). Étape 3 du plan. Ce document dit, pour chaque mécanique, où elle vit, ce qu'on en fait et quand on la porte en GDScript. Les verdicts sont des **propositions** : Baptiste tranche ceux de la partie 5.

Priorité retenue : la première version jouable est le **mode compagnie, en solo, en Europe, en 1607**.

## 1. Constat : où tournent les règles aujourd'hui

Presque aucune règle ne tourne dans Godot. `liaison.gd` lance Node, `outils/campagne.cjs` ouvre l'ancienne page dans Chromium (Playwright), et `outils/simulation.cjs` y injecte des adaptateurs. Godot dessine, envoie des commandes et relit l'état.

| Code | Où tourne la règle | Exemples |
|---|---|---|
| **C** | Bloc `src/campagne` exécuté dans Chromium | marche, sièges, économie, colonisation, compagnies |
| **A** | Adaptateur `prototypes/campagne31/outils/*.cjs` injecté dans la page Chromium. La règle date des versions V102 à V250 et **n'existe pas dans `src`** | `commandement150`, `controle190`, `missions200`, `europe240`, `strategie130`, `intendance113`, `expeditions116`, `couronnes120`, `economie102` |
| **N** | Bloc déjà rejoué sous Node seul par un contrôle de `outils/controle` (sans navigateur) | 003, 124, 150, 153, 160, 169, 171, 173 |
| **G** | Natif Godot | date et prévision de marche (`calendrier.gd`), interpolation (`deplacement.gd`), comparaison d'impôts (`comptes.gd`), tout le dessin |

Conséquences pour le portage :
- les règles **A** sont les plus récentes et les mieux testées (`valider-*.cjs`), mais leur seule source est l'adaptateur : le porter, c'est porter la règle ;
- les règles **N** sont les plus faciles à prouver (valeurs de référence sans Chromium, recette `porter-une-regle`) ;
- les règles **C** des blocs 057 et 058 (311 Ko à eux deux) mêlent règles, textes et HTML : à relire règle par règle, pas à recopier.

Verdicts : **Garder** (porter la règle avec ses valeurs), **Retravailler** (porter en simplifiant ou en fusionnant), **Abandonner** (ne pas porter). Rang : ordre de portage, de 0 (socle du fil A) à 8 pour la vague 2, puis « suite » (vagues 3 et après, voir partie 6). `M12` renvoie à la mécanique 12 de `PARITE-V101.md`.

## 2. Tableaux par domaine

### Temps

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Horloge, pause, trois vitesses, pas de 1/64 de jour | 020, 091 ; `campagne.gd`, `calendrier.gd` | C, G | Retravailler : horloge à pas fixes de la simulation (fil A2) | rien | 0 |
| Calendrier de douze mois de trente jours, départ le 1er mars 1607 | 016, 101 ; `calendrier.gd` | C, G | Garder (changer le calendrier décalerait toutes les valeurs de référence) | horloge | 1 |
| Clôture mensuelle (soldes, croissance, IA) et relevé quotidien | 020, 031, 057 | C | Retravailler : un ordre fixe des clôtures, écrit une fois | horloge | 1 |
| Saisons (récolte, glaces, mer) | 033, 019b, 160 | C | Garder | calendrier | 1 |
| Fin de partie datée : 11 avril 1713 (M4) | 162 | C | Garder, avec le mode couronne | buts | suite |

### Carte

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Projection en kilomètres (LAEA), nord en haut | 009 ; `geographie.gd`, `terrain.gd` | C, G | Garder (toutes les distances en dépendent) | rien | 2 |
| Lieux de 1607, puissances, juridictions | 006, 007, 007b, 008b, 100, 101, 110 à 112, 150 | C, N | Garder, en données (fil C) | projection | 2 |
| Atlas européen : 965 lieux, provinces, forts, passages, liaisons | `lieux180.gd`, `royaume210.gd`, `europe240.gd` ; `europe240.cjs` | A, G | Garder, en données ; fusionner les trois catalogues en un | lieux | 2 |
| Relief, fleuves, côtes, ponts | 008, 010 (1 Mo), 011, 013 ; `carte/` | C | Retravailler : lire les données de `carte/`, ne pas reprendre le bloc 010 | projection | 2 |
| Routes et chemins sur le relief, graphe des villes | 014, 017 | C | Garder | relief, lieux | 2 |
| Villages et bourgs autour des villes | 012, 012b ; `bourgs180.gd` | C, G | Retravailler : l'atlas des 965 lieux les remplace en Europe | atlas | 2 |
| Vision et brouillard autour des armées | 018 | C | Garder, simplifiée (rayon par unité) | carte | 4 |
| Voile d'exploration par puissance (M6) | 124 ; `simulation.cjs` | C, N | Garder, avec la colonisation | vision | suite |
| Contrôle des provinces : poids des sites, phases sûre, contestée, occupée, conquise | `controle190.cjs`, `fronts220.gd`, `places190.gd` | A | Garder | atlas, armées | suite |
| Dessin de la carte, échelles, atmosphère, repères | 024, 024b, 025, 063, 073, 147, 180 à 185 | C | Abandonner le code : le rendu est déjà dans Godot (`paysage.gd`, `atlas*.gd`, fil G) | aucun | aucun |

### Marche

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Itinéraire sur le graphe, aperçu puis confirmation (M26) | 017, 068 ; `itineraires.cjs`, `deplacement.gd` | C, A, G | Garder | carte | 3 |
| Vitesse selon terrain, route, saison ; marche forcée (+25 % de vitesse, +50 % d'usure) | 032 (vitesse), 033 (usure) ; `calendrier.gd` (prévision déjà native) | C, G | Garder ; valeurs de référence du fil D | itinéraire | 3 |
| Fatigue, halte, camp (M26) | 033, 037, 042 | C | Garder la règle, abandonner le camp animé (037 à 042) | marche | 3 |
| Ordres de marche : avant-garde, marche de nuit (M30) | 046 ; `commandement150.cjs` | C, A | Garder | marche | suite |
| Éclaireurs, fourrageurs, détachements (M30) | 035 | C | Retravailler : un seul ordre « détacher » | marche, vivres | suite |
| Embuscades, ruses, dévastation (M30) | 052, 054 | C | Abandonner pour l'instant (peu lisible, hérité de l'ancien scénario) | aucun | aucun |
| Passage de frontière avec confirmation | 021, 166 | C | Garder | diplomatie | suite |

### Ravitaillement

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Vivres portés, consommation par jour, attrition quand ils manquent | 031, 032, 058 ; `intendance.gd` | C | Garder ; cahier du fil D | marche | 4 |
| Achat de rations en ville, dépôts (M31) | 032, 080 | C | Retravailler : un seul type de dépôt (080 en distingue plusieurs) | économie | 4 |
| Convois terrestres vers une armée (M31) | 032, 080 | C | Retravailler : « seule l'arrivée compte », comme en mer | dépôts | suite |
| Vivres locaux près d'un fort ou d'un passage ami, pénalité en pays hostile | `controle190.cjs`, `royaume210.gd` | A | Garder | atlas | 4 |
| Lignes d'approvisionnement, relais, lieux isolés | `fronts220.gd`, `ligne230.gd` ; règles V211 à V230 | A | Garder | contrôle des provinces | suite |
| Intendance par armée, réserve de remplaçants | `intendance113.cjs`, `commandement150.cjs` | A | Garder | armées | suite |
| Bagages, pillage du train | 058 | C | Abandonner | aucun | aucun |

### Économie

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Solde et entretien des troupes | 031, 168 ; `economie102.cjs` | C, A | Garder | armées | 5 |
| Revenus des villes, impôt bas, normal, lourd, ordre public (M21) | 057 ; `comptes.gd`, `economie102.cjs` | C, A | Garder (déjà « simple ») | lieux | 5 |
| Bâtiments de ville : marché, port, caserne, greniers, remparts (M21) | 057 | C | Retravailler : cinq bâtiments, un niveau chacun | impôt | suite |
| Charges d'empire proportionnelles aux recettes | 165 | C | Garder | revenus | suite |
| Marchés : grains, bois, draps, trois édits (M19) | 169 ; `greniers.gd` | N | Garder, mais après le socle | lieux | suite |
| Mandats fiscaux, marchés du conseil F8 | `strategie130.cjs`, `couronnes120.cjs` | A | Retravailler : à fondre dans l'écran de gouvernement à 4 boutons (fil F) | marchés | suite |
| Agents sur le terrain (M23) | 057 | C | Abandonner (hérité, jamais validé au-delà de l'accès) | aucun | aucun |

### Armées et généraux

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Régiments Pike & Shot, effectifs historiques (1 200, tercio 1 500) | 002, 092, 168 | C | Garder, en données (fil C) | rien | 5 |
| Levées en ville, files, délais, coûts (M27) | 020, 031 ; `commandement150.cjs` | C, A | Garder | économie | 5 |
| Atelier : modèles de régiment, tenue, drapeau (M27) | 003 ; `armees.gd` | C, N | Retravailler : la compagnie choisit ses couleurs à la création ; l'atelier complet attend | levées | suite |
| Scinder, réunir, transférer, garde, second (M28) | 026, 031, 055, 056 ; `commandement150.cjs`, `volet160.gd` | C, A | Garder la version V150 | armées | suite |
| Expérience, chevrons, livret du régiment, citations | 047, 072 ; règles V162 à V170 (`CARRIERES.md`) | C, A | Garder | batailles | 7 |
| Moral, mutineries, désertion, congés (M29) | 053 ; V167 | C, A | Garder | solde, vivres | 5 |
| Généraux : traits, blessures, rivalités, promotions (M29) | 048, 055, 056, 058 | C | Retravailler : traits et blessures seulement | armées | suite |
| Missions confiées à un général (défendre, reconquérir, tenir un fleuve, rétablir les lignes) | `missions200.cjs`, `missions200.gd` | A | Garder : c'est aussi le cerveau des armées de l'IA | marche, contrôle | suite |
| Mercenaires engagés en route | 049 | C | Abandonner : remplacé par le mode compagnie | aucun | aucun |
| Garnisons, patrouilles, génie, ponts (M32) | 018, 026, 075, 089 | C | Retravailler : garnison et pont seulement | lieux | suite |
| Traditions nationales et réformes de 1660 | V146 et V147 (`commandement150.cjs`) | A | Garder, avec le mode couronne | armées | suite |

### Compagnie (mode principal)

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Créer sa compagnie : nom, capitaine, lieu de départ (M15) | 233, 101 ; `depart.gd`, `depart.cjs` | C | Retravailler : ajouter les couleurs ; une seule armée, pas de capitale | carte, armées | 6 |
| Contrats auprès d'une couronne ou d'un général : offre, avance, mission, règlement (M14, M15) | 233, 186 | C | Retravailler : contrats proposés **dans les villes et villages**, pas dans une fenêtre | guerres des couronnes | 6 |
| Renom, solde hebdomadaire, recrues au camp | 233 | C | Garder | économie | 6 |
| Un officier rémunéré (quartier-maître, etc.) | 187 | C | Garder | solde | 6 |
| Carrière : relations avec les cours, victoires, expérience (M15) | 188 | C | Garder | contrats | 6 |
| Lieutenants, porte-enseigne, succession du capitaine | 191, 215 | C | Retravailler : un seul niveau de lieutenants | carrière | suite |
| Compagnies rivales sur la carte | 196 | C | Retravailler : de vraies bandes, sans registre boursier | contrats | suite |
| Contrats de conquête et fiefs | 197, 193, 205, 226 | C | Retravailler en une seule règle « tenir un fief » | contrôle des provinces | suite |
| Lien durable avec une couronne : service, protectorat, vassalité | 222 | C | Garder | carrière | suite |
| Identité des régiments de la compagnie | 224 | C | Garder, fondu dans le livret du régiment | expérience | 7 |
| Buts à long terme de la compagnie | 227 | C | Retravailler : cinq buts, sur le modèle du bloc 162 | carrière | suite |
| Maison, famille, héritiers (M16) | 195 | C | Retravailler : un héritier, rien d'autre | succession | suite |
| Actionnaires, place boursière, banquiers, intrigues, ambassades (M16) | 198, 200, 201, 202, 216 | C | Abandonner (un prêt simple suffit, voir partie 5) | aucun | aucun |
| Ligues, crises, dissidences, coalitions, partis, institutions, guerres privées (M18) | 206, 207, 211, 217, 219, 220, 221, 225, 230 | C | Abandonner (couches empilées de la version VII à la version XII, aucune validée en jeu) | aucun | aucun |
| Compagnie maritime : chartes, flotte privée, escadres, lignes, succursales, privilèges (M17) | 189, 192, 204, 209, 210, 212, 214, 229 | C | Retravailler plus tard en une « compagnie marchande » ; hors Europe 1607 | mer, commerce | suite |
| Écrans de la compagnie | 190, 194, 199, 203, 208, 213, 218, 223, 228, 231, 232 | C | Abandonner le code : un écran Godot (partie 4) | aucun | 6 |

### Batailles

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Moteur Pike & Shot : carrés, tir, choc, moral, fatigue, replis (M35) | `src/bataille` 031 à 035, 010, 012, 024, 025 ; `bataille.gd`, `bataille.cjs` | C | Garder ; cahier du fil E | régiments | 7 |
| Résolution automatique, couvert, forêt | 023, 093, 145 | C | Garder (il en faut une pour les combats de l'IA) | régiments | 7 |
| Rencontre, refus, retour des pertes dans la campagne (M34) | 023, 030, 044 ; `registre_batailles.gd` | C | Retravailler : bataille en instance séparée, renforts en route (décision du 16 décembre) | marche | 7 |
| Déploiement, reconnaissance du terrain (M36) | 051, 079, 028, 078 ; `src/bataille` 011, 022 | C | Retravailler | bataille | suite |
| Rejoindre une bataille en cours | 074, 069 | C | Garder l'idée, avec l'instance séparée | bataille | suite |
| Sièges : attente, assaut, sortie, travaux, reddition, sort de la ville (M33) | 034, 043, 045, 050, 075 | C | Retravailler : quatre choix, plus le sort de la ville | vivres, bataille | suite |
| Sièges des sites secondaires (durée fixe, réserves, niveaux de fort) | `controle190.cjs`, `royaume210.gd` | A | Garder | atlas | suite |
| Camps et sièges animés, mêlées au pied des murs | 036 à 042 | C | Abandonner (dessin) | aucun | aucun |
| IA de composition et de plan de bataille | 081 ; `src/bataille` 027, 033 | C | Garder | bataille | 7 |
| Équipement et unités de l'ancien scénario | 004, 005 ; `src/bataille` 005 | C | Abandonner | aucun | aucun |

### Mer

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Flottes, embarquer, débarquer, route côtière ou au large (M37) | 019, 019b, 065, 066 ; `marine.gd`, `marine.cjs` | C, A | Garder | carte | suite |
| Navigation hauturière : vents, saisons, autonomie ; prévision de l'amirauté | 019b, 152 ; `haute_mer.gd` | C | Garder (152 est déjà un calcul pur, sans effet) | flottes | suite |
| Course, vigie, patrouille, évitement (M38) | 064, 066, 094 | C | Retravailler : patrouille et course seulement | flottes | suite |
| Bataille navale à bordées | `naval.html`, 064, 094 | C | Retravailler plus tard ; page à part, non découpée | flottes | suite |
| Maquette du galion | 149 | C | Abandonner | aucun | aucun |

### Colonisation

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Colons, fondation, ferme, village, bourg, ville (M8, M9) | 120, 121, 122 | C | Garder | carte, mer | suite |
| Grenier, refuges, secours des villages (M9) | 160, 151 | N (160), C (151) | Garder | fondation | suite |
| Forts du génie à trois niveaux | 123 | C | Garder, fusionné avec les niveaux de fort de la V210 | génie | suite |
| IA coloniale | 125 | C | Retravailler | fondation | suite |
| Statut des possessions d'outre-mer (M13) | 173 | N | Retravailler | gouvernement | suite |
| Partie guidée de Québec 1608 (M2), Champlain à Port-Royal (M7) | 167, 101 | C | Retravailler en tutoriel colonial, après le mode compagnie | colonisation | suite |

### Commerce

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Marchandises, prix d'Europe, production par climat (M12) | 130 | C | Garder, en données (fil C) | lieux | suite |
| Stocks, comptoirs, convois, flotte de l'argent, pirates (M12) | 131 | C | Retravailler : convois où seule l'arrivée compte (décision du 12 décembre) | mer | suite |
| Conseil de l'Atlantique : affréter, missions Greniers, Ateliers, Foire (M11) | 153 | N | Garder | convois | suite |

### Diplomatie

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Guerre et paix entre couronnes, état minimal (qui est en guerre avec qui) | 021 | C | Garder : nécessaire aux contrats de la compagnie | puissances | 6 |
| IA des couronnes : objectif, guerre limitée, paix | 161 | C | Garder | guerre et paix | 6 |
| Motifs de guerre, trêves, union des couronnes, paix négociée, appel d'allié (M25) | 166 | C | Garder ; écran à 6 boutons (fil F) | guerre et paix | suite |
| Cours d'Europe : profils, clauses économiques, don, crédit (M24) | 171, 087 | N, C | Retravailler : fondre 171 dans 166, trois clauses au plus | marchés | suite |
| Réputation, caractères, désirs des interlocuteurs | 077 | C | Garder (les nations amérindiennes en dépendent) | diplomatie | suite |
| Ancienne IA à deux camps, équilibrage d'origine | 022, 084 | C | Abandonner | aucun | aucun |

### Gouvernement (mode couronne)

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Choix du pays et difficulté (M1) | 101, 162 ; `depart.gd` | C | Garder, après le mode compagnie | données | suite |
| Buts nationaux, score, classement (M3) et fin de campagne (M4) | 162 ; `buts.gd`, `buts.cjs` | C | Garder | contrôle des places | suite |
| Trois ordres, secours, succession, fronde (M20) | 173 | N | Retravailler : écran à 4 boutons (fil F) | économie | suite |
| Conseil politique : partis, sièges, motions (M22) | 086, 102 | C | Abandonner les motions ; garder les partis de 1607 comme données du bloc 173 | gouvernement | suite |
| Conseil F8 à huit dossiers, ordre signé, refus d'une commande périmée | `couronnes120.cjs`, `couronnes.gd`, `conseil.gd` | A, G | Retravailler : le refus du périmé devient la règle générale des commandes (fil A2) | commandes | 0 |
| Stabilité et population des provinces, secours provinciaux | règles V221 à V230 | A | Garder | contrôle des provinces | suite |

### Nations amérindiennes

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Fiches des nations, cultures, villages | 111, 112, 140 | C | Garder, en données (fil C) | lieux | suite |
| Cadeaux, frontière, cession, monopole, alliance, mission (M10) | 141, 087 | C | Garder | diplomatie | suite |
| Réputation commune entre nations | 142 | C | Garder | traités | suite |
| Guerres entre nations, raids, colère contre les colons | 143 | C | Retravailler | colonisation | suite |
| Épidémies | 144 | C | Garder | missions | suite |
| Guerriers avantagés en forêt | 145 | C | Garder, avec la résolution automatique | bataille | suite |

### Religion

Il n'existe **aucune mécanique de religion** aujourd'hui. Le mot n'apparaît que dans des données (110, 111), un texte de départ (101), les noms de partis (102), une origine de capitaine (195), un choix de confession à la création de la maison (199) et les missions auprès des nations (144, rangées ci-dessus). Proposition : ne rien porter et ne rien inventer avant la première version jouable. Si Baptiste veut une règle (confession des provinces, guerres de religion), c'est un chantier de conception à part.

### Multijoueur

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Campagne à plusieurs, hôte qui tient l'horloge (M39) | 060, 061 ; `synchro.cjs`, `passerelle.cjs`, `controle.gd` | C, A | Retravailler : serveur qui fait foi et commandes sérialisées (architecture cible), pas de portage du code PeerJS | simulation complète | suite |
| Salons privés | V119 (`valider-salon119.cjs`) | A | Retravailler avec le point précédent | réseau | suite |
| Bataille partagée, lieutenants (M40) | 071, 085 ; `src/bataille` 016, 017 | C | Abandonner pour l'instant (jamais retrouvé dans Godot) | aucun | aucun |

Tant que la simulation reste déterministe et que tout ordre est une commande, rien de ce qui est porté avant ne ferme la porte au multijoueur.

### Interface et sauvegardes

| Mécanique | Où aujourd'hui | Moteur | Verdict | Dépend de | Rang |
|---|---|---|---|---|---|
| Sauvegarde et reprise F5, F9, secours (M5) | `session.gd` ; 015 | G, C | Retravailler : l'état complet en JSON du fil A2 | état | 0 |
| Archives des anciennes parties web (M5), migration après ajout de lieux | 057, 060, 163 ; `archives.cjs` | C | Abandonner, sous réserve (partie 5) | aucun | aucun |
| Journal, dépêches, chronique annuelle (M41) | 089 ; `depeches.gd`, `agenda.gd` | C, G | Retravailler : un journal d'événements produit par la simulation | simulation | 5 |
| Aide au départ, règles simples ou complètes (M41) | 090 ; `livre.gd` | C, G | Abandonner les deux niveaux de règles : une seule règle, simple | aucun | aucun |
| Écrans de carte, gouvernement, diplomatie | `etat_major.gd`, `conseil.gd`, `royaume210.gd` | G | Retravailler (fil F : 11, 4 et 6 boutons) | commandes | 8 |
| Fenêtres HTML, habillage, portraits, emblèmes, sons, écrans de chargement | 000, 001, 026, 027, 029, 059, 062, 067, 070, 076, 082, 083, 088 | C | Abandonner le code ; les images réutilisables passent par le fil G | aucun | aucun |
| Diagnostic et versions du lanceur web | 154 | C | Abandonner | aucun | aucun |
| Filtre des mots hérités de l'ancien scénario | 164 | C | Abandonner : les textes du nouveau jeu sont écrits directement, regroupés pour la traduction | aucun | aucun |

## 3. Chaque bloc 100 à 233, avec son verdict

G = garder, R = retravailler, A = abandonner. « Données » : la partie utile part dans `jeu/donnees/1607/` (fil C).

| Bloc | Sujet | Domaine | Verdict |
|---|---|---|---|
| 100 | Lieux et puissances de départ | Carte | G, données |
| 101 | Armées, généraux et flottes de départ | Armées | G, données |
| 102 | Cours, Parlement, États généraux, partis | Gouvernement | R, données des partis seulement |
| 110 | Lieux de 1607 | Carte | G, données |
| 111 | Nations amérindiennes | Nations | G, données |
| 112 | Syllabes des noms de villages | Nations | G, données |
| 113 | Branchement des lieux dans l'ancien moteur | Carte | A (colle) |
| 120 | Colons, explorateurs, état colonial | Colonisation | G |
| 121 | Fondation et croissance des villages | Colonisation | G |
| 122 | Bourg promu en ville | Colonisation | G |
| 123 | Forts du génie | Colonisation | G |
| 124 | Voile d'exploration | Carte | G |
| 125 | IA coloniale | Colonisation | R |
| 126 | Boutons de colonisation | Interface | A |
| 130 | Marchandises et production | Commerce | G, données |
| 131 | Moteur du commerce | Commerce | R |
| 132 | Fenêtre du commerce | Interface | A |
| 140 | Fiches et état des nations | Nations | G |
| 141 | Clauses de traité des nations | Nations | G |
| 142 | Réputation commune | Nations | G |
| 143 | IA, guerres et alliances des nations | Nations | R |
| 144 | Missions et épidémies | Nations | G |
| 145 | Guerriers en bataille | Batailles | G |
| 146 | Fiche d'une nation | Interface | A |
| 147 | Atlas de campagne (dessin) | Carte | A |
| 149 | Maquette du galion | Mer | A |
| 150 | Juridictions vers 1607 | Carte | G, données |
| 151 | Conseil et registres des établissements | Interface | A, sauf la liste unique des établissements (G) |
| 152 | Amirauté, prévision de route | Mer | G |
| 153 | Conseil de l'Atlantique | Commerce | G |
| 154 | Diagnostic du lanceur | Interface | A |
| 160 | Établissements : grenier, refuges | Colonisation | G |
| 161 | IA des puissances | Diplomatie | G |
| 162 | Buts et fin de partie | Gouvernement | G |
| 163 | Reprise des sauvegardes après ajout de lieux | Sauvegardes | A (garder la règle : identifiants stables) |
| 164 | Filtre d'identité 1607 | Interface | A |
| 165 | Équilibre de l'empire et de l'or | Économie | G |
| 166 | Diplomatie européenne | Diplomatie | G |
| 167 | Partie témoin Québec 1608 | Colonisation | R |
| 168 | Effectifs historiques | Armées | G, données |
| 169 | Marchés (grains, bois, draps) | Économie | G |
| 170 | Bourse, comparaison des édits | Interface | A |
| 171 | Cours d'Europe | Diplomatie | R, fondu dans 166 |
| 172 | Chancellerie | Interface | A |
| 173 | Gouvernement des puissances | Gouvernement | R |
| 174 | Conseil du royaume (écran) | Interface | A |
| 180 à 185 | Paysages, territoires, littoral, atmosphère, terres, échelles | Carte (dessin) | A |
| 186 | Commissions d'armée | Compagnie | R |
| 187 | Officiers | Compagnie | G |
| 188 | Carrière | Compagnie | G |
| 189 | Chartes maritimes | Compagnie | R, plus tard |
| 190 | Salon du capitaine (écran) | Interface | A |
| 191 | Capitaines, lieutenants, succession | Compagnie | R |
| 192 | Flotte privée | Compagnie | R, plus tard |
| 193 | Lettre de gouvernement | Compagnie | R, « tenir un fief » |
| 194 | Table à quatre volets (écran) | Interface | A |
| 195 | Maisons, famille | Compagnie | R, un héritier |
| 196 | Maisons rivales | Compagnie | R |
| 197 | Mandats de conquête | Compagnie | R, « tenir un fief » |
| 198 | Actions et dividendes | Compagnie | A |
| 199 | Conseil de la compagnie (écran) | Interface | A |
| 200 | Affaires et intrigues | Compagnie | A |
| 201 | Ambassades | Compagnie | A |
| 202 | Place marchande, banques | Compagnie | A |
| 203 | Conseil à quatre commissions (écran) | Interface | A |
| 204 | Escadres privées | Compagnie | R, plus tard |
| 205 | Gouvernement des provinces tenues | Compagnie | R, « tenir un fief » |
| 206 | Ligues | Compagnie | A |
| 207 | Crises et ultimatums | Compagnie | A |
| 208 | Chambres VII (écran) | Interface | A |
| 209 | Succursales | Compagnie | R, plus tard |
| 210 | Lignes de fret | Compagnie | R, plus tard |
| 211 | Dissidences | Compagnie | A |
| 212 | Empires des maisons rivales | Compagnie | R, plus tard |
| 213 | Chambres VIII (écran) | Interface | A |
| 214 | Privilèges | Compagnie | R, plus tard |
| 215 | Commandements délégués | Compagnie | R |
| 216 | Banquiers | Compagnie | A (un prêt simple à la place) |
| 217 | Institutions, pavillon | Compagnie | A (les couleurs passent à la création) |
| 218 | Chambres IX (écran) | Interface | A |
| 219 | Dossiers de campagne | Compagnie | A |
| 220 | Coalitions | Compagnie | A |
| 221 | Partis de la maison | Compagnie | A |
| 222 | Lien avec une couronne | Compagnie | G |
| 223 | Chambres X (écran) | Interface | A |
| 224 | Traditions des régiments | Compagnie | G |
| 225 | Guerres privées | Compagnie | A |
| 226 | Gouverneurs et assemblées | Compagnie | R, « tenir un fief » |
| 227 | Ambitions | Compagnie | R |
| 228 | Chambres XI (écran) | Interface | A |
| 229 | Administrations régionales | Compagnie | R, plus tard |
| 230 | Traités de la compagnie | Compagnie | A |
| 231 | Chambres XII (écran) | Interface | A |
| 232 | Carte des compagnies (écran) | Interface | A |
| 233 | Compagnies libres : création, contrats, renom | Compagnie | R, cœur du mode principal |

Remarque pour le fil C : les blocs 218 et 222 ne sont pas des données de puissances. 218 est un écran de la compagnie et 222 la règle du lien avec une couronne. Les puissances et leurs couleurs viennent de 100, 101 et 102.

## 4. Blocs en doublon et fusions proposées

**Les « conseils » (174, 199, 203, 231).** Ce ne sont pas quatre versions d'un même écran mais deux écrans différents, empilés par ajouts successifs :
- 174 est le conseil d'une **couronne** (vue du bloc 173). Avec 151, 170 et 172, il fait quatre fenêtres de gouvernement. Côté Godot, `conseil.gd` (1 388 lignes), `couronnes.gd` et `royaume210.gd` les redoublent. Fusion : **un écran de gouvernement à 4 boutons** (fil F) qui lit les règles 173, 169 et 166.
- 199, 203 et 231 sont le conseil de la **compagnie**, versions V, VI et XII. 203 est l'aiguilleur : il choisit la page selon la rubrique.

**Les « chambres » (208, 213, 218, 223, 228, et 231).** Ce sont les pages de 203, une par lot d'ajouts (`chambres7` à `chambres12`). Aucune règle n'y vit : uniquement des boutons qui appellent les blocs de règles voisins.

Fusion pour la compagnie : **un seul écran « Compagnie » dans Godot, à quatre rubriques** (Troupe, Contrats, Caisse, Renom), décrit par une table de données. Les onze blocs d'écran (190, 194, 199, 203, 208, 213, 218, 223, 228, 231, 232) ne sont pas portés. Si les abandons de la partie 2 sont acceptés, il reste une dizaine de règles à afficher au lieu d'une quarantaine.

**Autres doublons relevés.**
- Trois catalogues de lieux dans Godot (`lieux180.gd`, `royaume210.gd`, `europe240.gd`) : un seul fichier de lieux (fil C).
- Deux systèmes de forts : forts du génie (123) et niveaux de fort de la V210. Garder les trois niveaux de la V210, y ranger le fort du génie.
- Deux systèmes de sièges : villes principales (034, 043, 050) et sites secondaires (V190). Une seule règle à terme, celle des sites secondaires pour les petits lieux, les quatre choix pour les places.
- Trois couches de diplomatie : 021, 077 et 087 (héritées), 166, 171. Garder 166 comme base.
- Deux conseils politiques : 086 avec 102, et 173. Garder 173.
- Scripts Godot numérotés à fusionner en scripts stables (`atlas240`, `fronts220`, `ligne230`, `carte160`, `volet160`, `places190`, `missions200`, `commandement150`, `portraits120`, `reprise119`, `bourgs180`, `pilote180`, `champ07`, `regiment04`, `revue_directe04`).

## 5. Décisions pour Baptiste

1. **Alléger la couche compagnie.** Garder le cœur (création, contrats, renom, solde, officiers, carrière, lien avec une couronne) et abandonner la finance et la politique privée (actions, bourse, banquiers, intrigues, ligues, crises, coalitions, partis, institutions). Recommandé : oui, c'est l'esprit Mount & Blade et « profond mais simple ».
2. **Compagnie maritime et établissements privés** (chartes, flotte, lignes, succursales) : reportés après la mer et le commerce, en un seul chantier. Recommandé : oui.
3. **Anciennes archives du jeu navigateur** (M5) : ne pas les relire dans le nouveau jeu. Les sauvegardes Godot F5 actuelles contiennent l'état de l'ancien moteur : elles ne seront pas rechargeables non plus une fois les règles portées, sauf à écrire un convertisseur. Recommandé : pas de convertisseur, repartir de sauvegardes neuves à la première version jouable.
4. **Religion** : rien avant la première version. Recommandé : oui.
5. **Règles simples ou complètes** (bloc 090) : une seule règle. Recommandé : oui.
6. **Agents, ruses, embuscades, bagages, bataille partagée à lieutenants** : abandonnés pour l'instant. Recommandé : oui.

## 6. Chantiers de la vague 2, dans l'ordre

Chaque chantier est un fil, une PR, dans `jeu/simulation/<domaine>.gd` avec ses tests sur les références des fils D et E. Les rangs égaux peuvent avancer en même temps.

| Rang | Chantier | Contenu | Attend |
|---|---|---|---|
| 1 | Temps et calendrier | calendrier, saisons, ordre des clôtures | A2 |
| 2 | Carte et données | chargement des fichiers du fil C, graphe des routes, catalogue unique des lieux | A2, C |
| 3 | Marche | itinéraire, vitesses, marche forcée, fatigue, halte | 1, 2, D |
| 4 | Ravitaillement et attrition | vivres, achat en ville, dépôt, vivres locaux, vision simple | 3, D |
| 5 | Économie et troupe | solde, entretien, impôt, levées, effectifs, moral, journal | 1, 2, D |
| 6 | Compagnie | création (nom, couleurs, lieu de départ), contrats dans les villes et villages, renom, officier, carrière ; état de guerre entre couronnes et IA minimale pour qu'il y ait des employeurs | 3, 5 |
| 7 | Bataille Pike & Shot | moteur, résolution automatique, instance séparée, expérience des régiments | 5, E |
| 8 | Écrans | carte à 11 boutons puis écran « Compagnie », avec captures | F, 6 |
| en continu | Fusion des scripts numérotés | un script par sujet, à mesure que les domaines passent | A1 |

Suite proposée (vague 3 et après) : sièges et contrôle des provinces, lignes d'approvisionnement et missions des généraux, diplomatie complète et mode couronne (gouvernement, buts, marchés), puis mer, colonisation, commerce, nations amérindiennes, compagnie marchande, et enfin multijoueur sur serveur.

## 7. Vérification

Les 41 mécaniques de `PARITE-V101.md` sont citées par leur numéro (M1 à M41) dans la partie 2. Les 100 blocs numérotés de 100 à 233 présents dans `src/campagne` sont listés dans la partie 3. Limite : les verdicts reposent sur les en-têtes des blocs, les notes de version et les adaptateurs, pas sur une relecture ligne à ligne des blocs 057 et 058 ; les fils D et E préciseront les règles du socle et de la bataille.
