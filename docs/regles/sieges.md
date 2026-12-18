# Sièges et contrôle des provinces

Cahier du domaine `sieges` (vague 3, fil S). Règles pures : `jeu/simulation/sieges_regles.gd` ; domaine branché dans la partie : `jeu/simulation/sieges.gd` (temps 2). Références : `jeu/tests/references/sieges.json` (16 règles, 178 cas), produites par `node outils/regles/sieges.cjs` (`--verifier` pour contrôler). Test : `jeu/tests/test_sieges.gd`.

## D'où viennent les valeurs

- **Sites secondaires et phases** (mode `code`) : le moteur V190 à V220, `jeu/outils/controle190.cjs`, tourne tel quel dans un bac à sable Node, sur le vrai catalogue de 551 lieux (`lieux180.gd`, `royaume210.gd`) et la vraie projection (bloc 008b). Seuls l'état de la partie, les guerres et les armées sont simulés.
- **Places** : constantes et durées de chantier lues dans les blocs 043, 045, 050, 058, 075 (mode `code`). La journée de siège, l'assaut, la mine et la reddition négociée sont des empilements de couches dans l'ancien `daily` et l'ancien `odds` : la formule est recopiée dans le script de référence, couche par couche, dans l'ordre de l'ancien jeu (mode `formule`).
- **Forts du génie** (mode `code`) : table `FK` et `ftCost` du bloc 123.

## Une seule règle

Deux familles de lieux, deux façons de les prendre, sans recouvrement :

| Lieu | Comment il tombe |
|---|---|
| Site secondaire : fort (niveau I à III), passage, bourg, village, domaine | Durée fixe, à condition d'être plus nombreux sur place que la garnison, les défenseurs et l'appui |
| Place (ville de campagne de `lieux.json`, taille 0 à 3) | Siège à quatre choix : attendre, assaut, travaux, lever ; puis le sort de la ville |

## Sites secondaires

| Genre | Poids | Garnison | Jours pour le prendre |
|---|---:|---:|---:|
| Ville de campagne | 6 | sa garnison réelle | siège de place |
| Fort niveau n (1 à 3) | 4 | 50 + 100 n (+100 avec réserve) | 4 + 4 n (+4 avec réserve, −2 si isolé) |
| Passage | 2 | 50 | 2 |
| Autre lieu | 1 | 20 | 2 |

