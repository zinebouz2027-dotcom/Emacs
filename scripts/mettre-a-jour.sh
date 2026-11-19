#!/usr/bin/env bash
# mettre-a-jour.sh — récupère les dernières modifications de la configuration.
#
# Usage (Ubuntu) :  scripts/mettre-a-jour.sh [dossier_du_clone]
# Défaut : ~/Repos/Emacs
#
# Les commits automatiques locaux (my-autocommit) sont rejoués par-dessus les
# modifications distantes (git pull --rebase). Rien n'est poussé.

set -euo pipefail

CIBLE="${1:-$HOME/Repos/Emacs}"

if [ ! -d "$CIBLE/.git" ]; then
  echo "$CIBLE n'est pas un clone git. Lancez scripts/cloner.sh d'abord." >&2
  exit 1
fi

cd "$CIBLE"

if [ -n "$(git status --porcelain)" ]; then
  echo "Modifications non commitées détectées : elles seront mises de côté puis restaurées (--autostash)."
fi

ANCIEN="$(git rev-parse --verify -q origin/main || echo none)"

git fetch --quiet origin main

if ! git pull --rebase --autostash --quiet origin main; then
  echo >&2
  echo "Conflit pendant la mise à jour. Résolvez-le puis :" >&2
  echo "  git status                 (voir les fichiers en conflit)" >&2
  echo "  git add <fichiers>  puis  git rebase --continue" >&2
  echo "  ou abandonner : git rebase --abort" >&2
  exit 1
fi

NOUVEAU="$(git rev-parse origin/main)"

if [ "$ANCIEN" = "$NOUVEAU" ]; then
  echo "Déjà à jour avec origin/main."
  exit 0
fi

if [ "$ANCIEN" = "none" ]; then
  echo "Première mise à jour depuis origin/main."
else
  echo "Nouveaux commits distants : $(git rev-list --count "$ANCIEN..$NOUVEAU")"
  git diff --stat "$ANCIEN" "$NOUVEAU" | tail -n 20
  if git diff --name-only "$ANCIEN" "$NOUVEAU" | grep -qE '^doom/(init|packages)\.el$'; then
    echo
    echo "init.el ou packages.el a changé : lancez 'doom sync', puis redémarrez Emacs."
  else
    echo
    echo "Redémarrez Emacs, ou lancez M-x doom/reload (SPC h r r)."
  fi
fi
