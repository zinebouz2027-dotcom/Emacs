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

;;; inbox-mail.el --- Traitement des buffers InBoxMail (org)  -*- lexical-binding: t; -*-

;;; Commentary:
;; Usage :
;;   M-x inbox-mail-process
;; Debug :
;;   M-x inbox-mail-toggle-debug   (ou (setq inbox-mail-debug t))

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defgroup inbox-mail nil
  "Traitement des buffers InBoxMail."
  :group 'org
  :prefix "inbox-mail-")

(defcustom inbox-mail-tag-csv
  (expand-file-name "allTag.csv"
                    (or (and (boundp 'doom-user-dir) doom-user-dir)
                        user-emacs-directory))
  "Chemin du fichier CSV (Tag;Mail;Type;)."
  :type 'file
  :group 'inbox-mail)

(defcustom inbox-mail-debug nil
  "Si non-nil, trace les étapes dans *Messages*."
  :type 'boolean
  :group 'inbox-mail)

(defcustom inbox-mail-removal-patterns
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
  "Regexps des lignes à supprimer."
  :type '(repeat regexp)
  :group 'inbox-mail)

(defun inbox-mail-toggle-debug ()
  "Active/désactive `inbox-mail-debug'."
  (interactive)
  (setq inbox-mail-debug (not inbox-mail-debug))
  (message "InBoxMail debug: %s" (if inbox-mail-debug "ON" "OFF")))

(defun inbox-mail--debug (fmt &rest args)
  "Trace debug si `inbox-mail-debug'."
  (when inbox-mail-debug
    (apply #'message (concat "InBoxMail DEBUG: " fmt) args)))

;; ---------------------------------------------------------------------------
;; Chargement du CSV
;; ---------------------------------------------------------------------------
(defun inbox-mail--load-tags (csv-file)
  "Charge CSV-FILE dans une table de hachage EMAIL -> TAG (chaîne ou \"\")."
  (let ((table (make-hash-table :test 'equal)))
    (when (file-exists-p csv-file)
      (inbox-mail--debug "Chargement CSV %s" csv-file)
      (with-temp-buffer
        (insert-file-contents csv-file)
        (goto-char (point-min))
        (while (not (eobp))
          (let ((line (string-trim
                       (buffer-substring-no-properties
                        (line-beginning-position) (line-end-position)))))
            (unless (or (string-empty-p line)
                        (string-prefix-p "Tag;" line))
              (let* ((fields (split-string line ";"))
                     (tag  (string-trim (or (nth 0 fields) "")))
                     (mail (string-trim (or (nth 1 fields) ""))))
                (unless (string-empty-p mail)
                  (inbox-mail--debug "  %s -> %S" mail tag)
                  (puthash (downcase mail) tag table)))))
          (forward-line 1))))
    table))

;; ---------------------------------------------------------------------------
;; Parsing des lignes TODO
;; ---------------------------------------------------------------------------
(defun inbox-mail--parse-emails (line)
  "Parse LINE ; renvoie (TEXT . EMAILS) ou nil si ce n'est pas un TODO.
EMAILS est une liste de chaînes (éventuellement vide)."
  (when (string-match
         "\\`\\*\\* TODO[[:space:]]+\\(.*?\\)\\(?:[[:space:]]+\\([^[:space:]]*@[^[:space:]]+\\)\\)?\\'"
         line)
    (let* ((text  (match-string 1 line))
           (block (match-string 2 line))
           (emails (when block
                     (split-string block ";" t "[[:space:]]+"))))
      (cons text emails))))

(defun inbox-mail--clean-tag (tag)
  "Retire les ':' encadrant TAG."
  (let ((s (string-trim tag)))
    (setq s (string-trim-left  s "[:]+"))
    (setq s (string-trim-right s "[:]+"))
    s))

(defun inbox-mail--format-tags (tags)
  "Formate TAGS en :tag1:tag2: (sans ':' doublés)."
  (concat ":" (mapconcat #'inbox-mail--clean-tag tags ":") ":"))

;; ---------------------------------------------------------------------------
;; Suppression de lignes parasites
;; ---------------------------------------------------------------------------
(defun inbox-mail--should-delete-p (line)
  "Non-nil si LINE doit être supprimée."
  (and (not (string-empty-p (string-trim line)))
       (not (string-prefix-p "*" line))   ; titres org
       (not (string-prefix-p "#" line))   ; directives org
       (not (string-prefix-p ":" line))   ; property drawers
       (cl-some (lambda (re) (string-match-p re line))
                inbox-mail-removal-patterns)))

;; ---------------------------------------------------------------------------
;; Fonction principale
;; ---------------------------------------------------------------------------
(defun inbox-mail-process ()
  "Traite le buffer InBoxMail courant."
  (interactive)
  (save-excursion
    (let* ((csv-exists (file-exists-p inbox-mail-tag-csv))
           (tags (if csv-exists
                     (inbox-mail--load-tags inbox-mail-tag-csv)
                   (make-hash-table :test 'equal)))
           (stats (list :next 0 :delegated 0 :unchanged 0 :deleted 0
                        :errors nil :warnings nil)))

      (unless csv-exists
        (push (list :error :csv-missing inbox-mail-tag-csv)
              (plist-get stats :errors)))

      ;; --- Phase 1 : traitement des lignes ** TODO -------------------------
      (goto-char (point-min))
      (while (re-search-forward "^\\*\\* TODO .*$" nil t)
        (let* ((beg (line-beginning-position))
               (end (line-end-position))
               (line (buffer-substring-no-properties beg end))
               (parsed (inbox-mail--parse-emails line))
               (new-line nil))
          (inbox-mail--debug "Ligne : %S" line)
          (when parsed
            (let ((text   (car parsed))
                  (emails (cdr parsed)))
              (inbox-mail--debug "  text=%S emails=%S" text emails)
              (cond
               ;; Aucun email -> NEXT
               ((null emails)
                (setq new-line (concat "** NEXT " text))
                (cl-incf (plist-get stats :next)))

               ;; Emails présents
               (t
                (let* ((lookups
                        (mapcar (lambda (e)
                                  (let* ((e   (string-trim e))
                                         (key (downcase e))
                                         (tag (gethash key tags 'not-found)))
                                    (cons e tag)))
                                emails))
                       (missing (cl-remove-if-not
                                 (lambda (p) (eq (cdr p) 'not-found))
                                 lookups)))
                  (inbox-mail--debug "  lookups=%S" lookups)
                  (cond
                   ;; Au moins un email inconnu -> laisser TODO (revue manuelle)
                   (missing
                    (inbox-mail--debug "  inconnus=%S" (mapcar #'car missing))
                    (push (list :warning :unknown-emails
                                (mapcar #'car missing) line)
                          (plist-get stats :warnings))
                    (cl-incf (plist-get stats :unchanged)))
                   ;; Tous connus
                   (t
                    (let ((non-empty (cl-remove-if
                                      (lambda (p) (string-empty-p (cdr p)))
                                      lookups)))
                      (if non-empty
                          ;; DELEGATED :...:
                          (progn
                            (setq new-line
                                  (concat "** DELEGATED " text " "
                                          (inbox-mail--format-tags
                                           (mapcar #'cdr non-empty))))
                            (cl-incf (plist-get stats :delegated)))
                        ;; Tous tags vides -> NEXT
                        (setq new-line (concat "** NEXT " text))
                        (cl-incf (plist-get stats :next)))))))))))
          (when new-line
            (delete-region beg end)
            (goto-char beg)
            (insert new-line))))

      ;; --- Phase 2 : suppression des lignes parasites ----------------------
      (goto-char (point-min))
      (while (not (eobp))
        (let ((line (buffer-substring-no-properties
                     (line-beginning-position) (line-end-position))))
          (if (inbox-mail--should-delete-p line)
              (progn
                (inbox-mail--debug "Suppression : %S" line)
                (delete-region (line-beginning-position)
                               (min (point-max) (1+ (line-end-position))))
                (cl-incf (plist-get stats :deleted)))
            (forward-line 1))))

      ;; --- Phase 3 : section * Output / ** Résumé --------------------------
      (inbox-mail--append-output stats))))

(defun inbox-mail--append-output (stats)
  "Ajoute la section * Output avec STATS."
  (goto-char (point-max))
  (unless (bolp) (insert "\n"))
  (insert "\n* Output\n")
  (insert "** Résumé\n")
  (let ((errors   (plist-get stats :errors))
        (warnings (plist-get stats :warnings)))
    (insert (format "- NEXT            : %d\n" (plist-get stats :next)))
    (insert (format "- DELEGATED       : %d\n" (plist-get stats :delegated)))
    (insert (format "- TODO inchangées : %d\n" (plist-get stats :unchanged)))
    (insert (format "- Lignes supprimées : %d\n" (plist-get stats :deleted)))
    (insert (format "- Erreurs         : %d\n" (length errors)))
    (insert (format "- Avertissements  : %d\n" (length warnings)))
    (insert "\n")
    (cond
     (errors   (insert "** ERREUR : des erreurs sont survenues.\n"))
     (warnings (insert "** OK avec avertissements.\n"))
     (t        (insert "** OK : traitement terminé sans erreur.\n"))))
  (insert "\n** Détails\n")
  (let ((errors   (plist-get stats :errors))
        (warnings (plist-get stats :warnings)))
    ;; Erreurs
    (insert "*** Erreurs\n")
    (if errors
        (dolist (e errors)
          (if (eq (nth 1 e) :csv-missing)
              (insert (format "- Fichier CSV introuvable : %s\n" (nth 2 e)))
            (insert (format "- %S\n" e))))
      (insert "Aucune.\n"))
    ;; Avertissements
    (insert "\n*** Avertissements\n")
    (if warnings
        (dolist (w warnings)
          (if (eq (nth 1 w) :unknown-emails)
              (insert (format "- Emails inconnus dans allTag.csv : %s\n  Ligne : %S\n"
                              (mapconcat #'identity (nth 2 w) ", ")
                              (nth 3 w)))
            (insert (format "- %S\n" w))))
      (insert "Aucun.\n"))))

(provide 'inbox-mail)
;;; inbox-mail.el ends here
