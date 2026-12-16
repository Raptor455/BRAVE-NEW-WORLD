# V181 à V190 · Tenir une province en 1607

En mode Couronne solo, une occupation militaire locale ne transfère pas la souveraineté. La paix avec la France rend les sites secondaires occupés et arrête les opérations correspondantes. Les sept villes principales du pilote conservent leur système de siège. Les compagnies et la coopération restent hors de ce dispositif.

## Essayer en France, le 1er mars 1607

1. Appuyer sur Z. Les régions indiquent le pays dominant et sa part de contrôle. Les hachures signalent les provinces contestées. Les alertes de siège précèdent les lieux occupés et les places disponibles.
2. Chercher Caen avec Ctrl + F, puis Entrée. Les écus dorés indiquent les forts secondaires. Une réserve coûte 10 or, ajoute 100 hommes et porte la durée du siège de 8 à 12 jours. Trois réserves par pays au maximum. Retirer une réserve libère son emplacement sans remboursement. Une place assiégée ne peut plus recevoir de réserve.
3. Sélectionner Lieux voisins pour examiner les approches ou Préparer la marche pour comparer le temps du trajet à celui du siège. Au contact, le contrôle évolue chaque jour sans ordre supplémentaire. Les pointillés de voisinage restent indicatifs.
4. Dans une guerre contre la France, arrêter une armée à moins de 4 km du site secondaire visé. Une seule cible par armée, la plus proche. La progression exige plus d'hommes que la garnison et les défenseurs présents réunis. Faute de supériorité locale, deux jours de progression sont perdus par jour. Pour libérer une place, la France suit la même règle.

## Règles du pilote

| Site | Poids de contrôle | Garnison | Jours | Perte française pour 30 jours d'occupation |
|---|---:|---:|---:|---:|
| Ville principale | 6 | Moteur existant | Moteur existant | Moteur existant |
| Fort secondaire | 4 | 150 ou 250 | 8 ou 12 | 3 or |
| Passage | 2 | 50 | 2 | 2 or |
| Autre localité | 1 | 20 | 2 | 1 or |

Un siège ou plusieurs détenteurs suffisent à contester la province et sa région. Le pourcentage rapporte le poids des sites du pays dominant au total. Les pertes fiscales sont cumulées quotidiennement puis déduites du trésor français par pièces entières, dans la limite du solde.

À 8 km maximum, un fort ou un passage ami libre apporte 0,10 jour de vivres par jour dans la limite des réserves. Une localité hostile coûte 0,15 jour, un passage hostile 0,35. Seul l'effet le plus défavorable s'applique. Les ponts interagissent avec les vivres, sans blocage automatique du mouvement ni changement des ponts destructibles du moteur.

Les 16 forts sont des choix d'équilibrage pour cette carte. Ils couvrent Cherbourg, Saint-Lô, Bayeux, Caen, Falaise, Alençon, Évreux, Vernon, Boulogne, Montreuil, Abbeville, Doullens, Péronne, Saint-Quentin, Compiègne et Mantes. Leur statut ne constitue pas un inventaire historique des fortifications. Voir [les sources de la carte](SOURCES180.md).

## Vérifications et limites

Le lot Studio sur `prototypes/campagne31/outils/controle190.cjs` inclut les tests de simulation et le parcours Godot. Le parcours visuel seul est disponible avec `bnw.cmd test lot --fichiers prototypes/campagne31/places190.gd`.

Le scénario de contrôle en Normandie est isolé et exclu de l'édition portable. La guerre est déclenchée par le test, Bretteville est initialement occupée et une présence anglaise de 1 500 hommes est simulée à Caen. Le siège local est résolu par le moteur quotidien. Il ne génère pas de scène tactique. En partie ordinaire, les armées de l'IA déjà présentes participent à ces opérations. Leurs décisions de campagne ne ciblent pas encore spécifiquement les 131 nouveaux sites. L'équilibrage sur plusieurs années reste à mesurer.
