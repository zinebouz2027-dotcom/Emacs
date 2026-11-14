# Instructions pour Claude — configuration Doom Emacs

## Contexte

Configuration personnelle de Doom Emacs centrée sur Org mode (capture, agenda,
suivi du temps). Le DOOMDIR est le dossier `doom/`. Le détail des fichiers est
dans `README.md`.

## Règles impératives

1. **Phases de `config.el`.** Les réglages `org-capture-templates`,
   `org-default-notes-file` et `org-roam-node-display-template` doivent être
   affectés en phase 2 (`lisp/my-org-late.el` ou `lisp/my-capture.el`), après
   `(require 'org-drill)`. Jamais en phase 1, où Doom les écraserait.
2. **Code d'origine intouchable.** Ne modifier aucun fichier existant sans
   demande explicite de l'utilisateur. Les ajouts vont dans de nouveaux fichiers
   ou dans un commit séparé.
3. **Tests avant tout commit.** Lancer `doom/test/test-phases.sh` et ne committer
   que si les deux tests (OK et KO) réussissent.
4. **Une modification à la fois.** Un commit par changement de nature différente
   (fonctionnalité, renommage, nettoyage).

## Commits

- Message en français : une ligne de résumé, puis un corps explicatif si nécessaire.
- Terminer chaque message par :

  ```
  Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_011oVJnUC3R4xuYFePe8PpJM
  ```

- Identité git : `zinebouz2027-dotcom <zinebouz2027-dotcom@users.noreply.github.com>`.

## Sensibilité

- `doom/batch.el` et `doom/lisp/my-navigation.el` contiennent des chemins
  personnels et professionnels en dur (OneDrive, nom d'utilisateur Windows,
  initiales de collègues). Ne pas les étendre et ne pas les reproduire dans
  d'autres fichiers. Signaler toute modification qui les toucherait.
- Les identifiants Org (`:ID:`) pointent vers la base personnelle de
  l'utilisateur : ne pas en inventer.

## Réponses

- Répondre en français.
- Pour un bug, demander le message d'erreur exact et la valeur de `MY_ENV`
  si elles manquent.
- Montrer le diff avant de committer.
