#!/usr/bin/env bash
# test/run-all.sh — lance l'ensemble des tests :
#   1. test-phases.sh        : tests OK / KO du placement des réglages (bash) ;
#   2. run-equivalence.sh    : contrôle structurel des deux phases ;
#   3. ERT (emacs --batch)   : syntaxe, matrice MY_ENV, capture, phase 2, agenda par tag.
#
# Usage : test/run-all.sh   (code 0 si tout réussit)
# Prérequis : emacs dans le PATH. Doom n'est pas nécessaire.

set -uo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
status=0

echo "== 1/3 placement des réglages (test-phases.sh)"
bash "$TEST_DIR/test-phases.sh" || status=1

echo
echo "== 2/3 contrôle structurel (run-equivalence.sh)"
bash "$TEST_DIR/run-equivalence.sh" || status=1

echo
echo "== 3/3 tests ERT"
# ert-run-tests-batch-and-exit termine Emacs avec le code 0 (tout OK) ou 1.
emacs --batch -Q -L "$TEST_DIR" \
  -l ert \
  -l "$TEST_DIR/test-syntax.el" \
  -l "$TEST_DIR/test-env.el" \
  -l "$TEST_DIR/test-org.el" \
  -f ert-run-tests-batch-and-exit || status=1

echo
if [ "$status" -eq 0 ]; then
  echo "TOUS LES TESTS RÉUSSISSENT"
else
  echo "ÉCHEC : voir les sections ci-dessus"
fi
exit "$status"
