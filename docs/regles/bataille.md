# Bataille Pike & Shot : cahier des règles

Ce cahier décrit ce que calcule la bataille terrestre de l'ancien jeu navigateur, pour la porter dans `jeu/simulation/` (Godot).
Il ne parle que des règles. Le dessin (figurines, fumée à l'écran, sons, interface) et l'IA n'y sont pas.

- Valeurs de référence : [bataille.json](../../jeu/tests/references/bataille.json) (81 cas, un par règle) et
  [bataille-mini.json](../../jeu/tests/references/bataille-mini.json) (3 batailles complètes, 20 graines chacune).
- Outils : `node outils/regles/bataille.cjs` et `node outils/regles/bataille-mini.cjs` (ajouter `--verifier` pour comparer sans écrire).
  Ils font tourner les blocs de `src/bataille` tels quels sous Node, **sans Chromium**.
- Suite du travail, limites et bizarreries à trancher : [bataille-portage.md](bataille-portage.md).

Dans les cas de référence, l'identifiant du cas est donné entre parenthèses, par exemple (`tir-salve-generale`).

## 1. Cadre

| Sujet | Règle |
|---|---|
| Unités | mètres, secondes, radians. x vers l'est, y vers le sud (nord en haut). Angle 0 = est, −π/2 = nord. |
| Camps | camp 0 déployé au sud, il regarde le nord ; camp 1 au nord, il regarde le sud. |
| Temps | pas fixes. Les références utilisent 0,1 s. |
| Hasard | l'ancien jeu tire au sort sans graine. Les références fixent le tirage à 0,5 (cas unitaires) ou le remplacent par une suite à graine (mini-batailles). |
| Échelle | les valeurs sont celles de la taille 1 de l'ancien jeu (facteur d'échelle 1). |

### Le carré

Un régiment n'agit jamais en bloc : il est découpé en **carrés de 16 m sur 16 m**, que l'on commande un à un. Chaque carré a ses
hommes, son moral, sa fatigue, son ordre. Le régiment reste un tout pour la campagne (ses pertes sont la somme de ses carrés).

- Dix carrés par régiment, cinq de front sur deux rangs. Colonnes dans l'ordre 0, −1, +1, −2, +2 (pas de 16,64 m), second rang 20 m derrière.
- Artillerie : une pièce par carré (4 pièces pour les canons légers, 3 pour les lourds), en ligne, pas de 28,3 m.
- Compagnie franche : 3 carrés.
- Tercio : les quatre carrés des colonnes ±2 sont des mousquetaires, les six autres des piquiers. Chaque carré prend les
  valeurs de combat de son arme (piquiers ou mousquetaires) mais garde le moral (115), la vitesse et la rotation du tercio.
- La profondeur d'un carré diminue avec ses pertes : `profondeur = 16 × (0,45 + 0,55 × effectif restant)`.
- Deux carrés ne se superposent pas : ennemis, ils se repoussent au contact ; amis, seulement à l'arrêt et en douceur.

### Types de régiment

La table complète (effectifs, vitesse, attaque, défense, moral, charge, tir) est dans `bataille.json`, champ `types`. Résumé :

