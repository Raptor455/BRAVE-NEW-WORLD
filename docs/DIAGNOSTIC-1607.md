# Quelle version ai-je lancée ?

[Suivi #19](https://github.com/Raptor455/BRAVE-NEW-WORLD/issues/19) · [Dernière version publiée](https://github.com/Raptor455/BRAVE-NEW-WORLD/releases/latest) · [Empreintes SHA-256](essais-1607/distributions.json)

Sur Windows, ouvrir **Brave New World** depuis le raccourci installé. Le fichier dont le nom contient « installation » sert à installer. Lire la version dans le titre et utiliser F10 à partir de la .4. Après téléchargement, sauvegarder, fermer entièrement le jeu, puis relancer le même raccourci. Dans une campagne solo de 1607, ouvrir Marine et chercher la Compagnie de l’Atlantique.

| Tag et commit | Contenu attendu | Constat sur le paquet extrait |
|---|---|---|
| v233.0.3 · 10c5899 | Avant #25 et #26 | Ancien accueil « Roma Delenda Est », sans F10 de mise à jour |
| v233.0.4 · 33002b5 | #25 intégré par 4ca48ca, puis #26 | Accueil Brave New World, version du lanceur et F10, sans Compagnie |
| v233.0.5 · eb91e8a | #27, identique à main au contrôle | La Compagnie est accessible par Marine et Outre-mer |

Les trois installateurs contiennent leur version complète dans package.json. Les trois pages de chaque archive app.asar correspondent aux sources du tag assemblées et préparées hors ligne, à la conversion LF vers CRLF près. Les fichiers bruts diffèrent. L’installeur .5 fait 170 090 206 octets et son SHA-512 correspond à latest.yml. Son resources/app.asar a pour SHA-256 `4b784523ecff7c8f276b953d57b9fc2919677c8857ca4cfd989ba52b0f876faf`.

Pour reproduire, extraire le NSIS puis resources/app.asar dans un dossier séparé. Sur le tag voulu, préparer les dépendances de la même manière que dans installeur.yml, puis exécuter les commandes suivantes avec des dossiers de travail dédiés.

```sh
python3 outils/assembler.py --verifier
python3 installeur/preparer_jeu.py . ../vendor ../attendu
python3 outils/controle/distribution.py ../attendu ../extrait/jeu
```

L’option `--strict` exige des octets identiques. En jeu, le contrôle est toujours strict. À ce stade le signalement sur le PC reste inexpliqué. Pistes à distinguer par le titre, F10, la cible du raccourci et le SHA-256 de l’archive locale : ancienne installation, réouverture du programme d’installation, téléchargement incomplet ou redémarrage en attente. VERSION.txt reste commun aux trois tags.

## Candidat du lot 0 sur eb91e8a

Accueil et menu Partie ouvrent « À propos ». Le lanceur lit sa propre version. Le préparateur enregistre la version du contenu, le commit complet, le canal et les empreintes après transformation. Sans métadonnées, le paquet local reste identifié comme incomplet. Le navigateur ordinaire affiche son édition. Le diagnostic distingue la dernière réponse HTML servie dans la session et les pages encore lues sur disque. Il ne mesure ni le DOM après exécution ni les données de carte. Ce contrôle de cohérence ne garantit pas l’authenticité du paquet. La copie reste locale.

Captures du jeu à 1 600 × 900, accueil sans sauvegarde, zoom navigateur 100 %, Chromium 131 Linux. Avant, pages extraites de .5. Après, préparation locale avec réponse du diagnostic simulée en HTTP, numéro et révision à zéro pour l’essai.

| Avant | Après |
|---|---|
| ![Accueil .5](essais-1607/diagnostic-avant.jpg) | ![Accueil candidat](essais-1607/diagnostic-apres.jpg) |

![Panneau de contrôle sur données de test](essais-1607/diagnostic-jeu.jpg)

## Validation avant toute fusion

- Assemblage et vérification réussis. Node 22, huit tests de mise à jour et de diagnostic réussis. Six contrôles indépendants réussis (atelier1607, atlantique, communautes, couleurs1607, exploration et juridictions).
- Playwright 1.63.0 avec Chromium 131 de secours, rendu logiciel. Accueil, copie, Échap puis Partie et fermeture vérifiés. Le bouton interne masqué bMenu ne constitue pas une cible de clic valide, le passage par Échap fonctionne. Contrôles ciblés du dépôt réussis avec `seul=atlantique` (reprise et livraison de 12 unités à Port-Royal) et `seul=projection` (perte de contexte, retour Canvas, écarts moyens par canal de 0,48/255 dans les Alpes et 0,34/255 en Italie). Le résultat de la suite complète doit être lu dans les contrôles de la PR.
- Le workflow d’essai Windows est réservé aux PR sur machines jetables. Il construit sans publication un candidat 999.0.0, canal essai. Parcours propre et installation par-dessus la .5 avec copie de la sauvegarde de test. Vérifier les deux résultats, le hachage de l’archive ciblée par le raccourci, le démarrage après fermeture et les valeurs de campagne. Le pilote lance la cible résolue du raccourci.
- Sur VM Windows avec instantané et copie du profil du jeu fermé, vérifier aussi le double-clic habituel. Tester la mise à jour automatique .4 vers .5 via F10, déconnecter le réseau en cours de téléchargement, fermer, relancer hors ligne et retrouver la partie. Reconnecter, finir le téléchargement, redémarrer, vérifier la Compagnie, la date et le trésor. Consigner les résultats sur #19 sans partager le profil. L’installation silencieuse par-dessus une version ne teste pas ce transfert.
- Revenir en arrière en écartant le brouillon et en restaurant l’instantané de test. Aucun changement de format de sauvegarde. Ne fusionner ni publier avant validation.

## État du plan sur la base eb91e8a

La PR #25 et les rapports REFONTE-1607 et RENDU-1607 décrivent des étapes antérieures. Les mentions de brouillon dans ESSAIS-1607 sont historiques. Les tickets de suivi ne constituent pas des validations.

| Lot | Livré et vérifié | Présent à tester | Manquant ou non établi |
|---|---|---|---|
| 0 · #19 | Tags, trois paquets, témoin Compagnie | F10 sur PC, candidat À propos de cette PR | Preuve sur le PC concerné, mise à jour interrompue |
| 1 · 0–5 min | Entrée milan dans 110-lieux-1607 | Place d’armes sous contrôle espagnol dans les données | Cours d’eau et deux accès attestés, graine, sauvegarde, dépêche, coûts et choix |
| 1 · 5–15 min | Bataille Pike & Shot jouable en test | Siège existant | Repères communs, lettre du conseil, bilan idempotent, trois issues |
| 2 · #14 et #20 | Projection nord, clics Alpes et Italie, repli Canvas | Niveaux de détail et itinéraires | Comparaison complète à trois zooms en mouvement |
| 2 · provinces | Contrôle des juridictions existantes | Zones indicatives de 150-juridictions | Sources et incertitudes par territoire, enclaves, Italie et Allemagne exhaustives |
| 2 · #16 et #17 | Déploiement et combat simulé | Terrain et figurines existants | Concordance des trois repères avec la campagne, fatigue, ambiance et accessibilité à auditer |
| 2 · #22 et #24 | Accueil 1607 de la .5 | Interfaces et chargements | Audit des scénarios de compatibilité et textes résiduels, dépêches |
| 3 · #23 et #21 | Contrôles isolés de l’atelier | Composition et sièges | Réouverture avec coûts identiques, annulation, bilan civil et effets durables |
| 3 · IA et gazette | Reprise d’un convoi | Accords, journal et décisions IA | Incident comparé, mémoire persistante vérifiée et articles liés aux décisions |
| 4 · moteur | Comparaison Canvas et WebGL sur Linux | Banc Godot séparé | Parité sur un PC de référence, trois passages de 60 s, mémoire, cinq joueurs |
| 4 · régression | Assemblage, tests ciblés et reprise | Suite complète et CI Windows | Réseau distant et interruption réelle |

La prochaine décision de scénario dépend de la présence vérifiable des accès et de l’eau sur la carte. La position d’un libellé politique ne suffit pas à choisir le terrain.

### Résultats Windows du 12 décembre 2026

Sur le candidat 759e152, [les deux parcours Windows ont réussi](https://github.com/Raptor455/BRAVE-NEW-WORLD/actions/runs/48985480707). Le test propre vérifie deux lancements et celui de reprise vérifie la .5 puis deux lancements du candidat. Le jour, le trésor, le camp et l’état de démarrage enregistrés sont comparés avant de continuer. La simulation peut progresser après reprise. Les tests utilisent la cible résolue du raccourci et un compte de test hébergé.

Le contrôle supplémentaire de coupure sert à l’ancienne installation uniquement les deux premiers Mio du véritable candidat, au moyen d’un serveur local temporaire. Il coupe la connexion, restaure la configuration initiale, puis vérifie que la .5 peut être relancée et retrouver sa partie avant de poursuivre l’installation NSIS. Le résultat de cette étape se lit dans le passage correspondant au dernier commit de la PR. Ce passage ne mesure pas la disponibilité du réseau GitHub du joueur.
