# Direction artistique de la campagne

**Référence jouable · V110**. La carte se lit comme un atlas ancien. Le joueur doit pouvoir retrouver la place qu’il vise, reconnaître sa troupe et lire le coût d’un ordre en un coup d’œil.

## Vocabulaire graphique

| Usage | Repères observables |
|---|---|
| Cadre | Canevas 1 600 × 900 avec proportions conservées, fenêtre initiale 1 280 × 720. Contrôler les deux tailles dans [project.godot](../prototypes/campagne31/project.godot). |
| Interface | Bleu nuit `#09171F`, ivoire `#FFF0CD`, or `#E9C184`, cuivre `#AC8857`. Titres Georgia avec repli Liberation Serif, commandes Segoe UI avec repli DejaVu Sans. Réutiliser les fonctions de [l’état-major](../prototypes/campagne31/etat_major.gd). |
| Terre et mer | Le [shader de relief](../prototypes/campagne31/relief.gdshader) suit les pentes et les fonds marins. Le [paysage](../prototypes/campagne31/paysage.gd) garde les motifs au même endroit pendant le déplacement. Nord en haut et distances de jeu conservées. |
| Villes | Les [vignettes](../prototypes/campagne31/gravures.gd) et [cartouches](../prototypes/campagne31/villes.gd) évitent les panneaux et fanions. Le parchemin identifie les villes du joueur en vue géographique. La grue accompagne un chantier réel. Les petits clochers et moulins ruraux sont décoratifs. |
| Forces | Conserver l’enseigne personnalisée avant le pavillon national, les silhouettes de [régiments](../prototypes/campagne31/armees.gd) et les petits carrés en [bataille](../prototypes/campagne31/bataille.gd). Un contact incertain garde son point d’interrogation. |

## Vérifier une retouche

- Rejouer le [parcours comparatif](../prototypes/campagne31/outils/essai_110.gd) hors écran sur profil isolé avec pilote graphique. Le 1er mars 1607, comparer Paris ×3, Brest ×2,2 et Madrid ×3, avec le même pays, la même sélection et le même cadrage pour chaque paire.
- Vérifier au dézoom qu’un clic sur le nom atteint la bonne ville. Au zoom rapproché, comparer les plans et le tracé des routes. Après une signature au Conseil, vérifier le symbole et le libellé du chantier.
- Joindre les captures réelles au bilan avec date, pays, action et conséquence. Identifier séparément toute maquette. Pour un nouvel actif, renseigner auteur, licence et provenance. Consulter les [attributions de la carte](../outils/carte/FORMAT.md), en particulier les conditions relatives aux marais.
