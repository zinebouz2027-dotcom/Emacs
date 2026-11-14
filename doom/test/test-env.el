;;; test-env.el --- Matrice MY_ENV × MSYSTEM de my-env.el -*- lexical-binding: t; -*-

;;; Commentary:
;; Tests ERT qui lancent un Emacs « nu » (emacs --batch -Q) par combinaison
;; de variables d'environnement, puis lisent les répertoires et le thème
;; calculés par lisp/my-env.el.
;;
;; Doom n'est pas chargé : `after!' est remplacé par une macro vide et
;; `doom-theme' par une variable factice. Les chemins Windows personnels ne
;; sont pas écrits en clair ici : seules leurs terminaisons sont vérifiées.

;;; Code:

(require 'ert)
(require 'cl-lib)

(defconst my/test-env-dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defconst my/test-env-lisp
  (expand-file-name "../lisp/" my/test-env-dir))

(defun my/test-env-probe (&rest env-pairs)
  "Charge my-log.el puis my-env.el avec ENV-PAIRS (« NOM=VAL ») et renvoie
un plist des valeurs calculées."
  (let* ((tmp (make-temp-file "env-probe" t))
         (process-environment
          (append (list (format "TEMP=%s" tmp))
                  env-pairs
                  (cl-remove-if
                   (lambda (e) (string-match-p "\\`\\(TEMP\\|MY_ENV\\|MSYSTEM\\)=" e))
                   process-environment)))
         (form
          (format
           "(progn
              (defmacro after! (&rest _) nil)
              (defvar doom-theme 'doom-one)
              (load %S nil t)
              (load %S nil t)
              (princ \"RESULT:\")
              (prin1 (list :user user-directory
                           :gtd gtd-directory
                           :org org-directory
                           :tmp org-tmp-directory
                           :db org-roam-db-location
                           :orgids org-id-locations-file
                           :theme doom-theme
                           :ro (and (memq 'my-read-only find-file-hook) t))))"
           (expand-file-name "my-log.el" my/test-env-lisp)
           (expand-file-name "my-env.el" my/test-env-lisp)))
         out status)
    (unwind-protect
        (with-temp-buffer
          (setq status (call-process "emacs" nil t nil "--batch" "-Q" "--eval" form))
          (setq out (buffer-string)))
      (delete-directory tmp t))
    (should (eq status 0))
    (should (string-search "RESULT:" out))
    (read (substring out (+ (string-search "RESULT:" out) (length "RESULT:"))))))

;;;; Unix (pas de MSYSTEM)

(ert-deftest env/unix-perso ()
  (should (equal (my/test-env-probe "MY_ENV=PERSO")
                 '(:user "~/Repos/" :gtd "~/Repos/Perso/"
                   :org "~/Repos/Perso/RoamNotes/" :tmp "~/Repos/Perso/RoamNotes/"
                   :db "~/org-roam-perso.db" :orgids "~/.orgids-perso"
                   :theme doom-one :ro nil))))

(ert-deftest env/unix-travail-sans-my-env ()
  (should (equal (my/test-env-probe)
                 '(:user "~/Repos/" :gtd "~/Repos/Travail/"
                   :org "~/Repos/Travail/RoamNotes/" :tmp "~/Repos/Travail/RoamNotes/"
                   :db "~/org-roam-travail.db" :orgids "~/.orgids-travail"
                   :theme doom-one :ro nil))))

(ert-deftest env/unknown-value-falls-back-to-travail ()
  "Une valeur inconnue de MY_ENV est traitée comme « pas PERSO »."
  (should (equal (my/test-env-probe "MY_ENV=AUTRE")
                 (my/test-env-probe))))

(ert-deftest env/white-light-theme-not-read-only ()
  (let ((p (my/test-env-probe "MY_ENV=WHITE")))
    (should (eq (plist-get p :theme) 'doom-one-light))
    (should-not (plist-get p :ro))
    (should (equal (plist-get p :db) "~/org-roam-travail.db"))))

(ert-deftest env/ro-light-theme-and-read-only ()
  (let ((p (my/test-env-probe "MY_ENV=RO")))
    (should (eq (plist-get p :theme) 'doom-one-light))
    (should (plist-get p :ro))))

(ert-deftest env/perso-is-not-read-only ()
  (should-not (plist-get (my/test-env-probe "MY_ENV=PERSO") :ro)))

;;;; Windows (MSYSTEM=MINGW64) : seules les terminaisons sont vérifiées

(ert-deftest env/windows-perso ()
  (let ((p (my/test-env-probe "MSYSTEM=MINGW64" "MY_ENV=PERSO")))
    (should (equal (plist-get p :user) "d:/Repos/"))
    (should (equal (plist-get p :gtd) "d:/Repos/Perso/"))
    (should (equal (plist-get p :org) "d:/Repos/Perso/RoamNotes/"))
    (should (equal (plist-get p :db) "~/org-roam-perso.db"))))

(ert-deftest env/windows-travail-sous-dossiers-tmp ()
  "Sous Windows en mode travail, RoamNotes/Tmp/ est utilisé pour les fichiers temporaires."
  (let ((p (my/test-env-probe "MSYSTEM=MINGW64")))
    (should (string-suffix-p "GTD/" (plist-get p :gtd)))
    (should (string-suffix-p "GTD/RoamNotes/" (plist-get p :org)))
    (should (string-suffix-p "GTD/RoamNotes/Tmp/" (plist-get p :tmp)))
    (should (equal (plist-get p :db) "~/org-roam-travail.db"))
    (should (equal (plist-get p :orgids) "~/.orgids-travail"))))

(provide 'test-env)
;;; test-env.el ends here
