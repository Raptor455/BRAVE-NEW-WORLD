---
name: ecran-simple
description: Concevoir ou retoucher un écran ou un menu du jeu avec peu de boutons, sur le modèle d'EU4. À utiliser pour toute interface.
---

Principe de Baptiste : jeu profond, prise en main simple, peu de boutons.

1. Avant de coder, écrire en une phrase ce que le joueur doit pouvoir faire sur cet écran. Tout bouton qui ne sert pas cette phrase part ailleurs ou disparaît.
2. Compter les boutons visibles avant et après. Le nombre doit baisser ou rester égal, sauf accord de Baptiste.
3. L'information se montre au survol (infobulle) plutôt que dans un panneau de plus. Une action rare va dans un menu, pas dans la barre.
4. L'écran lit l'état et envoie des commandes. Aucune règle de jeu dans un script d'interface.
5. Capture avant et après avec la skill `capture-en-jeu`, et dire dans la PR combien de boutons ont été retirés.
