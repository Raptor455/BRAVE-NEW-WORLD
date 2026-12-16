# V171 à V180 · Le nord du royaume

France, campagne du 1er mars 1607, mode Couronne en solo. Cette branche prend la suite de la V170.

## Essayer le pilote

- Z ouvre la vue d'ensemble. Sélectionner une région, puis appuyer sur Z pour retrouver la carte de campagne. La vue Région passe à ×6, Local à ×10 ou ×18 selon la proximité.
- Ctrl + F, Poissy, Entrée. Examiner les lieux voisins ou préparer la marche de Sully. Le clic droit sur un symbole prépare aussi l'ordre. Vérifier la durée, les vivres et la fatigue, puis confirmer ou annuler.
- V masque les liaisons. Les pointillés donnent des voisinages et la ligne de marche indique le véritable parcours. Les routes, le relief et les passages existants décident des temps de marche.

## Périmètre

V171 à V174 couvrent les mesures, la navigation, le catalogue et l'affichage progressif. La géographie du monde, les distances du moteur et le plafond de zoom restent inchangés. Les boutons donnent accès aux échelles détaillées. Les villes apparaissent avant les bourgs, villages et exploitations. Les armées et les étiquettes de campagne ont priorité. Chercher un lieu quand sa vignette est masquée.

V175 à V178 couvrent 60 sites normands, 32 picards et 46 franciliens, dont 7 sites du moteur. Les 131 autres comprennent 30 villes, 54 bourgs, 26 villages, 14 exploitations et 7 passages. Les 200 liaisons sont indicatives. Les ordres emploient les points libres du moteur. Le calcul compare des sorties de route et peut essayer un relais par Bayeux. Pour Granville, le point est décalé d'environ 2 km vers l'est afin de rester sur terre dans le modèle côtier. La recherche de parcours est bornée et ne garantit pas un optimum.

V179 représente 23 provinces de jeu par proximité sur terre. Voir [les choix historiques](SOURCES180.md). Les frontières et les effets économiques demeurent ceux de la campagne. Les ressources et les ponts sont des repères. Aucun nouveau siège ou transfert de contrôle régional. Le pilote ne s'affiche pas en compagnie, en coopération ou en navigation maritime.

## Vérifications V180

Avec Studio, lancer `bnw.cmd test lot --fichiers prototypes/campagne31/pilote180.gd`. Le parcours vérifie le graphe, la recherche, la sélection et la marche jusqu'à Poissy. Les paires de captures sont produites dans la même session, couche désactivée puis activée. Chaque série mesure 30 intervalles entre images après 8 de chauffe. Sur un passage hors écran en 1600 × 900 à Rouen ×6, la médiane est passée de 14,0 à 19,4 ms. Le calque initial a pris 266 ms. Mesures locales sensibles à la charge, à revoir avant d'étendre la couverture.

Un balayage séparé des 131 aperçus depuis Paris à ×8 a obtenu 131 trajets le premier jour. Il ne valide ni les arrivées hors Poissy, ni les campagnes longues, ni les changements de saison ou de diplomatie.
