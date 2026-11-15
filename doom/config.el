;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!
;;
;; Ce fichier ne fait que charger les modules de lisp/, DANS UN ORDRE PRÉCIS.
;;
;; ┌──────────────────────────────────────────────────────────────────────────┐
;; │ L'ORDRE COMPTE. La configuration se déroule en deux phases séparées par   │
;; │ (require 'org-drill) : charger org-drill charge Org, ce qui exécute la     │
;; │ configuration Org / Org-roam de Doom (qui fixe ses propres valeurs pour   │
;; │ org-capture-templates, org-default-notes-file,                           │
;; │ org-roam-node-display-template, …).                                      │
;; │  - Phase 1 : réglages faits AVANT ce chargement.                         │
;; │  - Phase 2 : réglages qui doivent ÉCRASER ceux de Doom.                  │
;; │ Ne pas déplacer un réglage d'une phase à l'autre sans le vouloir :        │
;; │ test/run-equivalence.sh le détecte.                                     │
;; └──────────────────────────────────────────────────────────────────────────┘

;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets.
;;(setq user-full-name "John Doe"
;;      user-mail-address "john.doe@aol.com")

;;;; ── Phase 1 : avant le chargement d'Org ──────────────────────────────────

(load! "lisp/my-log")          ; journal de démarrage (fonction `mylog')
(load! "lisp/my-env")          ; MY_ENV, répertoires, thème, mode lecture seule
(load! "lisp/my-ui")           ; polices, affichage, fenêtre
(load! "lisp/my-editing")      ; comportement de l'édition
(load! "lisp/my-org")          ; réglages Org de base
(load! "lisp/my-agenda")       ; vues d'agenda personnalisées
(load! "lisp/my-navigation")   ; dogears, raccourcis, accès rapide aux fichiers
(load! "lisp/my-roam")         ; Org-roam et org-roam-ui

;;;; ── Phase 2 : après le chargement d'Org ──────────────────────────────────

;; ⚠ Charge Org (et donc la configuration Org / Org-roam de Doom).
(require 'org-drill)

(load! "lisp/my-org-late")     ; fichiers Org, org-drill, org-roam (écrase Doom)
(load! "lisp/my-capture")      ; modèles de capture
(load! "lisp/my-agenda-tag")   ; agenda à la volée pour un tag (M-p M-a)
(load! "lisp/my-autocommit")   ; commit git automatique à chaque sauvegarde

;;; -*- lexical-binding: t; -*-
;;; process-todo-tags.el — Doom Emacs
;;
;; Transforme les lignes "** TODO " du buffer courant en se basant sur
;; ./config/doom/allTag.csv (Tag;Mail;Type;), supprime les lignes
;; indésirables, puis ajoute une section org "* Output".

(require 'subr-x)

(defvar my-todo-delete-patterns
  '("C1 - General"
    "Bonjour"
    "Merci"
    "Fabien Prestavoine"
    "Directeur Opérationnel R&D Applications Logicielles"
    "125 Avenue Louis Roche"
    "Fabien\\.prestavoine@stago\\.com"
    "www\\.stago\\.fr"
    "^Avant d'imprimer"
    "^Always think "
    "^De"
    "^Envoyé"
    "^À"
    "^Cc"
    "^Objet"
    "^From"
    "^Sent"
    "^Subject"
    "^Cordialement"
    "^<.*@.*>")
  "Regexps (Emacs) des lignes à supprimer.")

;;;; ----------------------------------------------------------------------
;;;; Localisation du CSV dans la config Doom
;;;; ----------------------------------------------------------------------

(defun my--locate-alltag-csv ()
  "Retourne le chemin du premier allTag.csv trouvé dans la config Doom.
Ordre : `doom-user-dir` -> ~/.config/doom/ -> ~/.doom.d/ -> `default-directory`."
  (let ((candidates
         (delq nil
               (list
                (and (boundp 'doom-user-dir) doom-user-dir
                     (expand-file-name "allTag.csv" doom-user-dir))
                (expand-file-name "allTag.csv" "~/.config/doom/")
                (expand-file-name "allTag.csv" "~/.doom.d/")
                (expand-file-name "allTag.csv" default-directory)))))
    (seq-find #'file-exists-p candidates)))

(defun my--load-tag-csv (file)
  "Charge FILE (Tag;Mail;Type;) et renvoie un alist (mail-min . tag)."
  (let ((alist '()))
    (when (and file (file-exists-p file))
      (with-temp-buffer
        (insert-file-contents file)
        (goto-char (point-min))
        (while (not (eobp))
          (let ((line (string-trim
                       (buffer-substring-no-properties
                        (line-beginning-position) (line-end-position)))))
            (unless (string-empty-p line)
              (let ((parts (split-string line ";")))
                (when (>= (length parts) 2)
                  (let ((tag  (string-trim (nth 0 parts)))
                        (mail (string-trim (nth 1 parts))))
                    (unless (or (string-empty-p mail)
                                (string= (downcase mail) "mail"))
                      (push (cons (downcase mail) tag) alist)))))))
          (forward-line 1))))
    (nreverse alist)))

;;;; ----------------------------------------------------------------------
;;;; Traitement d'une ligne TODO
;;;; ----------------------------------------------------------------------

(defun my--contact-token-p (tok)
  "Vrai si TOK ressemble à un mail ou un tag (contient @ ou :...:)."
  (or (string-match-p "@" tok)
      (string-match-p "^:[^:]+:" tok)))

(defun my--split-contacts (content)
  "Découpe CONTENT en (body . contact-tokens).
Les contacts sont la suite finale de tokens contenant @ ou :...:."
  (let* ((tokens (split-string content "\\s-+" t))
         (rev    (reverse tokens))
         (contacts '()))
    (while (and rev (my--contact-token-p (car rev)))
      (push (pop rev) contacts))
    (cons (mapconcat #'identity (reverse rev) " ") contacts)))

(defun my--process-todo-line (prefix content tags)
  "Renvoie (statut . nouvelle-ligne).
STATUT vaut 'next si aucun tag, 'delegated sinon."
  (let* ((split    (my--split-contacts content))
         (body     (car split))
         (contacts (cdr split))
         ;; découpage supplémentaire sur ':' pour gérer mail1:mail2 / :tag1:tag2:
         (items    (delete "" (apply #'append
                                       (mapcar (lambda (tok) (split-string tok ":"))
                                               contacts))))
         (result-tags '()))
    (dolist (item items)
      (cond
       ((string-prefix-p "@" item)          ; tag déjà présent
        (push item result-tags))
       ((string-match-p "@" item)           ; c'est un mail
        (let ((entry (assoc (downcase item) tags)))
          (when (and entry (not (string-empty-p (cdr entry))))
            (push (cdr entry) result-tags))))
       (t nil)))                            ; inconnu : ignoré
    (setq result-tags (nreverse result-tags))
    (let* ((new-prefix
            (if result-tags
                (replace-regexp-in-string "TODO" "DELEGATED" prefix t t)
              (replace-regexp-in-string "TODO" "NEXT" prefix t t)))
           (body-part (if (string-empty-p body) "" (concat body " ")))
           (tags-part (if result-tags
                          (concat ":" (mapconcat #'identity result-tags ":") ":")
                        ""))
           (new-line  (string-trim-right (concat new-prefix body-part tags-part))))
      (cons (if result-tags 'delegated 'next) new-line))))

;;;; ----------------------------------------------------------------------
;;;; Fonction principale
;;;; ----------------------------------------------------------------------

(defun my-process-todo-tags (&optional csv-file)
  "Traite le buffer courant :
- transforme les lignes \"** TODO \" via allTag.csv (NEXT ou DELEGATED),
- supprime les lignes correspondant à `my-todo-delete-patterns',
- ajoute une section org \"* Output\" avec le résumé des transformations.

CSV-FILE, s'il est fourni, remplace la recherche automatique
dans la configuration Doom (`doom-user-dir`)."
  (interactive)
  (let* ((csv-file (or csv-file (my--locate-alltag-csv)))
         (tags     (my--load-tag-csv csv-file))
         (transforms '()) (deleted '()) (errors '())
         (todo-count 0) (next-count 0) (deleg-count 0))
    (if (null tags)
        (push (format "Fichier CSV introuvable ou vide (recherché dans doom-user-dir = %s)"
                      (if (boundp 'doom-user-dir) doom-user-dir "n/a"))
              errors)
      (condition-case err
          (progn
            ;; 0. supprime une éventuelle ancienne section * Output
            (save-excursion
              (goto-char (point-min))
              (when (re-search-forward "^\\* Output\\( \\|$\\)" nil t)
                (beginning-of-line)
                (let ((start (point)))
                  (if (re-search-forward "^\\* " nil t)
                      (progn (beginning-of-line)
                             (delete-region start (point)))
                    (delete-region start (point-max))))))
            ;; 1. traitement des TODO
            (save-excursion
              (goto-char (point-min))
              (while (re-search-forward "^\\(\\*\\* TODO \\)\\(.*\\)$" nil t)
                (let* ((old-line (match-string-no-properties 0))
                       (prefix   (match-string-no-properties 1))
                       (content  (match-string-no-properties 2))
                       (result   (my--process-todo-line prefix content tags)))
                  (when result
                    (let ((status   (car result))
                          (new-line (cdr result)))
                      (setq todo-count (1+ todo-count))
                      (if (eq status 'next)
                          (setq next-count  (1+ next-count))
                        (setq deleg-count (1+ deleg-count)))
                      (push (cons old-line new-line) transforms)
                      (replace-match new-line t t))))))
            ;; 2. suppression des lignes indésirables
            (save-excursion
              (goto-char (point-min))
              (while (not (eobp))
                (let ((line (buffer-substring-no-properties
                             (line-beginning-position) (line-end-position))))
                  (if (catch 'found
                        (dolist (re my-todo-delete-patterns)
                          (when (string-match-p re line)
                            (throw 'found t))))
                      (progn
                        (push line deleted)
                        (delete-region (line-beginning-position)
                                       (min (point-max)
                                            (1+ (line-end-position)))))
                    (forward-line 1))))))
        (error
         (push (error-message-string err) errors))))
    ;; 3. section * Output
    (save-excursion
      (goto-char (point-max))
      (unless (bolp) (insert "\n"))
      (insert "\n* Output\n")
      (insert (format "** Résumé\n- Fichier CSV : %s\n- TODO traités : %d\n  - NEXT      : %d\n  - DELEGATED : %d\n- Lignes supprimées : %d\n- Erreurs : %d\n- Statut : %s\n"
                      (or csv-file "<non trouvé>")
                      todo-count next-count deleg-count
                      (length deleted) (length errors)
                      (if errors "ERREUR" "OK")))
      (insert "** Erreurs\n")
      (if errors
          (dolist (e (reverse errors)) (insert (format "- %s\n" e)))
        (insert "Aucune erreur.\n"))
      (when transforms
        (insert "** Transformations\n")
        (dolist (tr (reverse transforms))
          (insert (format "- Ancien  : %s\n  → Nouveau : %s\n"
                          (car tr) (cdr tr)))))
      (when deleted
        (insert "** Lignes supprimées\n")
        (dolist (d (reverse deleted))
          (insert (format "- %s\n" d)))))))
