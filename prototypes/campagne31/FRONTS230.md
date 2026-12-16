# V221–230 · Lignes défensives et secours

En 1607, sélectionner la Couronne de France puis un lieu secondaire et ouvrir **Front**. La vue d’ensemble **Fronts** reste accessible dans la barre de carte.

- **V221–222** · Une province contestée, occupée ou conquise conserve son historique de pression. Une fois le calme revenu, le front subsiste sept jours. Les données sont enregistrées dans la campagne.
- **V223–224** · À 18 km, l'influence des armées de campagne est de un, deux ou trois points à partir de 100, 1 000 ou 3 000 hommes. Les forces adverses s'opposent. Le résultat est borné entre −3 et +3. La capture exige toujours une présence rapprochée. Une influence française positive ajoute dix hommes de défense par point et amortit l'usure locale.
- **V225–226** · Un fort français relié à un autre fort par trois liaisons au maximum reçoit un appui de 50 hommes. Les soutiens des forts ne se cumulent pas. Avec l'influence locale, le maximum atteint 80. La liaison apparaît en or sur la carte du lieu.
- **V227–228** · La stabilité et la population sont deux indices sur 100. La stabilité évolue chaque jour, les déplacements de population tous les cinq jours de conflit. Sous 75 de stabilité et sous 90 de population, les troubles peuvent ajouter chacun 1 or de pertes mensuelles pendant le conflit.
- **V229** · Secours provinciaux facultatifs. Pour 15 or, récupérer jusqu'à douze points de stabilité et quatre de population. Les secours amortissent les pertes pendant trente jours. Le versement doit être confirmé. Une province ne reçoit pas de second versement pendant cette période.
- **V230** · Réduction des calculs de la couche provinciale. Les tests de simulation et de carte rejouent l'occupation préparée de Valognes. Après quinze jours, le Cotentin est à 85 de stabilité et 97 de population. Avec les secours, il remonte à 97 et 100. Le scénario normal débute en paix.

Le validateur est dans `outils/valider-fronts230.cjs`. Pour lancer le parcours visuel isolé depuis la racine du dépôt, utiliser `.\bnw.cmd test lot --fichiers prototypes/campagne31/outils/essai_230.gd`. Les effectifs d'appui représentent une valeur de défense locale, sans création de régiment. Les indices ne constituent pas un recensement historique.
