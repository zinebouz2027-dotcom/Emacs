;;; my-ui.el --- Apparence : polices, affichage, fenêtre -*- lexical-binding: t; -*-

;;; Commentary:
;; Doom exposes five (optional) variables for controlling fonts in Doom. Here
;; are the three important ones:
;;
;; + `doom-font'
;; + `doom-variable-pitch-font'
;; + `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;;
;; They all accept either a font-spec, font string ("Input Mono-12"), or xlfd
;; font string.
;;
;; Le thème dépend de MY_ENV : voir my-env.el.

;;; Code:

;;;; Polices

;; NB : `doom-unicode-font' reçoit la valeur de `doom-font' AVANT que celle-ci
;; ne soit modifiée à la ligne suivante.
(setq doom-unicode-font doom-font)
(setq doom-font (font-spec :family "monospace" :size 20))

;;;; Lignes

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type nil)

;; vanilla line wrap mode
(setq-default truncate-lines nil
              word-wrap nil)

;;;; Marges et curseur

;; vanilla fringe, we want to see the fringe!
(after! git-gutter-fringe (fringe-mode nil))

;; blinky back on
(blink-cursor-mode 1)

;;;; Fenêtre

;; Fenêtre maximisée au démarrage.
(add-hook 'window-setup-hook 'toggle-frame-maximized t)

;;; my-ui.el ends here
