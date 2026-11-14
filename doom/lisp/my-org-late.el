;;; my-org-late.el --- Réglages Org après chargement d'Org -*- lexical-binding: t; -*-

;;; Commentary:
;; Phase 2 (voir config.el) : Org vient d'être chargé par (require 'org-drill)
;; et Doom vient d'appliquer ses valeurs par défaut pour Org / Org-roam.
;; Les affectations ci-dessous les écrasent : elles doivent rester ici.

;;; Code:

;;;; org-drill (révisions espacées)

(setq org-drill-directory (concat user-directory "GTD/RoamNotes"))
(setq org-drill-scope 'directory)

;;;; org-download

(add-hook 'dired-mode-hook 'org-download-enable)

;;;; Org-roam

;; Dois être après org-drill sinon la configuration ne fonctionne pas
(setq org-roam-node-display-template "${doom-hierarchy:*}")

;;;; Messages

;; Plus aucun message n'est conservé dans *Messages* à partir d'ici (position
;; d'origine : à ne pas déplacer).
(setq-default message-log-max nil)
;; NB : cette affectation n'active PAS `reveal-mode' (il faudrait appeler la
;; fonction) ; conservée telle quelle pour ne rien changer au comportement.
(setq reveal-mode t)

;;;; Fichiers Org

(setq org-default-notes-file (concat org-tmp-directory "InboxMail.txt"))
(setq org-default-travail-file (concat org-tmp-directory "AClasser.txt"))
(setq org-default-point-file (concat org-tmp-directory "journal.txt"))

;; Tous les .txt sous org-directory, calculé une fois au démarrage.
(setq org-agenda-files (directory-files-recursively org-directory "\\.txt$"))

;; Archive horodatée : un nouveau fichier par session Emacs.
(setq org-archive-location (concat gtd-directory (concat "Archive/%s_archive::" (format-time-string "%Y%m%d%H%M%S" (current-time)) ".txt")))

(setq org-roam-directory org-directory)
;; Déjà réglé dans my-roam.el ; réaffirmé ici, après la configuration de Doom.
(setq org-roam-completion-everywhere t)

;;; my-org-late.el ends here
