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

## Objets globaux : `window.__ps`

- `SMOKE` : nuages `{x,y,r,a,t,life}` (a = densité 0..1), poussés par `WIND {x,y}`.
- `FORTS` : retranchements `{x,y,ang,w,side,b}` (b = avancement 0..1).
- `smokeAt(x,y)` → densité ; `los(a,b)` → `{ok, smoke, friend}` (ligne de vue de l'unité a vers b).
- Ordres : `setFire(u,mode)`, `setHerisson(u,on)`, `entrench(u)`, `setCaracole(u,on)`.
- Projectiles : `projs` reçoit des boulets `{ball:1, ...}` (trajet tendu, rebonds, `hits` = unités traversées) et des gerbes de mitraille `{can:1}`.

## Règles (résumé)

- Arme à feu : pas de tir à travers ses propres troupes ; la fumée gêne la visée ; chaque salve coûte du moral en plus des pertes.
- Contremarche : un rang tire à la fois, feu continu. Salve générale : tout tire d'un coup, choc moral fort, puis long rechargement.
- Hérisson : piquiers ou tercio, front sur 360°, la charge de cavalerie se brise (pas de bonus de charge, pertes et moral pour le cavalier) ; immobile, vulnérable au canon.
- Boulet : traverse les carrés alignés, plus de pertes contre les formations profondes. Mitraille : cône meurtrier à courte portée.
- Retranchement : l'infanterie immobile creuse ; à l'abri, moins de pertes au tir et la charge ennemie perd son élan.
- Forêt : les guerriers amérindiens y frappent plus fort, y sont moins touchés et moins visibles.

## Lien avec la campagne, couleurs, replis

- Campagne : mêmes clés dans `UT` et `SHORT` (`src/campagne/002-regiments.part`), kind `art` dans `KSPEED`/`TRAIN` et les tables par kind.
  Armée type par puissance : `PS_ARMEE`, `psSpec(pk,n)` (format de `scenArmy`), `psPool(pk)` dans `src/campagne/092-pike-shot-campagne.part`.
- Puissances (clés de `PALS` dans 001, de `PEUPLES` dans 002, de `pk` envoyé par la campagne) : `esp` Espagne, `por` Portugal, `fra` France,
  `ang` Angleterre, `hol` Provinces-Unies, `sue` Suède, `dan` Danemark, `ind` nations amérindiennes.
- Déploiement (011 `deployCamp`, 012 `layoutMain`) : l'artillerie se place devant l'infanterie, derrière les tirailleurs.
- `034-pike-shot-replis.part` (après 033, avant la BOUCLE) donne un teint (`LOOK`), une tunique (`TUNIC`) et un équipement (`GEAR_DEF`)
  par défaut aux types qui n'en ont pas encore : 032 peut les poser lui-même, le repli ne touche alors plus à rien.
- Banc : `node outils/banc/banc.js ia pike` (terrain `Forêt` ajouté à `outils/banc/terrains.json`) ; contrôle : étape « Bataille Pike & Shot ».
