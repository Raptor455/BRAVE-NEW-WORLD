# Règles du socle : économie simple

Références : `jeu/tests/references/economie.json`, produites par `node outils/regles/economie.cjs`.

## Ce que la règle calcule

Chaque puissance a un **trésor** en or. Une fois par mois (jours multiples de 30), ses villes rapportent, ses troupes, généraux et navires coûtent, et le trésor bouge du solde. L'impôt fait monter le revenu mais baisse l'ordre public, et l'ordre public fait à son tour varier le revenu. Lever une troupe se paie une fois.

## 1. Revenu de base d'une ville

- **Origine** : bloc `011-geographie` (`n.inc`).

| Taille | Lieu | Or par mois | Avec port |
|---|---|---|---|
| 0 | village | 1 | 3 |
| 1 | bourg | 4 | 6 |
| 2 | ville | 9 | 11 |
| 3 | capitale ou grande ville | 20 | 22 |

Un col de montagne ne rapporte rien.

## 2. Revenu mensuel d'une ville

- **Origine** : `townIncome`, blocs `019-flottes` et `057-mecaniques`.

```
v = revenu de base
si la ville est bloquée par mer : v = arrondi((v − 2) × 0,5)
si elle est razziée            : v = arrondi(v × 0,6)
v = v − revenu des villages pillés qui en dépendent
v = v × (1 + 0,15 × niveau du marché)
v = v + 2 × niveau du port aménagé (rien si bloquée)
pour une ville du joueur seulement :
  v = v × impôt × (0,7 + 0,006 × ordre public)   (ordre inconnu : 60)
  v = v × 0,7 si une armée ennemie est à moins de 30 km
revenu = max(0, arrondi(v))
```

**Impôt** (`TAX`, bloc 057) :

| Taux | Revenu | Ordre public (cible) |
|---|---|---|
| Allégé (`bas`) | × 0,8 | + 8 |
| Ordinaire (`norm`) | × 1 | 0 |
| Lourd (`haut`) | × 1,3 | − 12 |

Effet de l'ordre public sur le revenu : 0 → × 0,7 ; 50 → × 1 ; 100 → × 1,3.

## 3. Ordre public

- **Origine** : `ordParts`, `ordTarget`, `ecoMonthly`, bloc `057-mecaniques`.

**Cible**, bornée entre 0 et 100 :

