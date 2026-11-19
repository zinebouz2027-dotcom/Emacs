;;; gtd-audit.el --- Audit d'intégrité GTD pour Org mode (ReglesAuditGTD) -*- lexical-binding: t; -*-

;;; Commentary:
;; Exécuté à chaque sauvegarde d'un buffer Org (after-save-hook local).
;; Règles : voir ReglesAuditGTD-Code.md.
;;
;; Installation Doom (config.el) :
;;   (load! "gtd-audit")            ; ou (require 'gtd-audit) si dans le load-path
;;   (my-gtd-audit-global-setup)
;;
;; Commandes :
;;   M-x my-gtd-audit-buffer     audit manuel du buffer courant
;;   M-x my-display-all-tag      affiche my-variable-all-tag
;;   M-x my-gtd-reload-all-tag   force la relecture de allTag.csv

;;; Code:

(require 'org)
(require 'cl-lib)
(require 'subr-x)

;;;; Paramètres

(defgroup my-gtd-audit nil "Audit GTD Org mode." :group 'org)

(defcustom my-gtd-all-tag-file "allTag.csv"
  "Fichier des tags, relatif à `org-directory' (ou chemin absolu)."
  :type 'string)

(defcustom my-gtd-audit-keywords
  '("AREA" "PROJET" "OBJECTIF" "NEXT" "TODO" "WAITING" "DELEGATED"
    "TODELEGATE" "SOMEDAY" "HABIT" "TOREVIEW" "DONE")
  "TodoKeyword GTD. L'audit ne tourne que si le buffer en définit au moins un
parmi AREA, PROJET, OBJECTIF."
  :type '(repeat string))

(defcustom my-gtd-audit-display-buffer t
  "Si non nil, affiche le buffer *Audit GTD* quand des erreurs sont trouvées."
  :type 'boolean)

;;;; Table des tags

(defvar my-variable-all-tag nil
  "Liste des tags lus dans allTag.csv. Chaque élément : (TAG MAIL TYPETAG).")

(defvar my-gtd--all-tag-mtime nil
  "Date de modification de allTag.csv lors du dernier chargement.")

(defun my-gtd--all-tag-path ()
  (expand-file-name my-gtd-all-tag-file org-directory))

(defun my-gtd-reload-all-tag ()
  "Relit allTag.csv et reconstruit `my-variable-all-tag'."
  (interactive)
  (let ((file (my-gtd--all-tag-path)) result)
    (if (not (file-readable-p file))
        (progn (setq my-variable-all-tag nil my-gtd--all-tag-mtime nil)
               (message "[Audit GTD] Fichier introuvable : %s" file))
      (with-temp-buffer
        (insert-file-contents file)
        (dolist (line (split-string (buffer-string) "[\r\n]+" t))
          (let* ((f (mapcar #'string-trim (split-string line ";")))
                 (tag (nth 0 f)) (mail (or (nth 1 f) "")) (type (downcase (or (nth 2 f) ""))))
            (unless (or (string-empty-p tag)
                        (string-prefix-p "#" tag)
                        (string= (downcase tag) "tag")) ; ligne d'en-tête
              (push (list tag mail type) result)))))
      (setq my-variable-all-tag (nreverse result)
            my-gtd--all-tag-mtime (file-attribute-modification-time
                                   (file-attributes file))))
    my-variable-all-tag))

(defun my-gtd--ensure-all-tag ()
  "Recharge allTag.csv s'il a changé depuis le dernier chargement."
  (let* ((file (my-gtd--all-tag-path))
         (mtime (and (file-exists-p file)
                     (file-attribute-modification-time (file-attributes file)))))
    (when (or (null my-variable-all-tag) (not (equal mtime my-gtd--all-tag-mtime)))
      (my-gtd-reload-all-tag))))

(defun my-display-all-tag ()
  "Affiche `my-variable-all-tag' dans un buffer Org."
  (interactive)
  (my-gtd--ensure-all-tag)
  (with-current-buffer (get-buffer-create "*All Tags GTD*")
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert (format "#+TITLE: Tags GTD (%s)\n\n" (my-gtd--all-tag-path)))
      (insert "| Tag | Mail | TypeTag |\n|-\n")
      (dolist (e my-variable-all-tag)
        (insert (format "| %s | %s | %s |\n" (nth 0 e) (nth 1 e) (nth 2 e))))
      (org-mode)
      (goto-char (point-min))
      (when (re-search-forward "^|" nil t) (org-table-align))
      (goto-char (point-min)))
    (pop-to-buffer (current-buffer))))

;;;; Classification des tags

(defun my-gtd--strip-at (tag) (string-remove-prefix "@" tag))

(defun my-gtd--tag-entry (tag)
  "Entrée exacte de TAG dans `my-variable-all-tag'."
  (assoc tag my-variable-all-tag))

(defun my-gtd--tag-defined-p (tag)
  "RULE-TAG-01 : TAG défini avec ou sans @."
  (let ((bare (my-gtd--strip-at tag)))
    (cl-some (lambda (e) (string= (my-gtd--strip-at (car e)) bare))
             my-variable-all-tag)))

(defun my-gtd--tag-type (tag)
  "Retourne le type normatif de TAG : acteur, contributeur, place, temps, context ou nil."
  (let ((e (my-gtd--tag-entry tag)))
    (cond
     ((and e (string= (nth 2 e) "personne") (string-prefix-p "@" tag)) 'acteur)
     ((and e (string= (nth 2 e) "personne")) 'contributeur)
     (e (intern (nth 2 e)))
     ;; tag sans @ correspondant à une personne @X => TagContributeur
     ((let ((p (my-gtd--tag-entry (concat "@" tag))))
        (and p (string= (nth 2 p) "personne")))
      'contributeur))))

;;;; Utilitaires Org

(defun my-gtd--kw () (org-get-todo-state))

(defun my-gtd--children ()
  "Positions des enfants directs du titre courant."
  (save-excursion
    (let (res)
      (when (org-goto-first-child)
        (push (point) res)
        (while (org-get-next-sibling) (push (point) res)))
      (nreverse res))))

(defun my-gtd--descendants ()
  "Positions de tous les descendants du titre courant."
  (save-excursion
    (let ((lvl (org-current-level)) (end (save-excursion (org-end-of-subtree t t))) res)
      (outline-next-heading)
      (while (and (< (point) end) (not (eobp)) (> (org-current-level) lvl))
        (push (point) res)
        (outline-next-heading))
      (nreverse res))))

(defun my-gtd--kw-at (pos) (save-excursion (goto-char pos) (my-gtd--kw)))

(defun my-gtd--under-toreview-p ()
  "Vrai si le titre courant ou un ancêtre est TOREVIEW."
  (save-excursion
    (or (equal (my-gtd--kw) "TOREVIEW")
        (cl-loop while (org-up-heading-safe)
                 thereis (equal (my-gtd--kw) "TOREVIEW")))))

(defun my-gtd--body-text ()
  "Texte du corps de la section (hors planning, drawers, sous-titres)."
  (save-excursion
    (org-back-to-heading t)
    (let ((end (save-excursion (outline-next-heading) (point))))
      (org-end-of-meta-data t)
      (if (>= (point) end) ""
        (string-trim (buffer-substring-no-properties (point) end))))))

(defun my-gtd--scheduled () (org-entry-get nil "SCHEDULED"))
(defun my-gtd--deadline () (org-entry-get nil "DEADLINE"))
(defun my-gtd--has-sched-or-dl () (or (my-gtd--scheduled) (my-gtd--deadline)))

;;;; Règles

(defvar my-gtd--errors nil)

(defun my-gtd--err (rule fmt &rest args)
  (push (list rule (line-number-at-pos (line-beginning-position))
              (org-get-heading t t t t) (apply #'format fmt args))
        my-gtd--errors))

(defun my-gtd--check-first-objectif (rule)
  "AREA-01 / PROJECT-01 : un unique OBJECTIF, premier enfant."
  (let* ((kids (my-gtd--children))
         (n (cl-count-if (lambda (p) (equal (my-gtd--kw-at p) "OBJECTIF")) kids)))
    (cond ((= n 0) (my-gtd--err rule "aucun OBJECTIF"))
          ((> n 1) (my-gtd--err rule "%d OBJECTIF (un seul attendu)" n))
          ((not (equal (my-gtd--kw-at (car kids)) "OBJECTIF"))
           (my-gtd--err rule "l'OBJECTIF n'est pas le premier point")))))

(defun my-gtd--check-acteur (rule)
  "WAITING/DELEGATED/TODELEGATE-01 : exactement un TagActeur."
  (let ((n (cl-count 'acteur (mapcar #'my-gtd--tag-type (org-get-tags nil t)))))
    (unless (= n 1)
      (my-gtd--err rule "%d TagActeur (exactement 1 attendu)" n))))

(defun my-gtd--audit-entry ()
  "Applique les règles au titre courant."
  (unless (my-gtd--under-toreview-p)          ; RULE-TOREVIEW-01/02
    (let ((kw (my-gtd--kw)))
      ;; RULE-TAG-01
      (dolist (tag (org-get-tags nil t))
        (unless (my-gtd--tag-defined-p tag)
          (my-gtd--err "RULE-TAG-01" "tag :%s: absent de allTag.csv" tag)))
      (pcase kw
        ("AREA" (my-gtd--check-first-objectif "RULE-AREA-01"))
        ("PROJET"
         (my-gtd--check-first-objectif "RULE-PROJECT-01")
         (let ((desc (mapcar #'my-gtd--kw-at (my-gtd--descendants))))
           (when (member "AREA" desc)
             (my-gtd--err "RULE-PROJECT-03" "un PROJET contient une AREA"))
           (let ((actions (delete nil (remove "OBJECTIF" desc))))
             (when (and actions (cl-every (lambda (k) (equal k "HABIT")) actions))
               (my-gtd--err "RULE-HABIT-02" "le PROJET ne contient que des HABIT")))))
        ("OBJECTIF"
         (when (string-empty-p (my-gtd--body-text))
           (my-gtd--err "RULE-OBJECTIF-01" "corps vide"))
         (when (my-gtd--has-sched-or-dl)
           (my-gtd--err "RULE-OBJECTIF-02" "SCHEDULED/DEADLINE interdit"))
         (when (cl-some #'my-gtd--kw-at (my-gtd--descendants))
           (my-gtd--err "RULE-OBJECTIF-03" "contient un TodoKeyword")))
        ("NEXT"
         (unless (my-gtd--has-sched-or-dl)
           (my-gtd--err "RULE-NEXT-01" "SCHEDULED ou DEADLINE obligatoire")))
        ("TODO"
         (when (my-gtd--has-sched-or-dl)
           (my-gtd--err "RULE-TODO-02" "SCHEDULED/DEADLINE interdit")))
        ((or "WAITING" "DELEGATED" "TODELEGATE")
         (my-gtd--check-acteur (format "RULE-%s-01" kw))
         (unless (my-gtd--has-sched-or-dl)
           (my-gtd--err (format "RULE-%s-02" kw) "SCHEDULED ou DEADLINE obligatoire")))
        ("SOMEDAY"
         (when (my-gtd--has-sched-or-dl)
           (my-gtd--err "RULE-SOMEDAY-01" "SCHEDULED/DEADLINE interdit")))
        ("HABIT"
         (let ((s (my-gtd--scheduled)))
           (unless (and s (string-match-p "\\+[0-9]+[hdwmy]" s))
             (my-gtd--err "RULE-HABIT-01" "SCHEDULED avec répétition '+' obligatoire"))))))))

;;;; Points d'entrée

(defun my-gtd-audit-applicable-p ()
  (and (derived-mode-p 'org-mode)
       (cl-intersection '("AREA" "PROJET" "OBJECTIF") org-todo-keywords-1
                         :test #'string=)))

(defun my-gtd-audit-collect ()
  "Audite le buffer courant. Retourne la liste (RULE LIGNE TITRE MESSAGE)."
  (my-gtd--ensure-all-tag)
  (setq my-gtd--errors nil)
  (org-with-wide-buffer
   (org-map-entries #'my-gtd--audit-entry nil nil))
  (reverse my-gtd--errors))

(defun my-gtd--report (errors file)
  (with-current-buffer (get-buffer-create "*Audit GTD*")
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert (format "#+TITLE: Audit GTD — %s\n\n" (file-name-nondirectory file)))
      (insert "| Règle | Ligne | Titre | Problème |\n|-\n")
      (dolist (e errors)
        (insert (format "| %s | [[file:%s::%d][%d]] | %s | %s |\n"
                        (nth 0 e) file (nth 1 e) (nth 1 e)
                        (replace-regexp-in-string "|" "/" (nth 2 e)) (nth 3 e))))
      (org-mode)
      (goto-char (point-min))
      (when (re-search-forward "^|" nil t) (org-table-align))
      (goto-char (point-min)))
    (display-buffer (current-buffer))))

(defun my-gtd-audit-buffer ()
  "Audite le buffer courant et affiche le résultat."
  (interactive)
  (let ((errors (my-gtd-audit-collect)))
    (if (null errors)
        (message "[Audit GTD] OK — aucune erreur")
      (message "[Audit GTD] %d erreur(s) — voir *Audit GTD*" (length errors))
      (when (and my-gtd-audit-display-buffer (not noninteractive))
        (my-gtd--report errors (or buffer-file-name (buffer-name)))))
    errors))

(defun my-gtd-audit--after-save ()
  (when (my-gtd-audit-applicable-p)
    (condition-case err (my-gtd-audit-buffer)
      (error (message "[Audit GTD] erreur interne : %S" err)))))

(defun my-gtd-audit-setup ()
  "À placer dans `org-mode-hook' : audit à chaque sauvegarde."
  (add-hook 'after-save-hook #'my-gtd-audit--after-save nil t))

(defun my-gtd-audit-global-setup ()
  (add-hook 'org-mode-hook #'my-gtd-audit-setup))

(provide 'gtd-audit)
;;; gtd-audit.el ends here
(after! org
  (load! "gtd-audit")
  (my-gtd-audit-global-setup))
