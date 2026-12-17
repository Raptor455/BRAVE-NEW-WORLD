# Règles du socle : calendrier et pas de temps

Références : `jeu/tests/references/temps.json`, produites par `node outils/regles/temps.cjs`.

## Ce que la règle calcule

Le temps de la campagne est un seul nombre, le **jour**, qui part de 0 et avance en continu. Tout le reste s'en déduit : la date affichée, la saison, le moment où jouent les règles quotidiennes et la clôture du mois.

## 1. Calendrier

- **Entrée** : `jour` (nombre réel, 0 ou plus).
- **Sortie** : jour du mois (1 à 30), mois (1 à 12), année, saison, date en toutes lettres.
- **Origine** : `cal`, bloc `016-outils` ; texte de la date dans `prototypes/campagne31/calendrier.gd` et `outils/simulation.cjs`.

Formule, avec `j = partie entière de jour` :

```
m     = partie entière de j / 30
mois  = (m + 2) modulo 12          (0 = janvier ; le jour 0 tombe en mars)
année = 1607 + partie entière de (m + 2) / 12
jour du mois = j modulo 30 + 1
saison : mars à mai = Printemps, juin à août = Été, septembre à novembre = Automne, décembre à février = Hiver
date   : « 1er mars 1607 », « 2 mars 1607 », … (« 1er » pour le premier jour, sinon le chiffre)
```

| Constante | Valeur | Origine |
|---|---|---|
| Année de départ | 1607 | `AN0`, bloc 016 |
| Date de départ | 1er mars 1607 (jour 0) | décalage `+2` dans `cal` |
| Longueur d'un mois | 30 jours | `cal` |
| Longueur d'une année | 360 jours (12 mois de 30) | `cal` |

Cas limites à tester : jour 29 (30 mars) puis 30 (1er avril) ; jour 299 (30 décembre 1607) puis 300 (1er janvier 1608) ; jour 38 159 (30 février 1713) ; jour fractionnaire 29,98 (encore le 30 mars).

## 2. Saison selon l'hémisphère

- **Entrée** : saison du calendrier, latitude du lieu.
- **Sortie** : saison vécue sur place.
- **Origine** : `SEAS_INV` et `seasonAt`, bloc `014-routes`.

Au sud de l'équateur (latitude strictement négative), la saison est l'opposée : Printemps ↔ Automne, Été ↔ Hiver. À l'équateur exact, on garde la saison du nord. La neige et la ration d'hiver lisent cette saison locale (avec un défaut au sud pour le plafond hors route, voir `marche.md`). Les règles de boue et d'usure de l'ancien jeu lisent encore la saison du calendrier : voir « À trancher ».

## 3. Pas de temps

- **Entrée** : `jour`, durée du pas `dd` (en jours).
- **Sortie** : nouveau jour, liste des jours entiers franchis (règles quotidiennes), liste des clôtures mensuelles.
- **Origine** : `tick` et `daily`, bloc `020-simulation` ; boucle d'affichage, bloc `091-boucle`.

```
avant = partie entière de jour
jour  = jour + dd
pour chaque entier d de avant + 1 à partie entière de jour : règles quotidiennes du jour d
si d est multiple de 30 : clôture du mois (dans les règles quotidiennes de ce jour-là)
```

Ordre à l'intérieur d'un pas, dans l'ancien jeu : 1. les armées marchent ; 2. les flottes avancent ; 3. les rencontres déclenchent les batailles ; 4. les règles quotidiennes des jours franchis, dans l'ordre (vivres, usure, fatigue, recrues, puis clôture du mois le cas échéant). Une bataille ou la fin de partie interrompt le pas : dans l'ancien jeu, le jour a déjà avancé, et les règles quotidiennes des jours franchis pendant ce pas ne jouent jamais (clôture du mois comprise). Défaut à ne pas porter : avec des pas de 1/64 de jour, la simulation Godot doit jouer la règle quotidienne de chaque jour franchi avant de s'arrêter pour la bataille.

| Constante | Valeur | Origine |
|---|---|---|
| Durée réelle d'un jour à vitesse 1 | 18 secondes | `DAY_S`, bloc 002 |
| Pas fixes par jour (V250) | 64 (`PAS = 1/64` de jour) | `deplacement.gd` et `calendrier.gd` (hors références) |
| Clôture du mois | jours multiples de 30 (le jour 30 est le 1er avril) | `daily`, bloc 020 |

**Ce qui change dans Godot.** L'ancien jeu avance d'un pas variable : le temps réel écoulé depuis l'image précédente (0,1 seconde au plus), divisé par 18 et multiplié par la vitesse. Deux machines ne donnent donc pas la même partie. L'architecture cible demande des pas fixes : la simulation avance toujours de **1/64 de jour**, et l'affichage décide seulement combien de pas jouer par image selon la vitesse choisie. La pause ne joue aucun pas. La V250 simule déjà la marche ainsi.

Cas limites à tester : un pas qui tombe exactement sur un jour entier (jour 0,984375 + 1/64) ; un pas plus long qu'un jour (les règles quotidiennes jouent une fois par jour franchi, dans l'ordre) ; un pas nul ; le passage du jour 29 au jour 30 (une clôture) ; trente jours d'un coup (une seule clôture).

## Antique, à ne pas reprendre

- La branche « avant J.-C. » de `cal` (compte à rebours depuis 218) et le suffixe `av. J.-C.` de `anJC`.
- Les deux messages de saison qui parlent de « saison des campagnes » restent valables pour 1607 ; ils ne sont pas antiques.

## Écarté ou simplifié

- **Pas variable lié à l'image** : remplacé par le pas fixe (voir plus haut).
- **Sauvegarde à chaque jour** dans la règle quotidienne : c'est l'affaire de la sauvegarde, pas du calendrier.
- **IA tous les 2 ou 5 jours** dans la règle quotidienne : à déplacer dans les commandes de l'IA.

## À trancher

1. **Année de 360 jours.** Proposé : la garder. C'est simple, les mois ont tous 30 jours, les clôtures tombent toujours le 1er, et les anciennes sauvegardes restent lisibles. Un vrai calendrier grégorien n'apporterait rien au joueur.
2. **Saison locale partout.** Proposé : toutes les règles lisent la saison du lieu (hémisphère sud inversé), y compris la boue et l'usure, pour qu'une armée au Pérou ne subisse pas l'hiver de Paris.
3. **Fin de partie.** Le plan parle de 1607 à 1815, l'ancien jeu s'arrêtait en 1713. Le calendrier fonctionne dans les deux cas ; la date de fin relève des buts, pas de ce cahier.
