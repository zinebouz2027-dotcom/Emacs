;;; my-navigation.el --- Navigation et raccourcis globaux -*- lexical-binding: t; -*-

;;; Commentary:
;; - dogears : historique des positions visitées (M-g …, M-PgUp / M-PgDn) ;
;; - raccourcis d'accès direct aux fichiers et vues les plus utilisés.
;;
;; Raccourcis définis ici :
;;
;;   M-g d / M-g M-b / M-g M-f   dogears : aller / reculer / avancer
;;   M-g M-l / M-g M-r / M-g M-S dogears : liste / mémoriser / barre latérale
;;   M-<prior> / M-<next>        dogears : reculer / avancer
;;   C-c / C-x / C-v / C-z       copier / couper / coller / annuler (cua-mode)
;;   C-x C-b                     trouver un nœud Org-roam
;;   C-& / C-é                   fenêtre de gauche / de droite
;;   C-à                         tampon *Org Agenda*
;;   C-)                         fin du nœud « points » (par ID)
;;   C-ç                         InboxMail.txt
;;   C-è                         MesProjets.txt
;;   C--                         AClasser.txt

;;; Code:

;;;; dogears

(use-package dogears
  :bind (:map global-map
              ("M-g d" . dogears-go)
              ("M-g M-b" . dogears-back)
              ("M-g M-f" . dogears-forward)
              ("M-g M-l" . dogears-list)
              ("M-g M-r" . dogears-remember)
              ("M-g M-S" . dogears-sidebar))
  :config
  (setq dogears-limit 300)
  (setq dogears-line-width 30)
  (setq dogears-idle 1.0)

  ;; Ignored modes
  (add-to-list 'dogears-ignore-modes 'git-commit-mode)
  ;; This will try popping up gnus-summary-buffer which makes no sense with
  ;; mu4e.
  (add-to-list 'dogears-ignore-modes 'mu4e-view-mode)

  ;; Trigger functions
  (add-to-list 'dogears-functions 'kill-ring-save)

  ;; Trigger hooks
  (add-hook 'dogears-hooks 'after-change-functions)
  :init
  (dogears-mode t))

;; NB : `dogear-remember' et les variables `dogear-…' ci-dessous (sans « s »)
;; n'appartiennent pas au paquet dogears ; conservés tels quels.
(add-hook 'org-follow-link-hook #'dogear-remember)
(add-hook 'xref-after-jump-hook #'dogear-remember)

(setq dogear-idle-timer 1.0       ;; Attend 1 seconde d'inactivité pour enregistrer (plus réactif)
      dogear-move-threshold 5    ;; Enregistre si vous bougez de plus de 5 lignes
      dogear-max-records 100)    ;; Garde un historique long pour ne rien perdre
(setq dogears-sort-by-relevance nil)

;;;; Commandes d'accès rapide

(defun switch-to-agenda ()
  (interactive)
  (switch-to-buffer "*Org Agenda*"))

(defun mon/org-goto-fin-noeud-par-id (id)
  (interactive "sID du nœud org : ")
  (let ((pos (org-id-find id 'marker)))
    (if pos
        (progn
          (org-goto-marker-or-bmk pos)
          (goto-char pos)
          (org-end-of-subtree t t))
      (message "Nœud avec l'ID %s introuvable" id))))

(defun switch-to-points ()
  (interactive)
  (mon/org-goto-fin-noeud-par-id "757ef4f7-4099-4874-8898-1bc7ae7fd479"))

(defun switch-to-inboxmail ()
  (interactive)
                                        ;  (call-process "c:/Users/prestavf/OneDrive - Diagnostica Stago/GTD/CleanMail.bat"
                                        ;               nil "*CleanMail output*" nil)
  (find-file "c:/Users/prestavf/OneDrive - Diagnostica Stago/GTD/RoamNotes/Tmp/InboxMail.txt"))

(defun switch-to-mesprojet ()
  (interactive)
  (find-file "c:/Users/prestavf/OneDrive - Diagnostica Stago/GTD/RoamNotes/MesProjets.txt"))

(defun switch-to-inbox ()
  (interactive)
  (find-file org-default-notes-file))

;;;; Raccourcis globaux

;; Raccourcis « à la Windows » : C-c / C-x / C-v / C-z.
(cua-mode 1)

(global-set-key [M-prior] 'dogears-back)
(global-set-key [M-next] 'dogears-forward)

(global-set-key (kbd "C-x C-b") 'org-roam-node-find)
(global-set-key (kbd "C-&") 'windmove-left)
(global-set-key (kbd "C-é") 'windmove-right)
(global-set-key (kbd "C-à") 'switch-to-agenda)
(global-set-key (kbd "C-)") 'switch-to-points)
(global-set-key (kbd "C-ç") 'switch-to-inboxmail)
(global-set-key (kbd "C-è") 'switch-to-mesprojet)
(global-set-key (kbd "C--") 'switch-to-inbox)

;;; my-navigation.el ends here
