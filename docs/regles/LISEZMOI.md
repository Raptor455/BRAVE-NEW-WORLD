# Cahiers des règles du socle

Ces cahiers décrivent les règles de campagne à porter dans Godot (`jeu/simulation/`) et fournissent des valeurs de référence tirées de l'ancien jeu navigateur. Ils servent à la recette `porter-une-regle` : on écrit le test Godot sur les références, puis la règle, jusqu'au vert.

| Domaine | Cahier | Script | Références |
|---|---|---|---|
| Calendrier et pas de temps | [temps.md](temps.md) | `outils/regles/temps.cjs` | `jeu/tests/references/temps.json` (61 cas) |
| Marche | [marche.md](marche.md) | `outils/regles/marche.cjs` | `jeu/tests/references/marche.json` (119 cas) |
| Ravitaillement et attrition | [ravitaillement.md](ravitaillement.md) | `outils/regles/ravitaillement.cjs` | `jeu/tests/references/ravitaillement.json` (128 cas) |
| Économie simple | [economie.md](economie.md) | `outils/regles/economie.cjs` | `jeu/tests/references/economie.json` (123 cas) |
| Mode pays (couronne) | [couronne.md](couronne.md) | `outils/regles/couronne.cjs` | `jeu/tests/references/couronne.json` (12 règles, 143 cas) |
| Marchés de 1607 (mode pays) | [marches.md](marches.md) | `outils/regles/marches.cjs` | `jeu/tests/references/marches.json` (82 cas) |
| Habitants, succession, fronde, trésor (mode pays) | [royaume.md](royaume.md) | `outils/regles/royaume.cjs` | `jeu/tests/references/royaume.json` (140 cas) |
| Bâtiments des villes (mode pays) | [batiments.md](batiments.md) | `outils/regles/batiments.cjs` | `jeu/tests/references/batiments.json` (4 cas) |
| Mode compagnie | [compagnie.md](compagnie.md) | `outils/regles/compagnie.cjs` | `jeu/tests/references/compagnie.json` (102 cas) |
| Commerce | [commerce.md](commerce.md) | `outils/regles/commerce.cjs` | `jeu/tests/references/commerce.json` (330 cas) |
| Nations amérindiennes | [nations.md](nations.md) | `outils/regles/nations.cjs` | `jeu/tests/references/nations.json` (75 cas) |
| Mer, flottes et traversées | [mer.md](mer.md) | `outils/regles/mer.cjs` | `jeu/tests/references/mer.json` (369 cas) |
| Troupes : effectifs, levées, moral, désertion, mutinerie | [troupes.md](troupes.md) | `outils/regles/troupes.cjs` | `jeu/tests/references/troupes.json` (177 cas) |
| Sièges et contrôle des provinces | [sieges.md](sieges.md) | `outils/regles/sieges.cjs` | `jeu/tests/references/sieges.json` (178 cas) |
| Contrôle des provinces (réseau, front, pertes) | [controle.md](controle.md) | `outils/regles/controle.cjs` | `jeu/tests/references/controle.json` (30 cas) |
| IA des couronnes et missions des généraux | [ia.md](ia.md) | `outils/regles/ia.cjs` | `jeu/tests/references/ia.json` (386 cas) |
| Colonisation | [colonisation.md](colonisation.md) | `outils/regles/colonisation.cjs` | `jeu/tests/references/colonisation.json` (149 cas) |

Les cahiers et références de bataille (`bataille*`) sont tenus à part.

## D'où viennent les valeurs

Les scripts ne recopient pas les formules. Ils lisent le texte des règles dans `src/campagne/*.part` (gelé, jamais modifié), l'exécutent sous Node dans un bac à sable (`outils/regles/ancien.cjs`) et notent le résultat. Chromium n'est pas nécessaire. Seul l'entourage de la règle est simulé : l'état de la partie, la carte, le journal.

Chaque règle du fichier de références indique son `mode` :

- `code` : le texte d'origine a tourné. C'est le cas de 27 règles sur 29 pour le socle, de 13 sur 14 pour les troupes et de 14 sur 15 pour la compagnie.
- `formule` : la règle est noyée dans une grande fonction et n'a pas pu être isolée. La formule est recopiée dans le script. Cela concerne le pas de temps (`temps.json`) et la clôture du trésor (`economie.json`), les congés (`troupes.json`), règle du jeu Godot V167 noyée dans un écran : leur test ne prouve que la recopie, et les valeurs de départ d'une compagnie (`compagnie.json`).

Si un repère de `src/` change, le script s'arrête avec le nom du repère au lieu de produire une valeur fausse.

## Relancer et vérifier

```
node outils/regles/temps.cjs            # réécrit jeu/tests/references/temps.json
node outils/regles/temps.cjs --verifier # échoue si le fichier ne correspond plus à l'ancien jeu
```

Même chose pour `marche`, `ravitaillement`, `economie`, `troupes` et `compagnie`. Deux lancements de suite donnent des fichiers identiques à l'octet près : il n'y a ni date ni hasard (les tirages, celui de la révolte ou ceux de la mutinerie, sont fournis en entrée).

## Format d'un fichier de références

```
{ "version": 1, "domaine": "marche",
  "regles": {
    "vitesse_troncon": {
      "origine": ["016-outils : legSpeed", …],   // bloc et fonction de l'ancien jeu
      "mode": "code",
      "note": "unités et valeurs par défaut des entrées",
      "cas": [ {"nom": "…", "entree": {…}, "attendu": …}, … ] } } }
```

Un cas par ligne. Les nombres sont ceux de JavaScript, en double précision, sans arrondi : un test Godot compare avec un écart absolu d'au plus 0,000001 (`absf(a - b) <= 1e-6`), pas avec `is_equal_approx`, dont la tolérance est relative et trop lâche sur les grands nombres.

## Ce que les références ne couvrent pas

L'ancien jeu empile des couches : une vingtaine sur le revenu, huit sur la vitesse, une demi-douzaine sur l'usure. Les références couvrent le noyau de chaque règle et les couches que les cahiers proposent de garder. Les autres couches sont décrites dans chaque cahier, section « Écarté », avec la raison. Aucune partie complète n'a été rejouée dans Chromium pour comparer : les valeurs sont justes règle par règle, pas pour une partie entière.

## Ce qui attend une décision de Baptiste

Chaque cahier se termine par une courte liste « À trancher ». Tant que rien n'est tranché, le portage suit la colonne « Proposé » des cahiers.