- Une armée à l'arrêt ne pèse que sur le site le plus proche, à moins de 4 km. Une armée en marche ne compte pas.
- Chaque jour, le plus nombreux des ennemis (en guerre avec le détenteur, et avec le souverain de la province ou le souverain lui-même) progresse d'un jour s'il dépasse garnison + défenseurs présents + appui. Sinon le siège recule de deux jours, et se lève à zéro.
- Appui d'un site tenu par son souverain : 50 hommes pour un fort relié à un fort voisin (domaine `lignes`), plus 10 par point d'influence amie pour tout site. L'influence compte les armées d'au moins 100 hommes à moins de 18 km (1 point, 2 dès 1 000 hommes, 3 dès 3 000 ; négative pour l'ennemi du souverain), bornée à ±3.
- Le « −2 jours si isolé » ne vaut que pour un fort tenu par son souverain.
- Améliorer un fort : 40 or vers le II, 70 or vers le III. Réserve : 10 or, 100 hommes, trois par pays. Place libre et tenue par le joueur obligatoire.
- La paix rend au souverain les sites occupés ; un investissement sans guerre est levé. La règle s'applique chaque jour à chaque site, avant la pression du jour (`apres_paix`, puis `jour_de_site`).

## Phases d'une province

Poids des sites par pays. « Place » = ville de campagne ou fort.

| Phase | Condition | Surcoût mensuel du souverain |
|---|---|---:|
| Sûre | tout au souverain, aucun siège | 0 |
| Contestée | siège, ou contrôle partagé sans majorité étrangère stricte | 0 |
| Occupée | un pays étranger dépasse 50 % | 1 or |
| Conquise | au moins 75 % pour ce pays, toutes les places à lui, aucun siège | 2 or |

La phase décrit l'occupation militaire. Elle ne cède pas la province : c'est le domaine `diplomatie` qui le fait à la paix.

## Places : les quatre choix

**Attendre.** Besoin : 5, 15, 30, 60 jours selon la taille (×1,3 arrondi si la garnison rationne). Chaque jour : +1 (+0,5 pour un port que l'assiégeant ne bloque pas), +25 % de ce pas avec une contrevallation, puis +0,15 avec les batteries du génie, puis les canons de siège (bloc 093) : +0,2 par batterie (au plus +1), la garnison perd 0,15 % par batterie (au plus 0,6 %), et le feu cumulé ouvre une brèche au bout de 3, 6, 10 ou 16 batteries-jours (siège avancé de 15 % du besoin). Une batterie = un régiment de canons lourds complet (léger : 0,35). Les canons tirent même quand le siège gèle. La garnison enfermée perd 1 % par jour (0,5 % de plus sous les batteries). Si la garnison est plus forte que les assiégeants ×1,2, le siège gèle (seules les batteries avancent). Au bout : la garnison se rend.

**Assaut.** La chance de l'assaillant en rase campagne est corrigée par les murs (1,35 ; 1,5 ; 1,7 ; 1,9 selon la taille), au carré sur la cote : brèche ×0,7 ; échelles ×0,94 ; gabions ×0,88 ; travaux d'approche ×0,8 (pas contre une bourgade) ; canons de siège ×(1 − 0,12 par batterie, plancher 0,7) ; contre-mur des assiégés ×1,2. Une place vide est emportée sans bataille, au prix de 5, 8, 12 ou 18 % des hommes (×0,7 à 1,3, un tirage par régiment). Victoire : la place tombe, la garnison est perdue. Défaite : on recule.

**Travaux.** Contrevallation 4 jours, circonvallation 8 jours (×0,65 avec un général poliorcète, ×1,4 sous 6 régiments, au moins 1). Machines : échelles (2 j, 6 de matériel), gabions (4 j, 12), approches (8 j, 30), batteries (6 j, 20) ; ×1,5 sous 4 régiments, ×0,7 avec un ingénieur. Mine : 5, 7, 9, 12 jours ; à terme, une contre-mine prête la trouve 3 fois sur 4, sinon la garnison 3 fois sur 10, sinon brèche et siège avancé d'un quart du besoin.

**Lever.** Le siège disparaît ; rien n'est gardé.

## Sort de la ville

- **Négocier** (à tout moment, une fois tous les 10 jours) : chance 0,12 + 0,6 × avancement, +0,15 si les assiégeants sont trois fois plus forts, −0,2 pour un port non bloqué, +0,15 avec brèche, +0,08 avec contrevallation, entre 0,05 et 0,95. La garnison sort libre, la ville est épargnée.
- **Piller** à la prise : 15, 30, 60, 120 or ; moral +8 aux armées à moins de 8 km ; les peuples voisins s'en souviennent.
- **Épargner** : les peuples voisins sont rassurés.

## Forts : un seul système à trois niveaux

Les niveaux I, II, III de la V210 donnent la garnison et la durée de siège. Le fort du génie (bloc 123) y est rangé : blockhaus = I, fort à palissade = II, fort bastionné = III. Il donne le chantier d'une armée qui bâtit ou élève le fort, et la défense en bataille à moins de 3 km.

| Niveau | Nom | Chantier à neuf (jours, matériel, or) | Défense |
|---|---|---|---:|
| I | Blockhaus | 6, 8, 0 | ×1,25 |
| II | Fort à palissade | 15, 20, 60 | ×1,5 |
| III | Fort bastionné | 45, 40, 300 | ×2 |

Élever un fort existant : 60 % du matériel et de l'or du niveau d'avant sont déduits, la moitié de ses jours aussi.

## Choix faits

1. **Le souverain remplace « la France ».** L'ancien moteur ne gérait que les provinces françaises. Ici, chaque province a un souverain (son pays de départ), et les règles valent pour tous les pays. Les références sont faites avec la France.
2. **Forts du génie : siège à durée fixe.** Le bloc 123 faisait fondre la garnison d'un fort jour après jour. Un fort de colonie suit désormais la même règle que les forts d'Europe (une seule règle).
3. **Deux prix pour un fort, rangés par usage.** Améliorer une place qu'on tient (ordre de gouvernement) coûte 40 puis 70 or (V210). Une armée qui bâtit sur le terrain paie le chantier du bloc 123. Réversible si Baptiste préfère un seul barème.
4. **Sortie de la garnison** : c'est une bataille ; elle passera par le domaine `bataille` au temps 2, pas par ce domaine. La couche de difficulté de l'ancien jeu (cote ×k quand le joueur attaque, bloc 058) reste aussi au domaine `bataille`.
5. **Références en mode formule.** La journée de siège, l'assaut, la mine et la reddition ne peuvent pas être isolés de l'ancien `daily` et de l'ancien `odds`. Leurs références prouvent la formule recopiée couche par couche, pas l'exécution de l'ancien code : c'est la limite de ces 77 cas.

## À trancher par Baptiste (recommandation suivie en attendant)

- **Les quatre choix pour le joueur seulement, ou aussi pour l'IA ?** Recommandé : les mêmes commandes pour l'IA (fil IA), avec les mêmes règles.
- **Machines.** L'ancien jeu en a quatre plus la mine et deux lignes. Recommandé : les garder toutes dans « Travaux », un bouton par chantier, le détail un clic plus loin.

## Écarté

- Stabilité, population et secours des provinces (V221-V230) : à porter avec l'économie des provinces, plus tard.
- Pertes fiscales des lieux occupés (1 à 3 or par mois) : à brancher sur `economie` au temps 2, avec le surcoût de phase.
- Vivres locaux près des forts et des passages : domaine `lignes`.
- Dessin des sièges, camps et mêlées au pied des murs (034, 036-042) : abandonnés (inventaire).
- Exercices de Normandie et du Cotentin : bancs d'essai de l'ancien jeu.

## Temps 2 : dans la partie

Fait (places, c'est-à-dire les lieux de `lieux.json`) :

- **Maître des lieux** : `Sieges.maitre(monde, lieu)` (le maître de 1607, sauf prise). `Troupes.maitre` le lit, donc la marche, la bataille et les levées voient les prises.
- **Garnisons de place** comme effectif dans `etat.sieges.garnisons`, pas comme armées (règle du bloc 101 : 4 compagnies dans une capitale, 2 dans une ville, 1 dans un bourg ou un fort ; compagnies de presidio pour l'Espagne ; guerriers chez les nations). Une garnison entamée se refait de 1,2 % par jour sans siège.
- **Ouverture** : une armée à l'arrêt dans une place tenue par un pays en guerre avec son camp, sans armée de campagne ennemie sur place, ouvre le siège. Il se lève si l'armée repart ou si la paix est signée. Tant qu'une armée de campagne ennemie de l'assiégeant se tient sur place (secours), le siège attend et les ordres sont refusés : la bataille passe d'abord. Un ordre sans assiégeant sur place est refusé.
- **Attendre** chaque jour selon `jour_de_place`, avec port, gel, contrevallation et batteries prêtes, canons de siège des armées présentes, brèche ; la mine prête se résout avec le hasard de la partie.
- **Commandes** (joueur et ordinateur, mêmes ordres) : `siege_travaux {lieu, chantier}`, `siege_assaut {lieu}`, `siege_lever {lieu}`, `siege_negocier {lieu}` (tous les dix jours), `siege_sort {lieu, sort}` (piller ou épargner, épargner par défaut).
- **Prise** : le maître change, la garnison repart de zéro, le butin du pillage s'ajoute à `etat.sieges.butins` pour l'économie.

Choix provisoires (temps 2) :

- **Assaut contre une garnison** : sans bataille en instance (la garnison n'est pas une armée), la chance de rase campagne est la part des hommes de l'assaillant, corrigée par les murs et les machines prêtes. L'assaillant perd garnison × murs (la moitié s'il l'emporte) ; une garnison qui tient perd 20 %. À remplacer par une bataille contre la garnison quand le domaine `bataille` saura la jouer.
- **Circonvallation** : pas encore proposée, faute d'effet branché (elle renforce l'assiégeant contre l'armée de secours dans la bataille).
- **Chantiers sans matériel** : les machines ne coûtent que des jours (le matériel des armées n'existe pas encore). Pas de général poliorcète ni d'ingénieur avant les généraux.
- Le moral +8 du pillage et l'opinion des peuples voisins attendent leurs domaines.

Reste à faire :

- Sites secondaires (forts, passages, villages de `localites.json`) et phases des provinces dans la partie, avec le fil Lignes (coupure, appui).
- Défenses des assiégés : murer la brèche (6 jours, bloc 058), contre-mur (8 jours, 12 de matériel) et contre-mine (4 jours, 6 de matériel, bloc 075), rationner, incendier les machines par une sortie de nuit, sortie de la garnison.
- Les 16 forts de Normandie, Picardie et Île-de-France manquent dans `localites.json`.
