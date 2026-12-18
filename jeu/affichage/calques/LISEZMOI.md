# Calques de la carte

Chaque script `.gd` posé ici est chargé par `scene_partie.gd` au démarrage, dans l'ordre alphabétique : `20_villes.gd` se dessine sous `40_armees.gd`. Les calques sont placés au-dessus des pions et sous l'interface. Aucun chantier d'affichage n'a besoin de modifier `scene_partie.gd`.

Contrat d'un calque :

- Le script étend un nœud (`Node2D` pour dessiner sur la carte).
- S'il déclare `var terrain`, `var pilote` ou `var scene`, la scène les remplit avant `_ready`. `terrain.ecran(p)` et `terrain.carte(s)` convertissent entre km de carte et pixels d'écran.
- S'il déclare `func clic(position: Vector2, droit: bool) -> bool`, il reçoit chaque clic sur la carte (position en pixels d'écran), le calque du dessus en premier. Rendre `true` prend le clic : ni les calques du dessous ni la scène ne le traitent.
- Un calque lit l'état (`pilote.partie.monde`) et envoie des commandes par `pilote.essayer(type, donnees)`. Il ne modifie jamais l'état.
- Ne redessiner que si la vue (`terrain.centre`, `terrain.zoom`) ou les données changent.

La scène relit la position des pions à chaque image.
