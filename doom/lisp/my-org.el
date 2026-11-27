;;; my-org.el --- Réglages Org de base (avant chargement d'Org) -*- lexical-binding: t; -*-

;;; Commentary:
;; Réglages Org faits AVANT le chargement d'Org (phase 1, voir config.el).
;; Les chemins des fichiers Org sont définis dans my-org-late.el.

;;; Code:

;;;; Tâches

;; Priorité par défaut d'une tâche sans cookie [#X].
(setq org-default-priority ?D)
(setq org-todo-state-tags-triggers nil)
(setq org-log-into-drawer t)

;;;; Ouverture des fichiers

(setq org-startup-indented t)
(setq org-startup-folded 'content)

;; Les .txt sont des fichiers Org.
(add-to-list 'auto-mode-alist '("\\.txt\\'" . org-mode))

;;; my-org.el ends here
