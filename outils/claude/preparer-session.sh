#!/usr/bin/env bash
# Prépare une session Claude Code dans le cloud (hook SessionStart) :
# - Godot 4.7.2 Linux, depuis github.com/godotengine/godot-builds (source officielle),
#   empreinte SHA-512 vérifiée contre la valeur publiée avec cette version ;
# - xvfb et Mesa (paquets Ubuntu officiels) pour les captures sans écran ;
# - premier import du projet Godot, nécessaire aux tests.
# Ne fait rien sur un PC (seulement si CLAUDE_CODE_REMOTE=true). Ne télécharge rien d'autre.
set -uo pipefail
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0

VERSION=4.7.2
SHA512=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
NOM="Godot_v${VERSION}-stable_linux.x86_64"
DOSSIER="$HOME/.local/share/bnw-godot/$VERSION"
RACINE="${CLAUDE_PROJECT_DIR:-$(pwd)}"

if [ ! -x "$DOSSIER/$NOM" ]; then
  tmp=$(mktemp -d)
  if curl -sSfL --retry 3 -o "$tmp/godot.zip" \
      "https://github.com/godotengine/godot-builds/releases/download/${VERSION}-stable/${NOM}.zip" \
     && echo "$SHA512  $tmp/godot.zip" | sha512sum -c --quiet -; then
    mkdir -p "$DOSSIER" && python3 -m zipfile -e "$tmp/godot.zip" "$DOSSIER" && chmod +x "$DOSSIER/$NOM"
  else
    echo "Godot non installé : téléchargement impossible ou empreinte inattendue." >&2
  fi
  rm -rf "$tmp"
fi
if [ -x "$DOSSIER/$NOM" ]; then
  mkdir -p "$HOME/.local/bin" && ln -sf "$DOSSIER/$NOM" "$HOME/.local/bin/godot"
  if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
    echo "export PATH=\"\$HOME/.local/bin:\$PATH\"" >> "$CLAUDE_ENV_FILE"
    echo "export GODOT=\"$DOSSIER/$NOM\"" >> "$CLAUDE_ENV_FILE"
  fi
fi

if ! command -v xvfb-run >/dev/null || ! dpkg -s libgl1-mesa-dri >/dev/null 2>&1; then
  if sudo -n true 2>/dev/null; then
    sudo -n apt-get update -qq >/dev/null 2>&1
    sudo -n apt-get install -y -qq xvfb xauth libgl1-mesa-dri >/dev/null 2>&1 \
      || echo "xvfb ou Mesa non installés : captures indisponibles." >&2
  fi
fi

PROJET="$RACINE/prototypes/campagne31"
if [ -x "$DOSSIER/$NOM" ] && [ -f "$PROJET/project.godot" ] && [ ! -d "$PROJET/.godot/imported" ]; then
  timeout 400 "$DOSSIER/$NOM" --headless --path "$PROJET" --import >/dev/null 2>&1 \
    || echo "Import du projet Godot incomplet." >&2
fi
echo "Session BNW prête : $("$HOME/.local/bin/godot" --version 2>/dev/null || echo 'Godot absent')"
exit 0