| Cause | Effet |
|---|---|
| Base | 50 |
| Église (bâtiment « temple » de l'ancien jeu), par niveau | + 8 |
| Greniers | + 5 |
| Impôt | + 8, 0 ou − 12 |
| Troupes à soi à moins de 8 km | + 10 |
| Conquête récente | − 25, puis 2 de moins par mois écoulé |
| Trésor vide | − 10 |
| Armée ennemie (hors garnison) à moins de 40 km | − 8 |

**Chaque mois**, l'ordre se rapproche de la cible de 3 points au plus. Sous 30, sans troupes à 8 km, des troubles sont annoncés. Sous 12, sans troupes à 8 km, la ville se révolte une fois sur deux (tirage du mois).

## 4. Dépenses

- **Origine** : `UT`, `uCost`, bloc `002` et `003` ; `genPay`, `armyUpkeep`, `income`, bloc `031` ; `SHIP`, `fleetUpkeep`, bloc `019`.

```
solde d'un régiment     = prix / 12 par mois (moitié en garnison)
gages d'un général      = 3 + 2 × étoiles (+ 6 s'il est « avide »), par mois
entretien d'un navire   = SHIP.up par mois (moitié au port)
dépenses du mois        = arrondi(somme des soldes + gages + entretiens)
```

| Régiment | Prix | Solde / mois | Hommes (1607) | Jours de levée |
|---|---|---|---|---|
| Piquiers | 45 | 3,75 | 1 200 | 20 |
| Mousquetaires | 55 | 4,58 | 1 200 | 20 |
| Arquebusiers | 45 | 3,75 | 1 200 | 20 |
| Tercio | 85 | 7,08 | 1 500 | 20 |
| Enfants perdus | 35 | 2,92 | 600 | 15 |
| Cuirassiers | 75 | 6,25 | 500 | 25 |
| Reîtres | 65 | 5,42 | 500 | 25 |
| Chevau-légers | 60 | 5 | 600 | 25 |
| Dragons | 55 | 4,58 | 600 | 20 |
| Canons légers | 90 | 7,5 | 48 | 45 |
| Canons lourds | 140 | 11,67 | 64 | 45 |
| Compagnie de garnison | 54 | 4,5 | 240 | 20 |
| Compagnie de presidio | 76 | 6,33 | 240 | 20 |
| Milice bourgeoise | 26 | 2,17 | 120 | 20 |
| Compagnie franche | 12 | 1 | 120 | 20 |

Navires (prix, entretien par mois, jours de chantier) : vaisseau de ligne 12 / 0,45 / 60 ; galion 8 / 0,3 / 40 ; frégate 5 / 0,2 / 25 ; sloop 2 / 0,08 / 10 ; flûte 3 / 0,05 / 12. Les navires se commandent par lots.

## 5. Budget et clôture du mois

- **Origine** : `income`, blocs `016`, `031` et `101-scenario-1607` ; clôture dans `daily`, bloc `020`.

```
recettes = arrondi(somme des revenus des villes à soi × multiplicateur de 1607)
dépenses = voir plus haut
trésor   = max(0, trésor + recettes − dépenses)
solde impayée si le trésor tombe à 0 avec des dépenses supérieures aux recettes :
   moral − 10 dans toutes les armées, et 6 % des mercenaires désertent
```

**Multiplicateur de 1607** (`BNW_P.eco`, bloc 100) : France 2, Angleterre 2, Espagne 2,2, Portugal 2,4, Suède 2,4, Danemark 2,6, Provinces-Unies 3. Le bloc le présente comme une rustine en attendant le commerce : voir « À trancher ».

Exemple de référence : un royaume de six villes (une capitale, deux villes dont un port, deux bourgs dont un port, un village), ordre 50, impôt ordinaire, tenu par la France : 102 or de recettes. Avec une armée de six régiments (2 piquiers, 2 mousquetaires, 1 cuirassier, 1 canon léger) : 30 or de dépenses, solde + 72.

## Antique, à ne pas reprendre

- `mercenary()` : la liste des mercenaires (ibères, gaulois, frondeurs, numides) est punique. En 1607, il faudra une vraie notion de troupe soldée ou étrangère (reîtres, régiments suisses).
- `ROM_ALLY` (Rome paie 72 % de son entretien), la guerre de Macédoine (+ 25), les scénarios grecs et syriens (bloc 058, `isMac`).
- La révolte qui rend la ville à Rome ou à Carthage avec une garnison de légionnaires ou d'ibères.
- « Peuple étranger » (− 10 d'ordre hors des cultures puniques) : à refaire avec les cultures de 1607.
- Les bâtiments de départ de Carthage et de Rome, les mines d'argent ibériques (`min`, + 8 or par niveau).
- Le nom « temple » : l'église en 1607.

## Écarté ou simplifié

L'ancien jeu empile environ dix-sept couches sur le revenu d'une puissance et dix sur celui d'une ville, et crédite aussi le trésor directement hors du budget (ventes du commerce, traités, gouvernement). Le solde affiché n'est donc pas celui qui arrive.

| Couche | Bloc | Proposé |
|---|---|---|
| Impôt et ordre public seulement pour le joueur | 057 | **Pour toutes les puissances**, IA comprises : une même règle pour tous (serveur qui fait foi) |
| Multiplicateur de revenu par puissance (× 2 à × 3) | 100, 101 | Le remplacer par de vraies valeurs de revenu par ville dans les données 1607 (fil C) |
| Difficulté qui multiplie le revenu de l'IA | 058 | Garder, en dehors de la règle (réglage de partie) |
| Dépôts + 2 or, puis − 2 pour les dépôts de frontière | 032, 080 | Un seul coût de dépôt (voir ravitaillement) |
| Milice payée à 1/5 puis 2/5 par la ville, supplément des garnisons lointaines, coût d'administration jusqu'à 30 % | 058, 165, 168 | Abandonner ; si besoin, un seul « coût d'administration » visible plus tard |
| Second système d'impôt du gouvernement de 1607 (franchise, ordinaire, extraordinaire, loyauté) | 205 | **Fusionner** avec l'impôt ci-dessus : un seul impôt à trois taux |
| Péages de cols et carrefours, régions temporaires, sabotage, pays épuisé | 080, 057, 058 | Hors socle |
| Mercenaires engagés en route, solde comptée deux fois | 049 | Abandonner le double compte ; les engagés relèvent du mode compagnie |
| Tributs des peuples soumis | 057 | Hors socle (diplomatie) |
| Commerce, marchés, traités, gouvernement crédités hors du budget | 131, 169, 171, 173 | Tout faire passer **par le budget du mois** pour que le solde affiché soit exact |
| Partage du revenu en coopération | 061, 084 | Hors socle (multijoueur) |

## À trancher

1. **Impôt pour tous** : proposé, l'IA subit l'impôt et l'ordre comme le joueur.
2. **Un seul impôt** : proposé, fusionner l'impôt à trois taux et les tarifs du gouvernement de 1607.
3. **Revenus de 1607** : proposé, des revenus par ville dans les données, et plus de multiplicateur par puissance.
4. **Tout par le budget** : proposé, toute entrée et toute sortie d'or passe par la clôture du mois et apparaît dans les comptes.
