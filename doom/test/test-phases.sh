#!/usr/bin/env bash
# test/test-phases.sh — tests automatiques de run-equivalence.sh.
#
#   Test OK : la configuration telle qu'elle est doit être conforme (code 0).
#   Test KO : un réglage de phase 2 placé en phase 1 doit être refusé (code 1).
#
# Le test KO travaille sur une copie temporaire : le dépôt n'est jamais modifié.
# Usage : test/test-phases.sh   (code 0 si les deux tests réussissent)

set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOOMDIR="$(cd "$TEST_DIR/.." && pwd)"
CHECK="$TEST_DIR/run-equivalence.sh"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

failures=0

# run_check DOSSIER : lance le contrôle sur DOSSIER, renvoie son code de sortie
run_check() {
  "$1/test/run-equivalence.sh" >"$WORK/last.log" 2>&1
  return $?
}

# --- Test OK -----------------------------------------------------------------
cp -a "$DOOMDIR" "$WORK/ok"
if run_check "$WORK/ok"; then
  echo "PASS  test OK : configuration conforme acceptée"
else
  echo "FAIL  test OK : configuration conforme refusée"
  cat "$WORK/last.log"
  failures=$((failures + 1))
fi

# --- Test KO -----------------------------------------------------------------
cp -a "$DOOMDIR" "$WORK/ko"
# Réglage de phase 2 injecté dans un fichier de phase 1 (sera écrasé par Doom)
printf '\n(setq org-default-notes-file "/tmp/ko.txt")\n' >> "$WORK/ko/lisp/my-org.el"
if run_check "$WORK/ko"; then
  echo "FAIL  test KO : réglage de phase 2 en phase 1 non détecté"
  failures=$((failures + 1))
else
  if grep -q "org-default-notes-file" "$WORK/last.log"; then
    echo "PASS  test KO : réglage de phase 2 en phase 1 refusé"
  else
    echo "FAIL  test KO : refusé, mais pour une autre raison"
    cat "$WORK/last.log"
    failures=$((failures + 1))
  fi
fi

if [ "$failures" -eq 0 ]; then
  echo "Tous les tests réussissent."
  exit 0
fi
echo "$failures test(s) en échec."
exit 1
