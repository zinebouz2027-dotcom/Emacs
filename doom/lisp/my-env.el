;;; my-env.el --- Profil d'environnement (MY_ENV) -*- lexical-binding: t; -*-

;;; Commentary:
;; Tout ce qui dépend de la machine et de la variable d'environnement MY_ENV :
;;
;;   MY_ENV   | Effet
;;   ---------+--------------------------------------------------------------
;;   PERSO    | répertoires personnels (sinon : répertoires « travail »)
;;   WHITE    | thème clair
;;   RO       | thème clair + tout fichier ouvert est en lecture seule
;;
;; Le système est détecté via MSYSTEM (MINGW64 = Windows / MSYS2).

;;; Code:

;;;; Lecture de MY_ENV

(setq my-var (getenv "MY_ENV"))
(mylog "MY_ENV:%s" my-var)

;;;; Répertoires selon le système et le profil

(defconst my/env-profils
  ;; ((WINDOWS? PERSO?) user-directory gtd-directory sous-dossiers? base-roam fichier-orgids)
  '(((t   t)   "d:/Repos/"                       "Perso/"   nil "~/org-roam-perso.db"   "~/.orgids-perso")
    ((t   nil) "~/OneDrive - Diagnostica Stago/" "GTD/"     t   "~/org-roam-travail.db" "~/.orgids-travail")
    ((nil t)   "~/Repos/"                        "Perso/"   nil "~/org-roam-perso.db"   "~/.orgids-perso")
    ((nil nil) "~/Repos/"                        "Travail/" nil "~/org-roam-travail.db" "~/.orgids-travail"))
  "Répertoires de travail pour chaque combinaison (Windows ?, PERSO ?).
Les colonnes sont, dans l'ordre :
- la racine (`user-directory') ;
- le sous-répertoire GTD (`gtd-directory'), relatif à la racine ;
- si non nil, les dossiers Tmp/, Perso/ et Data/ de RoamNotes sont séparés ; sinon tout est directement dans RoamNotes/ ;
- l'emplacement de la base Org-roam (`org-roam-db-location')
- l'emplacement de la base .orgids (`org-id-locations-file').")

(let* ((windows-p (string= (getenv "MSYSTEM") "MINGW64"))
       (perso-p   (string= my-var "PERSO"))
       (profil    (cdr (assoc (list windows-p perso-p) my/env-profils)))
       (racine        (nth 0 profil))
       (gtd           (nth 1 profil))
       (sous-dossiers (nth 2 profil))
       (base-roam     (nth 3 profil))
       (fichier-orgids (nth 4 profil)))
  (setq
   user-directory       racine
   gtd-directory        (concat user-directory gtd)
   org-directory        (concat gtd-directory "RoamNotes/")
   org-tmp-directory    (concat org-directory (if sous-dossiers "Tmp/" ""))
   org-perso-directory  (concat org-directory (if sous-dossiers "Perso/" ""))
   org-data-directory   (concat org-directory (if sous-dossiers "Data/" ""))
   org-roam-db-location base-roam
   org-id-locations-file fichier-orgids))

(after! org
  (add-to-list 'org-link-abbrev-alist `("db" . ,(expand-file-name "db/%s" gtd-directory)))
  (add-to-list 'org-link-abbrev-alist `("img" . ,(expand-file-name "db/img/%s" gtd-directory)))
  (add-to-list 'org-link-abbrev-alist `("DbTravail" . ,(expand-file-name "db/DbTravail/%s" gtd-directory)))
  (add-to-list 'org-link-abbrev-alist `("DbPerso" . ,(expand-file-name "db/DbPerso/%s" gtd-directory)))
  )

(mylog "user-directory:%s" user-directory)
(mylog "gtd-directory:%s" gtd-directory)

;;;; Profils WHITE et RO : thème clair (+ lecture seule pour RO)

(when (member my-var '("WHITE" "RO"))
  (message "MY_ENV is %s" my-var)
  (setq doom-theme 'doom-one-light))

(when (string= my-var "RO")
  (defun my-read-only ()
    "Set the current buffer to read-only."
    (read-only-mode 1))
  (add-hook 'find-file-hook 'my-read-only))

;;; my-env.el ends here
