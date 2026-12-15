# V119 · Salons privés à deux

Campagne du monde, 1er mars 1607. Le lanceur et la campagne doivent tous deux inclure le salon V119. L’édition antérieure reste utilisable à deux sur le même PC.

## Deux PC sur un réseau privé

1. Sur l’ordinateur de l’hôte, ouvrir **À deux → Créer un salon**. Choisir l’adresse IPv4 du réseau commun, puis **Deux couronnes** ou **France partagée**.
2. Pour deux couronnes, attribuer deux pays différents parmi la France, l’Angleterre, l’Espagne, les Provinces-Unies et le Portugal. Avec la France partagée, le partenaire commande le deuxième général français.
3. Choisir **Créer l’invitation** puis **Copier le code**. Le transmettre en privé. Pour une saisie manuelle, les espaces et les tirets sont facultatifs. Un clic sur le code permet de le sélectionner si la copie automatique est indisponible.
4. Sur le deuxième PC, utiliser **À deux → Rejoindre**, coller le code puis valider. Garder le salon ouvert pendant l’attente. L’invitation expire après deux minutes. Fermer le salon la révoque. Les deux postes démarrent automatiquement après authentification.

Les deux PC doivent avoir la même édition de campagne et pouvoir communiquer directement sur leur réseau privé. Le lanceur propose uniquement des interfaces IPv4 privées. Le code groupé conserve les 128 bits de la clé éphémère et ajoute une somme de contrôle pour détecter une faute de transcription. Le transport TLS et les rôles du protocole historique sont conservés. La saisie accepte également le code classique de Reseau.cmd. Le mode réseau ne fournit ni découverte publique, ni relais Internet.

## Qui commande

L’hôte règle le temps. L’invité prépare et valide les marches de ses généraux, avec une vue filtrée de son propre pays en mode deux couronnes. Les ordres interdisent la commande des troupes du partenaire. Les raccourcis B et N restent indisponibles en coopération. Le coordinateur conserve les rencontres de campagne sous la responsabilité de l’hôte et refuse les commandes de bataille de l’invité. La coopération n’ajoute pas de combat tactique simultané.

Après une déconnexion, la campagne se suspend. L’hôte peut en conserver un point solo avec F5 hors bataille. Dans une partie à deux couronnes, le partenaire repasse sous IA. Le retour en solo peut dévoiler des données auparavant séparées et invalide l’autorisation de l’invité. La reconnexion à chaud est désactivée.

### Reprendre ensemble le dernier point français

Une fois la sauvegarde F5 terminée, quitter la campagne. Dans **À deux → Créer un salon → Mode de jeu**, choisir **France partagée · Dernier F5** et transmettre une nouvelle invitation. Les deux joueurs retrouvent la campagne française à la date du point. Le moteur réattribue les généraux français disponibles selon leur identifiant. L’invité reçoit le deuxième, qui peut avoir changé depuis la précédente session. L’hôte garde les autres.

Le salon vérifie le point principal signé par Godot, avant toute invitation. Il faut une campagne mondiale française de 1607 en solo, hors bataille, non terminée, avec au moins deux chefs disponibles. Le fichier, le chemin, le journal local et les dépêches de la fenêtre restent chez l’hôte. La lecture ne modifie rien. Si le point est invalide, utiliser la reprise de secours en solo puis refaire F5. Les options **Deux couronnes** et **France partagée** sans mention de F5 démarrent une nouvelle partie.

**Sur ce PC** conserve les deux fenêtres françaises sans ouvrir de port réseau. Aucune migration de sauvegarde n’est requise.

## Contrôles

- `node --test installeur/salon.test.js` couvre les interfaces admissibles, les choix des couronnes et la séparation des trois commandes de démarrage.
- Depuis la racine Git et dans un profil de test configuré avec BNW_PROFIL_ISOLE=oui, BNW_MONDE, BNW_MESURES, NODE_PATH et PLAYWRIGHT_BROWSERS_PATH, exécuter `node prototypes/campagne31/outils/valider-salon119.cjs`. Les deux clients travaillent sur la boucle locale. Le scénario Espagne et Provinces-Unies, le scénario Portugal et France puis la France partagée contrôlent l’horloge, les droits, la suspension et la sauvegarde solo après départ.
- Ajouter `--reprise` à ce contrôle pour créer un profil jetable sous BNW_MESURES, avec GODOT défini pour une copie sans moteur embarqué. Le test fait enregistrer le point par Godot après le départ de l’invité, puis vérifie la nouvelle invitation, la date des deux postes, les chefs, l’intégrité du fichier et les refus.
- Le test ne couvre pas une liaison entre deux machines physiques, les pare-feu domestiques ou une bataille réelle en réseau. Le lanceur et le paquet Godot sont à distribuer ensemble pour exposer le nouveau menu.
