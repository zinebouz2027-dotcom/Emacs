;;; gtd-audit.el --- Audit GTD à chaque sauvegarde org-mode  -*- lexical-binding: t; -*-

;;; Commentary:
;; Implémente ReglesAuditGTD.
;; Doom : copier dans ~/.doom.d/ puis dans config.el :
;;   (after! org (load! "gtd-audit"))

;;; Code:

(require 'org)
(require 'grep)

;;;; ------------------------------------------------------------------
;;;; Entrée : allTag.csv
;;;; ------------------------------------------------------------------

(defvar my-variable-all-tag nil
  "Liste des tags connus : éléments (TAG MAIL TYPETAG).")

(defvar my-gtd--all-tag-mtime nil
  "Date de modification de allTag.csv au dernier chargement.")

(defun my-gtd--all-tag-file ()
  (expand-file-name "allTag.csv" org-directory))

(defun my-load-all-tag ()
  "Charge allTag.csv (Tag;mail;TypeTag;) dans `my-variable-all-tag'."
  (interactive)
  (let ((file (my-gtd--all-tag-file)) res)
    (if (not (file-readable-p file))
        (message "Audit GTD : %s introuvable" file)
      (with-temp-buffer
        (let ((coding-system-for-read 'utf-8-dos))
          (insert-file-contents file))
        (dolist (line (split-string (buffer-string) "\n" t))
          (let* ((f (mapcar (lambda (x)
                              (string-trim
                               (replace-regexp-in-string "[﻿\"]" "" x)))
                            (split-string line ";")))
                 (tag (nth 0 f)))
            (when (and tag (not (string-empty-p tag))
                       (not (string= (downcase tag) "tag")))
              (push (list tag (or (nth 1 f) "") (downcase (or (nth 2 f) "")))
                    res)))))
      (setq my-variable-all-tag (nreverse res)
            my-gtd--all-tag-mtime (file-attribute-modification-time
                                   (file-attributes file))))
    my-variable-all-tag))

(defun my-gtd--ensure-tags ()
  "Recharge allTag.csv s'il a changé depuis le dernier chargement."
  (let* ((file (my-gtd--all-tag-file))
         (mt (and (file-exists-p file)
                  (file-attribute-modification-time (file-attributes file)))))
    (when (or (null my-variable-all-tag)
              (and mt (not (equal mt my-gtd--all-tag-mtime))))
      (my-load-all-tag))))

(defun my-display-all-tag ()
  "Affiche `my-variable-all-tag' dans un tableau org."
  (interactive)
  (my-gtd--ensure-tags)
  (with-current-buffer (get-buffer-create "*GTD All Tags*")
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert "| Tag | Mail | TypeTag |\n|-\n")
      (dolist (e my-variable-all-tag)
        (insert (format "| %s | %s | %s |\n" (nth 0 e) (nth 1 e) (nth 2 e))))
      (org-mode)
      (goto-char (point-min))
      (org-table-align))
    (pop-to-buffer (current-buffer))))

;;;; ------------------------------------------------------------------
;;;; Définitions normatives des tags
;;;; ------------------------------------------------------------------

(defun my-gtd--normalize-tag (tag)
  "Normalise TAG : sans propriétés, sans BOM/guillemets/:, sans @, minuscules."
  (let ((s (substring-no-properties (format "%s" tag))))
    (setq s (replace-regexp-in-string "[﻿\"' \t\r\n:]" "" s))
    (when (string-prefix-p "@" s) (setq s (substring s 1)))
    (downcase s)))

(defun my-gtd--strip-at (tag)
  (if (string-prefix-p "@" tag) (substring tag 1) tag))

(defun my-gtd--tag-entry (tag)
  "Entrée de la ListeTag correspondant à TAG, avec ou sans @ (RULE-TAG-01)."
  (let ((bare (my-gtd--normalize-tag tag)))
    (seq-find (lambda (e)
                (string= (my-gtd--normalize-tag
                          (if (consp e) (car e) e))
                         bare))
              my-variable-all-tag)))

(defun my-gtd-debug-entry ()
  "Diagnostic : affiche les tags de l'entrée et leur correspondance CSV."
  (interactive)
  (my-gtd--ensure-tags)
  (message "%d tags chargés | %s"
           (length my-variable-all-tag)
           (mapconcat (lambda (tg)
                        (format "%S -> %S" tg (my-gtd--tag-entry tg)))
                      (org-get-tags nil t) " ; ")))

(defun my-gtd--tag-type (tag)
  (let ((e (my-gtd--tag-entry tag)))
    (and (consp e) (downcase (or (nth 2 e) "")))))

(defun my-gtd-tag-acteur-p (tag)
  "TagActeur : TypeTag = personne, écrit avec @."
  (and (string-prefix-p "@" tag)
       (equal (my-gtd--tag-type tag) "personne")))

(defun my-gtd-tag-contributeur-p (tag)
  "TagContributeur : TypeTag = personne, écrit sans @."
  (and (not (string-prefix-p "@" tag))
       (equal (my-gtd--tag-type tag) "personne")))

(defun my-gtd-tag-localisation-p (tag) (equal (my-gtd--tag-type tag) "place"))
(defun my-gtd-tag-temps-p (tag)        (equal (my-gtd--tag-type tag) "temps"))
(defun my-gtd-tag-context-p (tag)      (equal (my-gtd--tag-type tag) "context"))

;;;; ------------------------------------------------------------------
;;;; Outils sur les entrées
;;;; ------------------------------------------------------------------

(defvar my-gtd--violations nil)

(defun my-gtd--report (rule fmt &rest args)
  (push (list (line-number-at-pos) rule (apply #'format fmt args))
        my-gtd--violations))

(defun my-gtd--has-scheduled () (org-entry-get nil "SCHEDULED"))
(defun my-gtd--has-deadline ()  (org-entry-get nil "DEADLINE"))
(defun my-gtd--has-planning ()
  (or (my-gtd--has-scheduled) (my-gtd--has-deadline)))

(defun my-gtd--under-toreview-p ()
  "Non-nil si l'entrée ou un de ses ancêtres est TOREVIEW (RULE-TOREVIEW-02)."
  (save-excursion
    (org-back-to-heading t)
    (catch 'found
      (while t
        (when (equal (org-get-todo-state) "TOREVIEW") (throw 'found t))
        (unless (org-up-heading-safe) (throw 'found nil))))))

(defun my-gtd--children-states ()
  "États TODO des enfants directs, dans l'ordre."
  (save-excursion
    (org-back-to-heading t)
    (let (res)
      (when (org-goto-first-child)
        (push (org-get-todo-state) res)
        (while (org-get-next-sibling)
          (push (org-get-todo-state) res)))
      (nreverse res))))

(defun my-gtd--descendant-states ()
  "États TODO de tous les descendants."
  (save-excursion
    (org-back-to-heading t)
    (let ((end (save-excursion (org-end-of-subtree t t) (point)))
          res)
      (while (and (outline-next-heading) (< (point) end))
        (push (org-get-todo-state) res))
      res)))

(defun my-gtd--body-has-text-p ()
  "Non-nil si le corps de la section contient du texte (hors planning/tiroirs).
Analyse ligne à ligne, sans dépendre de `org-end-of-meta-data'."
  (save-excursion
    (org-back-to-heading t)
    (let ((end (save-excursion (outline-next-heading) (point)))
          (in-drawer nil)
          (found nil))
      (forward-line 1)
      (while (and (not found) (< (point) end))
        (let ((line (string-trim (buffer-substring-no-properties
                                  (line-beginning-position) (line-end-position)))))
          (cond
           (in-drawer (when (string-match-p "\\`:END:\\'" line) (setq in-drawer nil)))
           ((string-empty-p line))
           ((string-match-p "\\`:[A-Za-z0-9_-]+:\\'" line) (setq in-drawer t))
           ((string-match-p "\\`\\(SCHEDULED\\|DEADLINE\\|CLOSED\\):" line))
           (t (setq found t))))
        (forward-line 1))
      found)))

;;;; ------------------------------------------------------------------
;;;; Règles
;;;; ------------------------------------------------------------------

(defun my-gtd--check-unique-first-objectif (rule kw)
  "RULE-AREA-01 / RULE-PROJECT-01."
  (let* ((children (my-gtd--children-states))
         (n (seq-count (lambda (s) (equal s "OBJECTIF")) children)))
    (cond ((= n 0) (my-gtd--report rule "%s sans OBJECTIF" kw))
          ((> n 1) (my-gtd--report rule "%s avec %d OBJECTIF (un seul attendu)" kw n))
          ((not (equal (car children) "OBJECTIF"))
           (my-gtd--report rule "%s : l'OBJECTIF doit être le premier point" kw)))))

(defun my-gtd--check-acteur (rule kw)
  "RULE-WAITING-01 / RULE-DELEGATED-01 / RULE-TODELEGATE-01."
  (let ((n (seq-count #'my-gtd-tag-acteur-p (org-get-tags nil t))))
    (unless (= n 1)
      (my-gtd--report rule "%s doit avoir exactement un TagActeur (%d trouvé)" kw n))))

(defun my-gtd--check-tags ()
  "RULE-TAG-01."
  (dolist (tag (org-get-tags nil t))
    (unless (my-gtd--tag-entry tag)
      (my-gtd--report "RULE-TAG-01" "Tag :%s: absent de allTag.csv" tag))))

(defun my-gtd--check-entry ()
  "Applique toutes les règles à l'entrée courante."
  (unless (my-gtd--under-toreview-p)  ; RULE-TOREVIEW-01/02
    (let ((kw (org-get-todo-state)))
      (my-gtd--check-tags)
      (pcase kw
        ("AREA"
         (my-gtd--check-unique-first-objectif "RULE-AREA-01" kw))
        ("OBJECTIF"
         (unless (my-gtd--body-has-text-p)
           (my-gtd--report "RULE-OBJECTIF-01" "OBJECTIF sans texte dans le corps"))
         (when (my-gtd--has-planning)
           (my-gtd--report "RULE-OBJECTIF-02" "OBJECTIF avec SCHEDULED/DEADLINE"))
         (when (seq-some #'identity (my-gtd--descendant-states))
           (my-gtd--report "RULE-OBJECTIF-03" "OBJECTIF contenant un TodoKeyword")))
        ("PROJET"
         (my-gtd--check-unique-first-objectif "RULE-PROJECT-01" kw)
         (when (member "AREA" (my-gtd--descendant-states))
           (my-gtd--report "RULE-PROJECT-03" "PROJET contenant une AREA"))
         (let ((others (seq-remove (lambda (s) (equal s "OBJECTIF"))
                                   (seq-filter #'identity (my-gtd--children-states)))))
           (when (and others (seq-every-p (lambda (s) (equal s "HABIT")) others))
             (my-gtd--report "RULE-HABIT-02" "PROJET ne contenant que des HABIT"))))
        ("NEXT"
         (unless (my-gtd--has-planning)
           (my-gtd--report "RULE-NEXT-01" "NEXT sans SCHEDULED ni DEADLINE")))
        ("TODO"
         (when (my-gtd--has-planning)
           (my-gtd--report "RULE-TODO-02" "TODO avec SCHEDULED/DEADLINE")))
        ((or "WAITING" "DELEGATED" "TODELEGATE")
         (my-gtd--check-acteur (format "RULE-%s-01" kw) kw)
         (unless (my-gtd--has-planning)
           (my-gtd--report (format "RULE-%s-02" kw) "%s sans SCHEDULED ni DEADLINE" kw)))
        ("SOMEDAY"
         (when (my-gtd--has-planning)
           (my-gtd--report "RULE-SOMEDAY-01" "SOMEDAY avec SCHEDULED/DEADLINE")))
        ("HABIT"
         (let ((s (my-gtd--has-scheduled)))
           (unless (and s (string-match-p "\\+[0-9]" s))
             (my-gtd--report "RULE-HABIT-01"
                             "HABIT sans SCHEDULED répétitif (ex. <2026-11-20 ven. +1w>)"))))))))

;;;; ------------------------------------------------------------------
;;;; Lancement
;;;; ------------------------------------------------------------------

(defun my-gtd-audit-buffer ()
  "Audite le buffer org courant et affiche les violations dans *Audit GTD*."
  (interactive)
  (my-gtd--ensure-tags)
  (setq my-gtd--violations nil)
  (let ((file (or (buffer-file-name) (buffer-name))))
    (org-with-wide-buffer
     (org-map-entries #'my-gtd--check-entry nil 'file))
    (let ((v (sort my-gtd--violations (lambda (a b) (< (car a) (car b))))))
      (if (null v)
          (progn (when-let ((w (get-buffer-window "*Audit GTD*")))
                   (quit-window nil w))
                 (message "Audit GTD : OK"))
        (with-current-buffer (get-buffer-create "*Audit GTD*")
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert (format "Audit GTD — %s — %d violation(s)\n\n"
                            (file-name-nondirectory file) (length v)))
            (dolist (x v)
              (insert (format "%s:%d: [%s] %s\n" file (nth 0 x) (nth 1 x) (nth 2 x))))
            (grep-mode)
            (goto-char (point-min)))
          (display-buffer (current-buffer)))
        (message "Audit GTD : %d violation(s)" (length v))))))

(defun my-gtd--after-save ()
  (when (derived-mode-p 'org-mode)
    (my-gtd-audit-buffer)))

(defun my-gtd-audit-setup ()
  (add-hook 'after-save-hook #'my-gtd--after-save nil t))

(add-hook 'org-mode-hook #'my-gtd-audit-setup)

(provide 'gtd-audit)
;;; gtd-audit.el ends here
