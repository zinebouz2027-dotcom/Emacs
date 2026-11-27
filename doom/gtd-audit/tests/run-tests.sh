#!/usr/bin/env sh
# Lance les tests de l'audit GTD. Usage : ./run-tests.sh [chemin-emacs]
cd "$(dirname "$0")" || exit 1
"${1:-emacs}" --batch -Q -l run-tests.el
