# BRAVE NEW WORLD | Plan de développement 1607

Passation du 12 décembre 2026 pour « Reprendre le projet GitHub » · [PR 25](https://github.com/Raptor455/BRAVE-NEW-WORLD/pull/25) · [Refonte](https://github.com/Raptor455/BRAVE-NEW-WORLD/blob/studio/refonte-1607/docs/REFONTE-1607.md) · [Rendu](https://github.com/Raptor455/BRAVE-NEW-WORLD/blob/studio/refonte-1607/docs/RENDU-1607.md)

## Consigne pour le fil principal

Relis AGENTS.md, docs/STUDIO.md et les deux rapports sur la révision en cours. Compare la PR, main, les tickets et la dernière distribution. Classe chaque point en livré et vérifié, présent à tester, ou manquant. Réutilise les travaux en cours. Commence par le lot 0, puis livre une petite modification testable à la fois. Si Windows est indisponible, documente ce qui reste à vérifier et avance sur les lots indépendants. Garde la publication en attente de validation Windows. Respecte la consigne du fil sur la création de nouvelles images.

## 0 — Savoir quelle version tourne sur le PC

Au moment de la lecture, VERSION.txt contient « v233 · 2026-12-12 » sur le tag v233.0.3, main et studio/refonte-1607. Cette information seule ne distingue pas les correctifs. Le dysfonctionnement signalé reste à reproduire.

1. Retrouver le commit du tag et vérifier si les changements attendus y figurent. Choisir un changement visible réellement inclus comme témoin.
2. Examiner la chaîne sources → pages assemblées → paquet → installation → raccourci. Comparer les empreintes des pages attendues et chargées. Vérifier séparément la version du lanceur et celle du contenu.
3. Afficher dans « À propos » la version complète, la révision courte, le canal et un bouton pour copier le diagnostic. Alimenter ces champs automatiquement à la construction.
4. Tester sur Windows une installation propre puis une mise à niveau depuis la version précédente avec une copie de sauvegarde. Fermer, relancer par le raccourci habituel, vérifier le témoin et recharger la partie. Simuler une mise à jour interrompue sur une installation de test.

**Sortie** — Les deux parcours ouvrent le contenu attendu, la sauvegarde reste lisible et une interruption laisse une version jouable. Consigner la cause observée ou les hypothèses encore ouvertes. Rattacher les preuves à #19.

## 1 — Construire une partie de référence de quinze minutes

**Proposition originale « La solde ou les vivres »** — Choisir dans les données une ville fortifiée du nord de l’Italie, un cours d’eau et deux accès vérifiés. Utiliser une situation fictive sur ce terrain documenté. Figer une sauvegarde de départ et conserver la même graine pour les comparaisons.

| Moment visé | Ce que vit le joueur | Critère de réussite |
|---|---|---|
| 0–2 min | Une dépêche annonce un retard de solde. Le joueur repère sa destination et ses réserves. | Il peut montrer la ville et nommer son problème sans ouvrir le manuel. |
| 2–5 min | Il choisit entre payer les hommes ou financer un détour par un marché. | Les deux options affichent durée, coût et incertitude. Aucune ne domine dans toutes les situations. |
| 5–10 min | Il retrouve en bataille la rivière, la route et la silhouette de la ville. | Les repères gardent leur orientation. Les formations restent lisibles au zoom éloigné. |
| 10–15 min | Après la bataille, la ville négocie ou prolonge le siège. Une lettre du conseil explique les conséquences. | Le bilan rapproche les effectifs, les dépenses et les réserves avant et après. La reprise conserve ces valeurs sans double application. |

Premier essai avec les ressources existantes et deux choix seulement. Tester aussi une retraite et une défaite. Si la solde manque au modèle actuel, la représenter par un événement local avant de créer une économie permanente.

## 2 — Donner une identité visuelle à 1607

1. **Carte de campagne (#14, #20).** Garder le nord en haut. Séparer projection visuelle et coordonnées de simulation. Tester les clics, itinéraires et frontières à trois zooms. Comparer une plaine agricole, une vallée alpine et une côte. Au loin, privilégier territoires et capitales. De près, faire apparaître parcelles, lisières, voies et bourgs. Vérifier les raccords et le scintillement en mouvement.
2. **Provinces.** Pour chaque territoire, enregistrer date, source, statut politique et incertitude. Différencier possession et revendication dans la légende. Étendre ensuite à toute l’Italie et à l’Allemagne. Vérifier enclaves, voisinages, accès maritimes et anciennes sauvegardes.
3. **Continuité du terrain (#16).** Partager entre campagne et bataille orientation, routes, eau, relief et saison. Comparer côte à côte les trois repères de la partie témoin. Le décor et le terrain praticable doivent coïncider.
4. **Mouvement et son (#17).** Conserver les petits carrés à distance. De près, varier les départs de marche, les arrêts, les drapeaux et les réactions de fatigue. Faire entendre la pluie, les pas et les cloches selon le lieu et le zoom. Prévoir réduction des mouvements et alertes visuelles équivalentes.
5. **Cohérence (#22, #24).** Passer en revue menus, chargements, tutoriel, couleurs, scénarios et installateur. Préserver les toponymes légitimes et les anciennes clés de sauvegarde. Utiliser provisoirement des dépêches typographiques pendant les chargements.

## 3 — Donner du poids aux décisions

| Priorité | Amélioration | Premier test |
|---|---|---|
| 1 | Atelier Pike & Shot #23 avec budget, entretien, mobilité, modèles modifiables et annulation | Composer et sauvegarder une armée, la rouvrir et retrouver les mêmes unités et coûts. |
| 2 | Siège #21 vu aussi depuis la ville avec réserves, fatigue civile, conseil et conditions de reddition | Comparer un accord précoce et une attente prolongée. Le commerce et l’accueil local en gardent une trace. |
| 3 | IA dotée d’objectifs persistants et d’une mémoire des accords | Rejouer le même incident avec deux relations initiales. Expliquer la différence par les faits connus de chaque faction. |
| 4 | Gazette de campagne générée depuis les événements réels | Cliquer un article pour retrouver le lieu et la décision. Aucun récit contradictoire après rechargement. |

Reporter la généralisation de chaque système jusqu’à ce que le scénario témoin démontre son intérêt. Introduire une seule variable à la fois pour l’équilibrage.

## 4 — Décider avec des essais reproductibles

- **Moteur.** Garder JavaScript et WebGL avec repli Canvas. Isoler Godot. Rejouer le cas documenté de 13 régiments et 12 965 hommes sur le même PC, avec terrain, règles et caméra comparables. Conditionner toute migration à la stabilité, à la parité fonctionnelle et à un bénéfice mesuré.
- **Fluidité.** Consigner matériel, résolution, zoom et révision. Faire trois passages de 60 secondes par scène après échauffement. Cibles proposées à 1080p sur PC de référence à définir, 60 images/s en déplacement courant et 95 % des images sous 33,3 ms en bataille dense. Mesurer aussi mémoire après cinq retours en campagne et temps de chargement.
- **Compréhension.** Faire jouer cinq personnes sans les guider. Viser quatre sur cinq capables de retrouver leur objectif, de justifier leur choix et de citer une conséquence. Relever le premier moment de confusion et le corriger avant extension.
- **Régression.** Modifier les sources .part selon ordre.txt, lancer `python3 outils/assembler.py`, puis `python3 outils/assembler.py --verifier` et `node outils/controle/controle.js` selon les prérequis du dépôt. Inclure sauvegarde, multijoueur, perte du contexte WebGL, repli Canvas et test du paquet Windows. Distinguer les essais réussis, échoués et non exécutés.

**Compte rendu par lot** — Révision et fichiers, changement visible pour le joueur, captures réelles avant/après au même zoom, résultats chiffrés, limites, moyen de revenir en arrière et prochaine décision. Ne modifier VERSION.txt et ne publier qu’après les validations prévues par le dépôt.