| Clé | Nom | Genre | Hommes (régiment / carré) | Att. | Déf. | Moral | Charge | Tir (portée m, dégâts, rechargement s, rangs) |
|---|---|---|---|---|---|---|---|---|
| piquiers | Piquiers | infanterie | 1 200 / 120 | 7 | 1,45 | 100 | 1,05 | piques |
| mousquet | Mousquetaires | infanterie | 1 200 / 120 | 4 | 0,8 | 90 | 1 | mousquet 170, 9, 9, 6 |
| arquebuse | Arquebusiers | infanterie | 1 200 / 120 | 4,5 | 0,8 | 85 | 1 | arquebuse 120, 7, 6,5, 5 |
| tercio | Tercio | infanterie mixte | 1 500 / 150 | selon le carré | | 115 | | piques au centre, mousquets aux angles |
| enfants | Enfants perdus | tirailleurs | 600 / 60 | 3,5 | 0,65 | 80 | 1 | mousquet 150, 6, 5, 1 |
| cuirass | Cuirassiers | cavalerie | 500 / 50 | 10 | 1,35 | 105 | 2 | pistolet 40, 5, 12 |
| reitres | Reîtres | cavalerie | 500 / 50 | 8 | 1,1 | 95 | 1,6 | pistolet 40, 6, 10, caracole |
| chevleg | Chevau-légers | cavalerie | 600 / 60 | 9,5 | 0,95 | 100 | 2,4 | aucun |
| dragons | Dragons | cavalerie légère | 600 / 60 | 5,5 | 0,9 | 90 | 1,3 | mousquet 140, 7, 8, 3, pied à terre |
| canleg | Canons légers | artillerie | 48 / 12 | 2 | 0,7 | 85 | 1 | boulet 600, 14, 12 ; mitraille 190, 22 |
| canlourd | Canons lourds | artillerie | 64 / 21,3 | 2 | 0,8 | 90 | 1 | boulet 900, 22, 20 ; mitraille 220, 30 |
| guerriers | Guerriers amérindiens | tirailleurs | 600 / 60 | 7,5 | 0,85 | 95 | 1,4 | arc 140, 5, 2,6 ; forêt |
| tireurs | Tireurs amérindiens | tirailleurs | 600 / 60 | 6 | 0,8 | 90 | 1,2 | fusil de traite 160, 7, 7, 1 ; forêt |
| cgarn, cpresidio | Compagnies de garnison, de presidio | infanterie | 240 / 24 | 4,5 et 5,5 | 0,9 et 1,05 | 95 et 110 | 1 | mousquet |
| milice | Milice bourgeoise | infanterie | 120 / 12 | 4 | 0,8 | 70 | 1 | arquebuse |
| cfranche | Compagnie franche | infanterie | 120 / 40 | 5 | 0,9 | 95 | 1 | mousquet |

Chaque type a un **effectif d'origine** (`m0` : 600 pour la ligne et les compagnies de place, 750 pour le tercio, 300 pour la milice,
180 pour la compagnie franche, 300 ou 250 pour la cavalerie et les tirailleurs, 12 et 16 pour les batteries) et un **facteur d'effectif** (2 pour les régiments de 1607, 4 pour l'artillerie,
0,4 pour les compagnies de place, 2/3 pour la compagnie franche). L'effectif réel est `m0 × facteur`. Toutes les formules
de pertes sont écrites en « hommes d'origine » : c'est un héritage de l'ancien jeu, voir la proposition de simplification
dans [bataille-portage.md](bataille-portage.md).

## 2. Pertes et moral

`pertes(carré, X)` retire `X` hommes d'origine : le carré perd la fraction `X / m0` de son effectif plein.
Exemple : 10 hommes d'origine sur un carré de mousquetaires (m0 = 600, 120 hommes) = 2 hommes (`pertes-mousquetaires`).

Avant de s'appliquer, `X` passe par ces multiplicateurs, dans cet ordre :

