# Signalements et limites de la V110

## Suivi sur la branche V120

Les salons privés sont testés en boucle locale avec deux clients. La commande tactique partagée et la reconnexion à chaud restent hors du parcours validé. F8 reste réservé au solo. Les projections financières supposent le prochain marché inchangé. Une alerte de faillite signale une projection et ne garantit pas la date réelle d’un impayé. La simulation accélérée automatique mesure un scénario distinct de la cadence du rendu.

État documentaire à `46bafff`. L’[audit de parité](../prototypes/campagne31/PARITE-V101.md) et le [guide technique](../prototypes/campagne31/README.md) décrivent les contrôles réalisés. Les points ci-dessous sont classés selon ce que ces documents établissent.

## Écart fonctionnel

**Bataille partagée avec lieutenants**. L’entrée 40 de l’audit ne retrouve aucune équivalence validée. Les deux postes de campagne ne permettent pas de conclure que le partage du contrôle tactique fonctionne. Pour lever cet écart, vérifier attribution des unités, ordres distincts et résultat commun.

## Comportements attendus à distinguer d’une panne

| Observation | Vérification |
|---|---|
| Atlas seul ou ordres absents | Vérifier le démarrage du moteur local dans [liaison.gd](../prototypes/campagne31/liaison.gd) et les dépendances décrites dans l’[architecture](ARCHITECTURE.md). |
| Historique fiscal vide après une reprise V100 | Les nouveaux règlements alimentent progressivement le détail des douze derniers mois. Examiner le premier règlement après reprise. |
| Journal absent après import | Le journal d’interface et les dépêches appartiennent au point F5. Vérifier quel type de fichier a été chargé. Voir la [notice](../prototypes/campagne31/JOUER.txt). |
| F3, F4, F6 ou F7 inaccessibles à deux | Ces écrans sont réservés au solo. Comparer avec la même édition en solo. |
| Détail rural différent outre-mer | Le rendu détaillé est plus riche en Europe. Les plans urbains et motifs de culture ne traduisent pas tous les changements de saison et d’urbanisme. |

## Essais manquants

- Deux postes ont été essayés sur un seul ordinateur. Le [contrôle réseau](../prototypes/campagne31/outils/valider-reseau.cjs) doit être complété par deux PC. Le réseau local reste expérimental.
- Les verdicts ont été préparés par situation. Une partie continue jusqu’au 11 avril 1713 reste à observer. Même prudence pour les successions et les carrières longues.
- Le [contrôle de reprise](../prototypes/campagne31/outils/essai_reprise104.gd) utilise un point témoin V100 et altère son profil jetable. La compatibilité de toutes les archives web reste inconnue.

## Consigner une anomalie

Relever révision, édition, scénario, pays, date, mode, étapes minimales, attendu et observé. Joindre une capture ou un journal expurgé et l’essai concerné. Reproduire sur copie isolée du point de départ. Après correction, conserver le cas de régression et la révision qui l’a résolu.
