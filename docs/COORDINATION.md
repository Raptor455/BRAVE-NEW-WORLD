# Coordination du studio 1607

Le créateur tranche les choix de conception et les publications. Les [tickets ouverts](https://github.com/Raptor455/BRAVE-NEW-WORLD/issues) font foi. Les commentaires servent de journal commun. Ce tableau indique l'attribution initiale, pas l'activité en temps réel.

| Mission | Responsable | Relecture | Livrable |
|---|---|---|---|
| [Windows #19](https://github.com/Raptor455/BRAVE-NEW-WORLD/issues/19) | Codex, fil principal | Claude | [PR #28](https://github.com/Raptor455/BRAVE-NEW-WORLD/pull/28), distinguer les contrôles simulés de l'essai sur PC |
| [Convois #29](https://github.com/Raptor455/BRAVE-NEW-WORLD/issues/29) | Claude | Codex | Test de reprise isolé, bilan des écarts et PR brouillon |
| Carte #14, graphismes #17 et mesures #18 | Codex | Claude | Captures et mesures comparables |
| Communautés #15, économie et diplomatie | Claude après #29 | Codex | Une règle par ticket, conséquences chiffrées et compatibilité des sauvegardes |

## Procédure

1. Au démarrage, vérifier main, les [PR ouvertes](https://github.com/Raptor455/BRAVE-NEW-WORLD/pulls), le ticket et les derniers commentaires. Lire [le plan](PLAN-BNW-1607.md) comme orientation, vérifier les constats datés.
2. Réserver sur le ticket les fichiers sources, avec branche, rôle et SHA de départ. Une copie indépendante par session. Préfixes claude/ ou codex/ pour les nouvelles branches. Conserver les branches existantes pour les travaux déjà engagés.
3. En cas de chevauchement, suspendre les modifications communes et convenir de l'ordre des PR. Résoudre dans les .part et régénérer les pages selon [AGENTS.md](../AGENTS.md).
4. Consigner chaque transition dans le ticket. Modèle à copier ci-dessous. Signaler un blocage immédiatement. Ne jamais publier de sauvegarde personnelle ni de secret.
5. Ouvrir une PR brouillon vers main. Le second lecteur vérifie le diff, rejoue un cas nominal et un échec sur le SHA livré et indique ses réserves. Si le même compte GitHub est partagé, signer les commentaires du rôle. Une relecture technique ne vaut pas autorisation de fusion.

### Journal de mission

- Rôle et état (proposé, en cours, bloqué, à relire, vérifié)
- Ticket, branche, SHA, fichiers réservés
- Résultat observable et commandes exécutées
- Contrôles non exécutés et risques
- Prochaine action et responsable

Les vérifications à chaque reprise fonctionnent sans échange de conversations privées. Une tâche planifiée de suivi doit ignorer les événements déjà traités et signaler seulement les changements utiles.
