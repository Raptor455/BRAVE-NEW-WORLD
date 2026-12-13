# Batailles Pike & Shot (Brave New World, 1607-1713)

Contrat commun aux blocs 031 (mécanique), 032 (dessin), 033 (IA et commandes) de `bataille.html`.
Les types de régiment sont dans `002-regles.part` (objet `T`), à la suite des types antiques, qui restent jouables.

## Types (clés T, mêmes clés côté campagne)

| clé | nom | kind | rôle |
|---|---|---|---|
| piquiers | Piquiers | inf | `pike:1` : arrêtent la cavalerie, peuvent former le hérisson |
| mousquet | Mousquetaires | inf | `ranged.gun:'mousquet'`, faibles au corps à corps |
| arquebuse | Arquebusiers | inf | arme plus courte, plus rapide, moins chère |
| tercio | Tercio | inf | `mix` : carrés du centre en piquiers, carrés d'angle (mangas) en mousquetaires |
| enfants | Enfants perdus | skirm | tirailleurs à mousquet en ordre lâche |
| cuirass | Cuirassiers | cav | choc lourd, pistolets (`gun:'pistolet'`), caracole possible |
| reitres | Reîtres | cav | `caracole:1` par défaut |
| chevleg | Chevau-légers | cav | choc rapide, sans arme à feu |
| dragons | Dragons | lcav | `drag:1` : marchent à cheval, tirent pied à terre |
| canleg | Canons légers | art | `ball:1` boulet traversant, `can` mitraille ; `nspl:4` pièces |
| canlourd | Canons lourds | art | portée longue, très lents ; `nspl:3` pièces |
| guerriers | Guerriers amérindiens | skirm | `forest:1` : bonus en forêt ; arc et casse-tête |
| tireurs | Tireurs amérindiens | skirm | `forest:1`, fusil de traite |

Nouveau `kind` : `'art'` (artillerie). `SK('art')=1` comme les éléphants ; `NF0/NR0` ont une entrée `art`.

Champs de `T` : `pike`, `ranged.gun` ('mousquet' | 'arquebuse' | 'pistolet' | 'fusil' | 'canon'), `ranged.rk` (rangs qui se relaient
en contremarche), `ranged.ball`, `ranged.can:{range,dmg}`, `mix:{pike,shot,corners}`, `caracole`, `drag`, `forest`, `nspl`.

## État des unités (posé par 031, lu par 032 et 033)

- `u.fire` : `'roul'` contremarche, feu roulant (par défaut) · `'salve'` salve générale (tous les rangs, gros choc, long rechargement) · `'hold'` feu retenu.
- `u.load` : 0..1, chargement de la salve générale (1 = prêt) ; `u.shotT` : instant (`rt`) du dernier tir (éclair, son).
- `u.herisson` : 0..1, hérisson (carré contre la cavalerie) qui se forme ; `u.wantH` : ordre donné.
- `u.dig` : 0..1, retranchement en cours ; `u.fort` : le retranchement occupé.
- `u.carac` : `null | 'approche' | 'tir' | 'retour'` (caracole) ; `u.wantCarac` : ordre donné.
- `u.mounted` : dragons à cheval (true) ou pied à terre (false).
- `u.smokeK` : 0..1, fumée devant l'unité (pour le dessin du brouillard de poudre).
- `u.wantDig` : ordre de creuser en cours (posé par `entrench`, retombe quand c'est fini ou si l'unité bouge).
- `u._psT` : instant (`time`, temps de simulation) du dernier tir, toutes armes ; `u._aim` : angle vers lequel une pièce au repos pivote.
- Carrés du tercio : `u.T.mixOf` (le type tercio d'origine) et `u.T.mixRole` (`'pike'` | `'shot'`) ; `u.type` reste `'tercio'`.
- Découpage (bloc 013) : `T.nspl` carrés par régiment (10 par défaut) ; `__carres.regOf(u).length` donne le nombre réel.
- Ordre d'attaque : un tireur à pied (inf, skirm) sans `run` s'arrête à 60 % de sa portée et tire ; avec `run`, il charge.
  L'artillerie s'arrête toujours à 90 % de sa portée ; les dragons à 85 % (puis mettent pied à terre).

## Objets globaux : `window.__ps`

- `SMOKE` : nuages `{x,y,r,a,t,life}` (a = densité 0..1), poussés par `WIND {x,y}`.
- `FORTS` : retranchements `{x,y,ang,w,side,b}` (b = avancement 0..1).
- `smokeAt(x,y)` → densité ; `los(a,b)` → `{ok, smoke, friend}` (ligne de vue de l'unité a vers b).
- Ordres : `setFire(u,mode)`, `setHerisson(u,on)`, `entrench(u)`, `setCaracole(u,on)`.
- Projectiles : `projs` reçoit des boulets `{ball:1, ...}` (trajet tendu, rebonds, `hits` = unités traversées) et des gerbes de mitraille `{can:1}`.
  Tous les tirs d'armes à feu portent `p.gun` (nom de l'arme) et `p.k` (`'balle'` | `'pistolet'` | `'boulet'` | `'mitraille'`) ; balles : `p.salve` (1 = salve générale).
  Boulet : `x0,y0` bouche, `tx,ty` premier point de chute, `ex,ey` fin de course, `ang`, `bounces:[{x,y}]`, `graze`, `len`. Mitraille : `x0,y0,ang,spread,range`.
  Le dessin des traits du bloc 013 (drawProjs) ignore tout projectile qui a `p.gun` : c'est au bloc 032 de les dessiner.
- Les ordres acceptent un carré ou un tableau / Set de carrés et rendent `true` si au moins un carré l'a pris.
  `window.__ps` expose aussi `addSmoke(x,y,r,a,life)` et `psInit(u)`. Nuage : `r0` = rayon de départ.

## Règles (résumé, chiffres dans l'en-tête de 031)

- Arme à feu : pas de tir à travers ses propres troupes ; la fumée gêne la visée ; chaque salve coûte du moral en plus des pertes.
- Contremarche : un rang tire à la fois, feu continu. Salve générale : tout tire d'un coup, choc moral fort, puis long rechargement.
- Hérisson : piquiers ou tercio, front sur 360°, la charge de cavalerie se brise (pas de bonus de charge, pertes et moral pour le cavalier) ; immobile, vulnérable au canon.
- Boulet : traverse les carrés alignés, plus de pertes contre les formations profondes. Mitraille : cône meurtrier à courte portée.
- Retranchement : l'infanterie immobile creuse ; à l'abri, moins de pertes au tir et la charge ennemie perd son élan.
- Forêt : les guerriers amérindiens y frappent plus fort, y sont moins touchés et moins visibles.
- Chiffres (bloc 031) : précision 1,3 à bout portant → 0,25 à portée max, fumée sur la ligne jusqu'à −55 % ; choc moral 14 par salve
  générale (0,6 par rang en contremarche), ×(1,6 → 0,4) selon la distance ; salve : rechargement 1,5 × cd. Hérisson : 4 s pour se former,
  cavalerie ×0,3 contre lui, ×0,5 contre des piques de face ; piques ×1,6 (×2,24 en hérisson) contre la cavalerie ; au choc, le cavalier
  perd 4 à 14 hommes « d'origine » et 4 à 12 de moral. Boulet : énergie ×0,72 par carré traversé, ×1,35 contre les piques, ×1,9 contre
  le hérisson. Retranchement : 38 s, −55 % de pertes au tir de face, −30 % au corps à corps, plus d'élan de charge.
  Forêt : guerriers ×1,35 en attaque, ×0,75 en défense, ×0,55 au tir, invisibles au-delà de 90 m s'ils ne tirent pas.

## Lien avec la campagne, couleurs, replis

- Effectifs historiques (décembre 2026) : `024` multiplie l'effectif de calcul par 2 pour les types de 1607 (`T[k]._k`, table
  `EFF_PS_T`) et par 4 pour les types antiques et l'artillerie. Ligne 1 200 hommes, tercio 1 500, cavalerie 500 à 600, tirailleurs
  et guerriers 600, batteries 48 et 64 ; un carré = une compagnie d'environ 120 hommes. `effK(e)` rend le facteur d'un carré
  (pertes). Même table côté campagne : `EFF_1607` dans `src/campagne/168-effectifs-1607.part`. Les deux doivent changer ensemble.
