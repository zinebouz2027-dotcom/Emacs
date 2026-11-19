#!/usr/bin/env bash
# cloner.sh — clone la configuration Doom Emacs sur ce PC.
#
# Usage (Ubuntu) :  scripts/cloner.sh [dossier_cible]
# Défaut : ~/Repos/Emacs
#
# Variable facultative : DOOM_REPO_URL (pour tester avec un autre dépôt).

set -euo pipefail

URL="${DOOM_REPO_URL:-https://github.com/zinebouz2027-dotcom/Emacs.git}"
CIBLE="${1:-$HOME/Repos/Emacs}"

if [ -d "$CIBLE/.git" ]; then
  echo "Déjà cloné dans $CIBLE. Utilisez scripts/mettre-a-jour.sh." >&2
  exit 1
fi

if [ -d "$CIBLE" ] && [ -n "$(ls -A "$CIBLE" 2>/dev/null)" ]; then
  echo "Le dossier $CIBLE existe et n'est pas vide : clone impossible." >&2
  exit 1
fi

mkdir -p "$(dirname "$CIBLE")"
git clone "$URL" "$CIBLE"

if [ -z "$(git -C "$CIBLE" config user.name || true)" ]; then
  echo "Attention : git n'a pas de nom d'utilisateur configuré (les commits automatiques échoueraient)." >&2
  echo "  git config --global user.name \"VotreNom\"" >&2
  echo "  git config --global user.email \"votre@adresse\"" >&2
fi

echo
echo "Clone terminé : $CIBLE"
echo
echo "Pour que Doom utilise cette configuration, ajoutez à ~/.bashrc (ou ~/.zshrc) :"
echo "  export DOOMDIR=\"$CIBLE/doom\""
echo "Puis, dans une nouvelle fenêtre de terminal : doom sync"
