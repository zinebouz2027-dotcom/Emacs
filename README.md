# Configuration Doom Emacs — Org, agenda et capture

Configuration personnelle de [Doom Emacs](https://github.com/doomemacs/doomemacs)
centrée sur Org mode : capture de tâches, agendas personnalisés (matrice
d'Eisenhower, projets, revues GTD) et suivi du temps.

La configuration Doom se trouve dans le sous-répertoire `doom/` (c'est le
`DOOMDIR`).

## Structure

| Fichier | Rôle |
|---|---|
| `doom/init.el` | Modules Doom activés (`doom!`). Lancer `doom sync` après modification. |
| `doom/packages.el` | Paquets supplémentaires : dogears, org-roam-ui, org-ai, org-drill, org-gtd. |
| `doom/config.el` | Point d'entrée : charge `lisp/` dans un ordre précis (deux phases). |
| `doom/lisp/my-log.el` | Journal de démarrage (`mylog`), utile sous Windows. |
| `doom/lisp/my-env.el` | Répertoires et thème selon la variable `MY_ENV`. |
| `doom/lisp/my-ui.el` | Polices, lignes, fenêtre. |
| `doom/lisp/my-editing.el` | Comportement de l'édition. |
| `doom/lisp/my-org.el` | Réglages Org de base (avant chargement d'Org). |
| `doom/lisp/my-agenda.el` | Vues d'agenda `e…` (Eisenhower, projets, weekly review, détente). |
| `doom/lisp/my-navigation.el` | dogears, raccourcis globaux, accès rapide aux fichiers. |
| `doom/lisp/my-roam.el` | Org-roam et org-roam-ui (phase 1). |
| `doom/lisp/my-org-late.el` | Chemins des fichiers Org, org-drill, org-roam (phase 2). |
| `doom/lisp/my-capture.el` | Modèles de capture (phase 2). |
| `doom/lisp/my-agenda-tag.el` | Agenda à la volée pour un tag (`M-a`) et copie/revue (`M-A`). |
| `doom/batch.el` | Brouillon non chargé par `config.el` (fonctions utilitaires d'agenda par tag). |
| `doom/test/` | Vérification du placement des réglages entre les deux phases. |

## Ordre de chargement en deux phases

`config.el` charge `(require 'org-drill)` au milieu de sa liste, ce qui
charge Org et exécute la configuration Org / Org-roam de Doom. Deux phases en
découlent :

- **Phase 1** (avant Org) : réglages de base, agendas, navigation, Org-roam.
- **Phase 2** (après Org) : réglages qui doivent **écraser** ceux de Doom,
  comme `org-capture-templates`, `org-default-notes-file` et
  `org-roam-node-display-template`.

Un réglage de phase 2 placé en phase 1 serait silencieusement écrasé.
Le script `doom/test/run-equivalence.sh` détecte ce cas.

## Scripts (Ubuntu)

| Script | Rôle |
|---|---|
| `scripts/cloner.sh [dossier]` | Clone le dépôt (défaut : `~/Repos/Emacs`) et affiche la ligne `DOOMDIR` à ajouter. |
| `scripts/mettre-a-jour.sh [dossier]` | Récupère les derniers commits (`git pull --rebase`). Les commits automatiques locaux sont conservés. Rien n'est poussé. |

Après un clone, ajouter à `~/.bashrc` la ligne `export DOOMDIR="…/Emacs/doom"`
puis lancer `doom sync`. Le dépôt doit rester à l'emplacement où il a été cloné,
car `my-autocommit.el` le commite à chaque sauvegarde.

## Variable d'environnement `MY_ENV`

| Valeur | Effet |
|---|---|
| `PERSO` | Répertoires personnels (sinon : répertoires « travail »). |
| `WHITE` | Thème clair (`doom-one-light`). |
| `RO` | Thème clair, et tout fichier ouvert est en lecture seule. |

Sous MSYS2 (`MSYSTEM=MINGW64`), les chemins Windows sont utilisés.

## Installation

1. Installer Doom Emacs (voir la documentation officielle).
2. Copier le contenu de `doom/` dans le `DOOMDIR` (par défaut `~/.config/doom/`),
   ou pointer `DOOMDIR` vers ce dossier.
3. Lancer `doom sync`, puis redémarrer Emacs (ou `SPC h r r`).

## Tests

```sh
doom/test/run-equivalence.sh
```

Le script exige `emacs` dans le `PATH` et ne démarre pas Doom. Il vérifie :

1. que chaque fichier chargé par `config.el` existe et se lit correctement ;
2. qu'aucune variable de phase 2 n'est affectée en phase 1 ;
3. que chaque variable de phase 2 est bien affectée en phase 2.

## Points d'attention

- `doom/lisp/my-navigation.el` contient des chemins Windows en dur
  (`c:/Users/…`) pour les fonctions d'accès rapide aux fichiers. Ils ne
  fonctionnent que sur la machine d'origine.
- `doom/batch.el` n'est pas chargé ; il duplique en partie `my-agenda-tag.el`
  et `my-agenda.el`. À conserver comme référence ou à supprimer.
- Les identifiants Org (`:ID:`) des modèles de capture et des fichiers
  pointent vers des nœuds de la base personnelle : ils ne sont valables que
  pour cette base.