- Compagnies (campagne : garnisons et postes d'outre-mer) : `cgarn`, `cpresidio` (240 hommes, dix carrés, facteur 0,4 : elles
  tiennent comme un régiment, comme dans la résolution automatique où elles en ont le coût), `milice` (120 hommes, moitié moins
  solide), `cfranche` (120 hommes, trois carrés).
- Campagne : mêmes clés dans `UT` et `SHORT` (`src/campagne/002-regiments.part`), kind `art` dans `KSPEED`/`TRAIN` et les tables par kind.
  Armée type par puissance : `PS_ARMEE`, `psSpec(pk,n)` (format de `scenArmy`), `psPool(pk)` dans `src/campagne/092-pike-shot-campagne.part`.
- Puissances (clés de `PALS` dans 001, de `PEUPLES` dans 002, de `pk` envoyé par la campagne) : `esp` Espagne, `por` Portugal, `fra` France,
  `ang` Angleterre, `hol` Provinces-Unies, `sue` Suède, `dan` Danemark, `ind` nations amérindiennes.
- Déploiement (011 `deployCamp`, 012 `layoutMain`) : l'artillerie se place devant l'infanterie, derrière les tirailleurs.
- `034-pike-shot-replis.part` (après 033, avant la BOUCLE) donne un teint (`LOOK`), une tunique (`TUNIC`) et un équipement (`GEAR_DEF`)
  par défaut aux types qui n'en ont pas encore : 032 peut les poser lui-même, le repli ne touche alors plus à rien.
- Banc : `node outils/banc/banc.js ia pike` (terrain `Forêt` ajouté à `outils/banc/terrains.json`) ; contrôle : étape « Bataille Pike & Shot ».

## Équilibrage (bloc 035, vague 2)

- `035-pike-shot-equilibrage.part` (après 034) : réglages propres aux types Pike & Shot, exposés dans `window.__psEq`
  (`fuite` = pertes subies par un carré en déroute, 0,6 ; `feu` = dégâts des armes à feu hors canons, 1 ; `choc` = pertes
  infligées par la cavalerie à l'infanterie sans piques au corps à corps, 1). Au banc : `BANC_EQ='{"fuite":.5}'`.
- Banc : `BANC_DETAIL=1` ajoute les tués (sans les fuyards) et les pertes par source (tir, poursuite des fuyards, par kind).
- Campagne (bloc 093) : couvert dans la résolution automatique (`COUVERT`, `couvertK`) et artillerie de siège (`siegeGuns`,
  `BRECHE_J`) ; essai : `node outils/banc/essai-suites.js`.
