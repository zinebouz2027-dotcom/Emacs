#!/usr/bin/env bash
# test/run-equivalence.sh — vérifie que les réglages restent dans la bonne phase
# de config.el (avant ou après le chargement d'Org).
#
# Usage :  test/run-equivalence.sh
# Sortie : code 0 si tout est conforme, 1 sinon, 2 si l'environnement est incomplet.
#
# Ce script ne lance pas Doom : il contrôle la structure des fichiers (voir
# test/check-phases.el). Il ne prouve pas que Emacs produit exactement les mêmes
# valeurs au démarrage ; pour cela, lancer Emacs avec Doom et comparer
# `SPC h v' sur les variables concernées.

set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOOMDIR="$(cd "$TEST_DIR/.." && pwd)"

if ! command -v emacs >/dev/null 2>&1; then
  echo "emacs est introuvable dans le PATH" >&2
  exit 2
fi

DOOMDIR="$DOOMDIR" emacs --batch -Q -l "$TEST_DIR/check-phases.el"
