---
name: ajouter-contenu
description: Ajouter du contenu (pays, compagnie, région, unité, événement, personnage) sans toucher au code. À utiliser quand une demande ajoute des éléments au monde plutôt que des règles.
---

1. Chercher où vit le même type de contenu : `rg -l "<exemple existant>" prototypes/campagne31 carte`. Le contenu doit être une donnée (dictionnaire, JSON, ressource), pas une branche `if` dans le code.
2. Si ce type de contenu est encore écrit dans le code, d'abord le sortir en donnée dans une PR à part, avec un test qui vérifie que rien ne change.
3. Ajouter l'élément en recopiant la forme d'un élément voisin. Vérifier les dates (1607 à 1815) et les noms d'époque.
4. Ajouter un test qui charge la donnée et vérifie ses champs obligatoires.
5. Si l'élément se voit sur la carte ou à l'écran, faire une capture avec `capture-en-jeu`.
