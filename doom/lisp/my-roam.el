;;; my-roam.el --- Org-roam et org-roam-ui (avant chargement d'Org) -*- lexical-binding: t; -*-

;;; Commentary:
;; Réglages Org-roam de la phase 1. Ceux qui doivent écraser les valeurs de
;; Doom (répertoire, gabarit d'affichage…) sont dans my-org-late.el.

;;; Code:

;;;; org-roam-ui (graphe dans le navigateur)

(use-package! websocket
  :after org-roam)

(use-package! org-roam-ui
  :after org-roam ;; or :after org
  :config
  (setq org-roam-ui-sync-theme t
        org-roam-ui-follow t
        org-roam-ui-update-on-save t
        org-roam-ui-open-on-start t))

;;;; Liens et identifiants

(setq org-roam-link-use-custom-insert t)
;; 2.1 Gérer les IDs côté Org
(setq org-id-link-to-org-use-id t)
;; t = toujours créer/utiliser un ID vers les titres/notes org
;; 2.2 Assurer l'insertion via Org-roam
(setq org-roam-completion-everywhere t)
;; complète les titres de nœuds partout (C-M-i / completion), pratique
;; mais la création du lien ID reste plus fiable via org-roam-node-insert
;; 2.3 Base Org-roam auto-sync
;;(org-roam-db-autosync-mode +1)

;;;; Fichiers

;; Les .txt sont aussi des notes Org-roam (voir auto-mode-alist dans my-org.el).
(setq org-roam-file-extensions '("org" "txt"))

;;; my-roam.el ends here
