;;; test-org.el --- Tests des modèles de capture, des réglages de phase 2 et de l'agenda par tag -*- lexical-binding: t; -*-

;;; Commentary:
;; Tests ERT (emacs --batch -Q) sur les fonctions pures et les variables
;; produites par la configuration. Doom n'est pas chargé.
;;
;; Couverture :
;;   - my-capture.el : clés uniques, pointage (:clock-in), IDs, gabarits de revue ;
;;   - my-org-late.el : les réglages de phase 2 écrasent bien une valeur « Doom » ;
;;   - my-agenda-tag.el : détection de la section Journal et marquage REVU.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'org)
(require 'org-capture)
(require 'org-agenda)

(defconst my/test-org-lisp
  (expand-file-name "../lisp/" (file-name-directory (or load-file-name buffer-file-name))))

;; Déclarées spéciales : les `let' de ce fichier doivent être dynamiques pour
;; que my-org-late.el (chargé ensuite) voie ces valeurs.
(defvar user-directory)
(defvar gtd-directory)
(defvar org-tmp-directory)

;; Variables que my-capture.el lit au chargement (définies par my-org-late.el).
(defvar org-default-point-file (make-temp-file "point" nil ".txt"))
(defvar org-default-travail-file (make-temp-file "travail" nil ".txt"))
(defvar org-default-journal-file (make-temp-file "journal" nil ".txt"))

(load (expand-file-name "my-capture.el" my/test-org-lisp) nil t)
(load (expand-file-name "my-agenda-tag.el" my/test-org-lisp) nil t)

(defun my/test-org-template (key)
  "Gabarit de capture de clé KEY dans `org-capture-templates'."
  (cl-find key org-capture-templates
           :key #'car :test #'equal))

(defun my/test-org-entries ()
  "Gabarits réels (ceux qui ont une cible), sans les en-têtes de groupe."
  (cl-remove-if (lambda (tpl) (< (length tpl) 3)) org-capture-templates))

;;;; my-capture.el

(ert-deftest capture/keys-are-unique ()
  (let* ((keys (mapcar #'car (my/test-org-entries)))
         (dups (cl-remove-if-not
                (lambda (k) (> (cl-count k keys :test #'equal) 1))
                (cl-remove-duplicates (copy-sequence keys) :test #'equal))))
    (should-not dups)))

(ert-deftest capture/expected-keys-present ()
  (dolist (key '("TX" "TN" "TH" "TC" "TV" "TD" "Sk" "Sd" "Sm" "Ss"
                 "t" "n" "j" "p" "f" "D" "w"))
    (should (my/test-org-template key))))

(ert-deftest capture/pointage-templates-clock-in ()
  "Les modèles de la légende « Pointage = oui » démarrent l'horloge."
  (dolist (key '("TX" "TN" "TH" "TC" "TV" "TD" "Sk" "Sd" "Sm" "Ss"
                 "j" "p" "D" "w"))
    (should (eq t (plist-get (nthcdr 5 (my/test-org-template key)) :clock-in)))))

(ert-deftest capture/non-pointage-templates-do-not-clock ()
  (dolist (key '("t" "n" "f"))
    (should-not (plist-get (nthcdr 5 (my/test-org-template key)) :clock-in))))

(ert-deftest capture/person-templates-link-to-uuid ()
  "Chaque modèle de personne référence un nœud par un UUID complet."
  (let ((uuid-re "[0-9a-f]\\{8\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{4\\}-[0-9a-f]\\{12\\}"))
    (dolist (var '(my/capture-modele-xgz my/capture-modele-hjl my/capture-modele-nsf
                   my/capture-modele-csn my/capture-modele-dvl my/capture-modele-evx))
      (should (string-match (concat "\\[\\[id:\\(" uuid-re "\\)\\]") (symbol-value var))))))

(ert-deftest capture/tiroir-has-one-id-drawer ()
  (should (string-prefix-p ":PROPERTIES:" my/capture--tiroir-id))
  (should (string-suffix-p ":END:" my/capture--tiroir-id))
  (should (string-match-p ":ID:" my/capture--tiroir-id))
  (should (string-match-p "%(org-id-uuid)" my/capture--tiroir-id)))

(ert-deftest capture/point-template-has-six-prep-questions ()
  (should (= 6 (cl-count-if (lambda (line) (string-prefix-p "*** " line))
                            (split-string my/capture--preparation-reunion "\n")))))

(ert-deftest capture/daily-review-section-count ()
  "Six sections dans la DailyReview : une suppression accidentelle est détectée."
  (should (= 6 (cl-count-if (lambda (l) (string-prefix-p "** " l))
                            (split-string my/capture-modele-daily-review "\n")))))

(ert-deftest capture/weekly-review-section-count ()
  (should (= 7 (cl-count-if (lambda (l) (string-prefix-p "** " l))
                            (split-string my/capture-modele-weekly-review "\n")))))

(ert-deftest capture/weekly-review-no-empty-checkbox-section ()
  "Chaque section de revue contient au moins une case à cocher."
  (dolist (body (list my/capture-modele-daily-review my/capture-modele-weekly-review))
    ;; "\\*\\* " : étoiles échappées, sinon "**" en regexp ne signifie pas ce qu'on croit.
    (let ((sections (cdr (split-string body "\n\\*\\* " t))))
      (dolist (sec sections)
        (should (string-match-p "- \\[ \\]" sec))))))

(ert-deftest capture/week-tree-option ()
  (should (eq 'week (plist-get (my/capture--pointage-hebdo) :tree-type)))
  (should (eq t (plist-get (my/capture--pointage-hebdo) :clock-keep))))

(ert-deftest capture/fill-todo-template-smoke ()
  "Expansion d'un gabarit simple : le TODO doit apparaître."
  (let ((org-capture-plist (list :default-time (current-time)))
        (out (ignore-errors (org-capture-fill-template "* TODO %?\n  %i"))))
    (should (stringp out))
    (should (string-match-p "\\* TODO" out))))

;;;; my-org-late.el (phase 2) : écrase la valeur posée par « Doom »

(ert-deftest phase2/org-late-overrides-doom-defaults ()
  (let* ((tmp (make-temp-file "phase2" t))
         (user-directory (file-name-as-directory tmp))
         (gtd-directory (expand-file-name "GTD/" tmp))
         (org-tmp-directory (expand-file-name "GTD/Tmp/" tmp))
         (org-directory (expand-file-name "GTD/RoamNotes/" tmp)))
    (unwind-protect
        (progn
          (make-directory org-directory t)
          (write-region "" nil (expand-file-name "a.txt" org-directory))
          (write-region "" nil (expand-file-name "b.org" org-directory))
          ;; Valeur « Doom » qui doit être écrasée
          (setq org-default-notes-file "doom-default")
          (load (expand-file-name "my-org-late.el" my/test-org-lisp) nil t)
          (should (equal org-default-notes-file
                         (expand-file-name "InboxMail.txt" org-tmp-directory)))
          (should (equal org-roam-directory org-directory))
          (should (cl-every (lambda (f) (string-suffix-p ".txt" f)) org-agenda-files))
          (should (cl-some (lambda (f) (string-suffix-p "a.txt" f)) org-agenda-files))
          (should-not (cl-some (lambda (f) (string-suffix-p "b.org" f)) org-agenda-files)))
      (delete-directory tmp t))))

;;;; my-agenda-tag.el

(defun my/test-org-buffer (text)
  "Buffer org-mode temporaire contenant TEXT.
Les mots-clés TODO sont donnés par une ligne #+TODO : `org-mode' efface les
réglages locaux posés avant lui, donc on relance le mode après insertion."
  (let ((buf (generate-new-buffer " *test-org*")))
    (with-current-buffer buf
      (org-mode)
      (insert "#+TODO: TODO NEXT DELEGATED | DONE REVU\n" text)
      (org-mode-restart)
      (goto-char (point-min)))
    buf))

(ert-deftest agenda-tag/under-journal-detected ()
  (let ((buf (my/test-org-buffer "* Journal\n** TODO Tache\n")))
    (unwind-protect
        (with-current-buffer buf
          (re-search-forward "Tache")
          (should (fpe-org-under-journal-p)))
      (kill-buffer buf))))

(ert-deftest agenda-tag/outside-journal-not-detected ()
  (let ((buf (my/test-org-buffer "* Projets\n** TODO Tache\n")))
    (unwind-protect
        (with-current-buffer buf
          (re-search-forward "Tache")
          (should-not (fpe-org-under-journal-p)))
      (kill-buffer buf))))

(ert-deftest agenda-tag/mark-as-reviewed-replaces-todo-keyword ()
  (let ((buf (my/test-org-buffer "** DELEGATED Copier\n")))
    (unwind-protect
        (with-current-buffer buf
          (re-search-forward "Copier")
          (fpe-org-mark-as-reviewed)
          (should (string-match-p
                   (format "^\\*\\* REVU \\[%s\\] Copier$"
                           (format-time-string "%Y-%m-%d"))
                   (buffer-string))))
      (kill-buffer buf))))

(ert-deftest agenda-tag/mark-as-reviewed-ignores-heading-without-todo ()
  (let ((buf (my/test-org-buffer "** Simple titre\n")))
    (unwind-protect
        (with-current-buffer buf
          (re-search-forward "titre")
          (let ((before (buffer-string)))
            (fpe-org-mark-as-reviewed)
            (should (equal (buffer-string) before))))
      (kill-buffer buf))))

(provide 'test-org)
;;; test-org.el ends here
