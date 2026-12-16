#!/usr/bin/env bash
# Récupère les données de carte Godot (dossier ignoré prototypes/campagne31/donnees)
# depuis le dernier artefact « donnees-godot » du flux GitHub Godot sur main.
# Sert aux captures dans une session sans Chromium : la carte s'affiche, sans moteur
# de campagne (mode atlas). Pour une capture avec la campagne complète, utiliser la CI.
set -euo pipefail
RACINE="$(git rev-parse --show-toplevel)"
CIBLE="$RACINE/prototypes/campagne31/donnees"
DEPOT="${BNW_DEPOT:-Raptor455/BRAVE-NEW-WORLD}"
BRANCHE="${1:-main}"
if [ -d "$CIBLE" ] && [ -n "$(ls -A "$CIBLE")" ]; then
  echo "Données déjà présentes : $CIBLE"; exit 0
fi
id=$(gh api "repos/$DEPOT/actions/artifacts?name=donnees-godot&per_page=30" \
  --jq "[.artifacts[] | select(.expired == false and .workflow_run.head_branch == \"$BRANCHE\")][0].id")
if [ -z "$id" ] || [ "$id" = "null" ]; then
  echo "Aucun artefact donnees-godot pour $BRANCHE : lancer le flux Godot." >&2; exit 1
fi
tmp=$(mktemp -d)
gh api "repos/$DEPOT/actions/artifacts/$id/zip" > "$tmp/donnees.zip"
mkdir -p "$CIBLE" && python3 -m zipfile -e "$tmp/donnees.zip" "$CIBLE"
rm -rf "$tmp"
echo "Données de carte installées dans $CIBLE (artefact $id)"