1. **Déroute** : ×0,6 si le carré est déjà en déroute (réglage « fuite »), pour tous les types de 1607 **sauf les chevau-légers** (oubli du bloc 035 : ils n'ont aucun des champs qui marquent un type Pike & Shot). Les étapes 3 et la cohésion ne s'appliquent alors pas (`pertes-en-deroute`).
2. **Corps à corps** : multiplicateur de mêlée (section 3) si le coup vient d'un corps à corps.
3. **Fatigue et doctrine du défenseur** : `X / (1 − 0,2 × fatigue)`, et encore `/ 1,15` pour un carré de piquiers ou de tercio arrêté au contact (`pertes-fatigue`, `melee-mousquetaires-piquiers`).
4. **Ordres de combat** (mêlée seulement) : attaquant « pousser » ×1,18, « repli » ×0,65 ; défenseur « tenir » ×0,7, « pousser » ×1,15, « repli » ×0,85 (`melee-ordre-pousser`, `melee-ordre-repli`).

Puis :

- `hommes −= X / m0 × effectif plein du carré`. À zéro, le carré est détruit.
- `moral −= X / m0 × 90 × k_cohésion`, avec `k_cohésion = 1,5 − cohésion / 100` borné entre 0,6 et 1,2, et encore ×0,9 si au moins
  deux carrés amis en état de combattre sont à moins de 30,4 m (`pertes-soutien`).
  Cohésion : tercio 72, piquiers 66, cuirassiers 62, guerriers et tireurs amérindiens 40, les autres 50.
- **Déroute** si le moral tombe à 0 ou si l'effectif passe sous 15 % (`deroute-par-moral`, `deroute-par-effectif`).

Autres mouvements du moral :

| Cause | Effet |
|---|---|
| Un carré ami part en déroute à moins de 190 m | −0,8 |
| Au contact de l'ennemi | −0,12 par seconde |
| Ni au contact ni sous le feu (1,5 s après un coup reçu) | +0,8 par seconde, jusqu'au moral du type (`moral-recuperation`) |
| Attaqué de flanc ou de dos | −1,5 ou −3,25 par seconde (section 3) |
| Chargé | −3 × (bonus de charge − 1) par seconde, tant que dure l'élan |
| Salve, boulet, mitraille | choc moral (sections 4 et 5) |

### Déroute, fuite, ralliement

Le carré en déroute perd son ordre, son moral tombe à 0, il fait demi-tour sur place puis fuit vers son bord de carte
(vitesse × 1,55 × 1,1), en s'écartant de l'ennemi le plus proche s'il est à moins de 250 m. Frappé, il subit ×2,2 en mêlée (et ×0,6 de « fuite »).
Il se rallie **une seule fois** : après 14 s de fuite, si l'ennemi le plus proche est à plus de 420 m et s'il lui reste plus de 30 % de son
effectif, il revient au combat avec 40 % de son moral (`fuite-et-ralliement`). S'il dépasse le bord de 80 m, il a quitté le champ.

### Fatigue

Chaque carré a une fatigue de 0 à 1 : jusqu'à −30 % d'attaque et −20 % de défense.

- Au contact : pleine en 216 s (308,6 s pour les piquiers et le tercio, qui tiennent mieux).
- En courant : pleine en 300 s.
- Sinon elle retombe, de 1 à 0 en 40 s.

Cas : `melee-dix-secondes`, `melee-fatigue`, `pertes-fatigue`.

## 3. Corps à corps

Deux carrés ennemis sont au contact quand leurs rectangles se touchent à 5 m près. Chaque seconde, un carré `A` inflige à chacun
de ses `n` contacts `E` :

```
X = attaque(A) × (1 − 0,3 × fatigue(A)) × 0,42 × √(effectif restant de A) × élan / n × flanc
      × 2,2 si E est en déroute
      × 1,1 si A est sur une colline
      × 0,5 si A est de la cavalerie (pas des dragons), E de l'infanterie, attaquée de face, pas en déroute
      / défense(E) / (1,25 si E est sur une colline) / robustesse(E)
      × multiplicateur de mêlée
```

**Flanc** : angle entre la direction de l'attaquant et le front du défenseur. Moins de 1,0 rad : face (×1). Moins de 2,25 rad :
flanc (×1,6, et 1,5 de moral par seconde). Au-delà : dos (×2,3, et 3,25 de moral par seconde). Un hérisson formé n'a ni flanc ni dos.
Cas : `melee-flanc`, `melee-dos`, `melee-cavalerie-flanc`.

**Élan de charge** : un carré qui entre au contact après avoir bougé, si son type a un bonus de charge, frappe avec ce bonus :
4 s avec le bonus entier s'il courait, 2 s avec 40 % du bonus s'il marchait (`charge-elan`, `melee-cavalerie-charge`).

**Multiplicateur de mêlée** (Pike & Shot) :

| Situation | Effet | Cas |
|---|---|---|
| Cavalerie contre des piques de face (sans hérisson) | ×0,5, élan perdu, le cavalier perd 1,2 de moral par seconde | `melee-cavalerie-piques-face` |
| Cavalerie contre un hérisson formé (piquiers ou n'importe quel carré d'un tercio) | ×0,3, élan perdu, 4,7 de moral par seconde | `melee-cavalerie-herisson`, `melee-cavalerie-angle-tercio-herisson` |
| Hérisson en formation (h entre 0 et 1) | interpolation : `(valeur sans hérisson) × (1 − h) + 0,3 × h` ; moral `1,2 + 3,5 × h` | |
| Piquiers contre cavalerie, de face | ×1,6 | `melee-piques-cavalerie` |
| Piquiers en hérisson contre cavalerie | ×1,6 × (1 + 1,4 × h), soit ×3,84 formé | `melee-herisson-cavalerie` |
| Cavalerie contre dragons pied à terre, de face | ×0,7 | `melee-cavalerie-dragons-a-pied` |
| Défenseur retranché, attaqué de face (moins de 1,25 rad) | ×(1 − 0,3 × avancement) ; élan perdu si l'ouvrage est à plus de moitié et l'attaquant à moins de 1,0 rad de son front | `melee-retranchement`, `melee-charge-retranchement` |
| Guerriers ou tireurs amérindiens en forêt | ×1,35 quand ils frappent, ×0,75 quand on les frappe | `melee-foret-guerriers`, `melee-contre-guerriers-foret` |

**Choc contre les piques** : à l'instant où un carré de cavalerie entre au contact de piques de face ou d'un hérisson, il perd
`(4 + 10 × h)` hommes d'origine (moitié contre un carré de mousquetaires de tercio) et `4 + 8 × h` de moral
(`choc-cavalerie-piques`, `choc-cavalerie-herisson`).

Au contact, un carré pivote lentement vers son premier adversaire (un quart de sa vitesse de rotation) et ne tire plus.

## 4. Tir des armes à feu

Mousquet, arquebuse, pistolet, fusil de traite. Trois modes de feu par carré :

- **Contremarche** (par défaut) : un rang tire à la fois. Un tir toutes les `rechargement / rangs` secondes, chacun vaut `1 / rangs` de la salve.
- **Salve générale** : tous les rangs d'un coup, précision ×1,15, gros choc moral, puis rechargement `1,5 × rechargement`.
  Passer de la contremarche à la salve juste après un tir impose d'abord `0,6 × rechargement`.
- **Feu retenu** : le carré reste chargé et ne tire pas (`tir-feu-retenu`).

Les armes à un seul rang (enfants perdus, tireurs amérindiens) tirent toujours en salve (précision ×1,15, choc 14, nuage de salve), mais
rechargent en un seul `rechargement` (pas ×1,5). Les pistolets tirent tout le carré d'un coup, sans le ×1,15 ni le ×1,5, avec un choc de 2,5.
Écart aléatoire du rechargement : ±10 % (salve), ±15 % (contremarche).

### Qui peut tirer

- Pas au contact, pas en déroute, arme rechargée.
- L'infanterie ne tire pas en marchant (`tir-en-marche`). Tirailleurs et pistolets oui, précision ×0,6 (`tir-enfants-perdus-en-marche`).
- Dragons : seulement pied à terre (`tir-dragons-a-cheval`). Mousquetaires d'un tercio en hérisson : abrités, ils ne tirent plus.
- Artillerie : immobile depuis 3 s (`canon-en-batterie`).

### Choix de la cible

Ennemi vivant à portée (`distance − largeur de la cible / 3 ≤ portée`), dans l'angle de tir (±1,2 rad pour l'infanterie, ±0,45 rad
pour l'artillerie, tout autour pour tirailleurs et cavalerie). Sont écartés : une cible engagée en mêlée contre un ami (`tir-melee-amie`),
des guerriers amérindiens en forêt à plus de 90 m qui ne tirent pas et ne se battent pas (`tir-guerriers-caches`).
La plus proche d'abord ; la fumée sur la cible (+80 % de distance apparente), la déroute (+60 %) l'éloignent ; la cible d'un ordre
d'attaque est préférée (×0,3). Parmi les quatre meilleures, la première dont la **ligne de tir est libre** : un carré ami sur la ligne
bloque le tir (`tir-ami-sur-la-ligne`), sauf pour un canon sur une colline tirant par-dessus des amis en contrebas. Sans cible, nouvel essai 0,5 s plus tard.

### Le tir

Avec `q = distance utile / portée` (0 à 1) et `fumée` = densité moyenne sur la ligne de tir (0 à 1) :

```
précision = (1,3 − 1,05 × q) × (1 − 0,55 × fumée) × (1,15 si salve générale)
            × 0,6 si le tireur marche × 0,65 si la cible est en tirailleurs × 1,1 si la cible est montée
dégâts    = dégâts de l'arme × 6 × √(effectif restant) × part × précision × (0,75 pour les dragons)
choc      = (14 en salve, 2,5 au pistolet, 0,6 par rang en contremarche) × (1,6 − 1,2 × q) × √(effectif restant) × (1 − 0,4 × fumée)
```

`part` vaut 1 en salve, `1 / rangs` en contremarche. La balle arrive après `0,05 + distance / 1100` s.

### L'impact

```
X = dégâts / défense(cible) / √robustesse(cible)
    × 0,85 si la cible est sur une colline
    × (1 − 0,55 × avancement) si elle est retranchée et tirée de face
    × 0,55 si ce sont des guerriers amérindiens en forêt
    × (1 + 0,3 × hérisson)
moral −= choc × (1 − 0,4 × avancement du retranchement, de face) × 1,15 si cavalerie × 0,6 si guerriers en forêt
```

`X` passe ensuite par `pertes` (section 2). Cas : tous les `tir-*`, en particulier `tir-contremarche-mi-portee`, `tir-salve-generale`,
`tir-fumee`, `tir-sur-retranchement`, `tir-sur-herisson`.

### L'arc des guerriers amérindiens

Ce n'est pas une arme à feu : il garde l'ancienne règle des traits. Tir sur l'ennemi le plus proche à portée, sans ligne de vue ni fumée :
`dégâts = 5 × 2 × √(effectif restant)`, rechargement 2,6 s ±15 %, vol `0,35 + distance / 500` s. À l'impact :
`X = dégâts × 0,5 / défense × (0,8 colline) × (0,7 tirailleurs) × (0,55 guerriers en forêt) × (1 − 0,55 × retranchement de face)`,
et 0,35 de moral. Cas : `tir-arc`.

Les traits de l'arc (doctrine « mobilité » des guerriers) retirent 0,3 de moral de plus à chaque tir qui porte. Les armes à feu des
autres types « mobilité » (enfants perdus, dragons, tireurs) n'ont pas ce bonus : la règle Pike & Shot remplace l'ancienne à l'impact.

### Fumée

Chaque tir laisse un nuage devant le carré : rayon 9 m et densité 0,35 en contremarche, pour une salve deux nuages de 14 m et 0,75 à 8 m l'un de l'autre, qui se fondent en un seul (densité 1),
9 m et 0,3 au pistolet, 22 m et 0,85 pour un boulet, 24 m et 0,9 pour la mitraille. Un nuage dure 22 à 40 s, dérive avec le vent
(1,5 à 3,5 m/s, direction tirée au début, qui tourne lentement), grossit jusqu'à trois fois son rayon et s'éclaircit
(`densité × e^(−2,4 × dt / durée)`). Un nouveau tir au même endroit épaissit le nuage récent au lieu d'en créer un autre. 500 nuages au plus.

Densité en un point : somme de `densité × (1 − (distance / rayon)²)` des nuages qui le couvrent, plafonnée à 1.
Sur une ligne de tir : moyenne de 1 à 7 points de la ligne, × 1,6, plafonnée à 1.

## 5. Artillerie

Une pièce tire à **mitraille** si la cible est sous la portée de mitraille, sinon à **boulet**.

**Boulet** (`canon-boulet-enfilade`, `canon-boulet-entre-deux-rebonds`, `canon-lourd-boulet`). Visée avec une erreur de ±0,0175 rad
(doublée dans la fumée) et de ±12 m en portée. Le boulet touche terre à la distance `D` de la cible, puis rebondit à `D + 65` et
`D + 120` m ; sa course s'arrête à `D + 150` m, ou à 1,15 fois la portée. Il n'est à hauteur d'homme que sur trois tronçons :
de `0,35 × D` à `D + 12`, de `D + 50` à `D + 85`, de `D + 110` à la fin. Tout carré ennemi sur la ligne (à une demi-largeur + 1,5 m près)
dans un de ces tronçons est touché, du plus proche au plus lointain :

```
X = dégâts × 1,1 × énergie × profondeur × (1 − 0,5 × retranchement de face) × 0,6 si guerriers en forêt
moral −= 3 × énergie × (1 − 0,4 × retranchement de face)
énergie : 1 au premier carré, × 0,72 après chaque carré, arrêt sous 0,15
profondeur : piques 1,35 ; infanterie 1 ; cavalerie 0,9 ; cavalerie légère 0,7 ; artillerie 0,5 ; tirailleurs 0,4
             × (profondeur du carré / 16, bornée entre 0,6 et 1,8) × (1 + 0,9 × hérisson)
```

Rechargement ±10 %, vol `0,12 + D / 450` s.

**Mitraille** (`canon-mitraille`). Cône de ±0,12 rad jusqu'à 1,05 fois la portée de mitraille. Chaque carré ennemi dans le cône :

```
f = 1 − 0,65 × distance / (1,05 × portée de mitraille) (au moins 0,15)
X = dégâts de mitraille × 1,5 × f × (0,6 tirailleurs, 1,1 cavalerie) × (1 − 0,45 × retranchement de face)
    × 0,6 si guerriers en forêt × (1 + 0,3 × hérisson)
moral −= 5 × f × (1 − 0,4 × retranchement de face)
```

Rechargement : 0,8 fois celui du boulet.

## 6. Formations et ordres propres à l'époque

**Hérisson** (piquiers, tercio entier). Ordre donné à l'arrêt : 4 s pour se former (5 s pour un tercio, 2,5 fois plus long au contact),
2 s pour se rompre (`herisson-formation`). Tant qu'il est demandé ou formé à plus de 5 %, le carré ne bouge plus. Formé : pas de flanc,
la cavalerie s'y brise (section 3), mais +30 % de pertes au tir et à la mitraille et presque le double au boulet. Rompu par la déroute.

**Retranchement** (infanterie, tirailleurs, artillerie). Un carré immobile, hors contact, creuse un ouvrage devant lui (13 m devant son
centre, largeur 20 m) en 38 s à plein effectif (`38 × (0,6 + 0,4 / max(0,3 ; effectif restant))`, artillerie ×0,8). Bouger ou se battre arrête le
travail ; l'ouvrage reste. Tout carré arrêté juste derrière un ouvrage avancé à 25 % au moins, tourné dans le même sens, en profite :
de face seulement (`retranchement-creuser`).

**Dragons.** À cheval ils se déplacent et ne tirent pas. Après 3 s d'arrêt ils mettent pied à terre et tirent ; il leur faut 2 s pour
remonter quand ils reçoivent un ordre de marche. Sur ordre d'attaque ils s'arrêtent à 85 % de leur portée (`dragons-pied-a-terre`).

**Caracole** (reîtres par défaut, cuirassiers sur ordre). Sur ordre d'attaque, le carré approche au trot jusqu'à 85 % de la portée du
pistolet, s'arrête et tire (4 s au plus), fait demi-tour jusqu'à 70 m au-delà de sa portée, recharge, et recommence quand il reste
moins d'une seconde de rechargement. Il ne vient pas au contact (`caracole`).

**Ordre d'attaque des tireurs.** Infanterie et tirailleurs à arme à feu, sans l'option « courir » et sans feu retenu, s'arrêtent à 60 % de leur portée
et tirent ; avec « courir », ils chargent à l'arme blanche. L'artillerie s'arrête toujours à 90 % de sa portée.

**Tenir, pousser, repli** : multiplicateurs de la section 2. Leurs effets de déplacement ne sont pas dans les références, voir
[bataille-portage.md](bataille-portage.md).

## 7. Terrain et déplacement

| Terrain | Effet |
|---|---|
| Colline (rayon utile 0,8 fois son rayon) | vitesse ×0,85 ; attaque ×1,1 ; défense ×1,25 en mêlée ; −15 % de pertes au tir (−20 % à l'arc) ; un canon y tire par-dessus ses troupes |
| Forêt | vitesse ×0,55 (×0,88 pour les guerriers et tireurs amérindiens) ; bonus des guerriers amérindiens : ×1,35 en attaque, ×0,75 en défense, ×0,55 au tir reçu, invisibles à plus de 90 m |

Vitesse : celle du type, ×1,55 en courant. Accélération : la vitesse du type en 1,2 s pour l'infanterie, 0,8 s pour les tirailleurs,
2 s pour la cavalerie ; freinage 1,6 fois plus fort. Un carré avance en tournant et ralentit dans les virages ; il ne pivote sur place
que pour un demi-tour.

## 8. Fin de bataille

Règle de base, celle des références : la bataille s'arrête dès qu'un camp n'a plus aucun carré en état de combattre (ni détruit ni en
déroute). L'ancien jeu y ajoute une déroute générale et une poursuite, décrites dans [bataille-portage.md](bataille-portage.md).

## 9. Lien avec la campagne

- La campagne envoie pour chaque régiment son type, son effectif et quatre multiplicateurs (attaque, défense, moral, vitesse)
  calculés par elle : général, moral de l'armée, fatigue de marche, murs. La bataille les applique au type du régiment avant le découpage.
- Au retour, l'effectif du régiment est la somme de ses carrés : un carré encore en déroute compte pour 85 % de ses hommes, un carré
  sorti du champ pour zéro (le code prévoyait 70 %, voir les bizarreries dans [bataille-portage.md](bataille-portage.md)).
- Les deux tables d'effectifs (bataille et campagne) doivent rester identiques.

## 10. Ce qui est antique et ne se reprend pas

Les types de régiment de l'Antiquité (bloc `002`, première moitié de la table), l'équipement romain (bloc `005`), les éléphants
(peur, pertes divisées, effectif à part), les doctrines « bloc compact » et « harcèlement » des peuples antiques, les régiments
légendaires (bloc `019`), les noms de peuples et de couleurs antiques. Dans le bloc `025`, seules restent utiles : la cohésion,
la fatigue, la tenue des piques au contact (+15 %) et le 0,3 de moral des traits de l'arc. Du bloc `019`, seule
la ligne qui donne son tireur à chaque projectile compte pour les règles. Les codes de doctrine de l'ancien jeu (`gre`, `car`) deviennent
`defense` et `mobilite` dans les références.
