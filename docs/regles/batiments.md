# Bâtiments des villes (mode pays)

Source : ancien jeu, bloc 057 (`BLD`, `build`, `ecoDaily`, `ecoMonthly`), lu par les marchés du bloc 169.
Godot : `jeu/simulation/couronne_batiments.gd`, branché dans `couronne.gd` (commande `batir_en_ville`)
et lu par `economie.gd` et les marchés. Références : `node outils/regles/batiments.cjs`
(`jeu/tests/references/batiments.json`), test `jeu/tests/test_batiments.gd`.

| Bâtiment | Niveaux | Coût (écus) | Durée (jours) | Effet |
|---|---|---|---|---|
| Marché | 3 | 60, 120, 200 | 30, 45, 60 | revenu +15 % par niveau ; draps +9 % et capacité du marché +16 % par niveau |
| Port marchand (ville à port) | 2 | 80, 160 | 40, 60 | +2 or par mois et par niveau hors blocus ; capacité du marché |
| Greniers | 1 | 60 | 30 | ordre +5 ; réserve de grains de six mois au lieu de quatre |
| Église (ancien temple) | 2 | 50, 120 | 30, 50 | ordre public +8 par niveau |

- Un chantier à la fois par ville, payé au départ, achevé quand sa durée est écoulée. Le niveau compte
  dès le dernier jour ; la clôture du mois range le chantier et publie l'avis.
- Une ville qui change de maître abandonne son chantier ; ses bâtiments restent.
- Le blocus d'un port par une flotte ennemie (`mer_ordres.gd`) est lu par les marchés : production
  ×0,8, plus de capacité portuaire ni d'échange par mer.

## Écarts

- Caserne, remparts et mines d'argent ne sont pas portés (ils relèvent des troupes et des sièges).
- Les greniers ne refont pas les vivres des armées en ville.
- L'IA de l'ancien jeu bâtissait au hasard, quatre mois sur dix, un marché ou des remparts. Ici, sans
  hasard : un marché un mois sur cinq quand la caisse dépasse 260, dans une ville choisie par le rang.
