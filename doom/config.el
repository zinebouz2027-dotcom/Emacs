;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!
;;
;; Ce fichier ne fait que charger les modules de lisp/, DANS UN ORDRE PRÉCIS.
;;
;; ┌──────────────────────────────────────────────────────────────────────────┐
;; │ L'ORDRE COMPTE. La configuration se déroule en deux phases séparées par   │
;; │ (require 'org-drill) : charger org-drill charge Org, ce qui exécute la     │
;; │ configuration Org / Org-roam de Doom (qui fixe ses propres valeurs pour   │
;; │ org-capture-templates, org-default-notes-file,                           │
;; │ org-roam-node-display-template, …).                                      │
;; │  - Phase 1 : réglages faits AVANT ce chargement.                         │
;; │  - Phase 2 : réglages qui doivent ÉCRASER ceux de Doom.                  │
;; │ Ne pas déplacer un réglage d'une phase à l'autre sans le vouloir :        │
;; │ test/run-equivalence.sh le détecte.                                     │
;; └──────────────────────────────────────────────────────────────────────────┘

;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets.
;;(setq user-full-name "John Doe"
;;      user-mail-address "john.doe@aol.com")

;;;; ── Phase 1 : avant le chargement d'Org ──────────────────────────────────

(load! "lisp/my-log")          ; journal de démarrage (fonction `mylog')
(load! "lisp/my-env")          ; MY_ENV, répertoires, thème, mode lecture seule
(load! "lisp/my-ui")           ; polices, affichage, fenêtre
(load! "lisp/my-editing")      ; comportement de l'édition
(load! "lisp/my-org")          ; réglages Org de base
(load! "lisp/my-agenda")       ; vues d'agenda personnalisées
(load! "lisp/my-navigation")   ; dogears, raccourcis, accès rapide aux fichiers
(load! "lisp/my-roam")         ; Org-roam et org-roam-ui

;;;; ── Phase 2 : après le chargement d'Org ──────────────────────────────────

;; ⚠ Charge Org (et donc la configuration Org / Org-roam de Doom).
(require 'org-drill)

(load! "lisp/my-org-late")     ; fichiers Org, org-drill, org-roam (écrase Doom)
(load! "lisp/my-capture")      ; modèles de capture
(load! "lisp/my-agenda-tag")   ; agenda à la volée pour un tag (M-p M-a)
(load! "lisp/my-autocommit")   ; commit git automatique à chaque sauvegarde
(load! "lisp/gtd-audit")
(load! "lisp/inbox-mail")   ; nettoyage des inbox
