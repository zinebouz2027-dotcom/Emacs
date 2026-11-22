;;; fab-inbox-mail.el --- Tri de l'InboxMail Org -*- lexical-binding: t; -*-

;; Usage : dans le buffer InboxMail, M-x fab/trie-inbox-mail
;; Debug : M-x fab/inbox-toggle-debug, puis relancer ; traces dans *fab-inbox-debug*

(require 'subr-x)
(require 'cl-lib)

(defgroup fab-inbox nil "Tri de l'InboxMail." :group 'org)

(defcustom fab-inbox-alltag-file
  (expand-file-name "allTag.csv"
                    (if (boundp 'doom-user-dir) doom-user-dir "~/.config/doom/"))
  "Fichier CSV Tag;Mail;Type;"
  :type 'file)

(defcustom fab-inbox-delete-patterns
  '("C1 - General" "Bonjour" "Merci" "Fabien Prestavoine"
    "Directeur Opérationnel R&D Applications Logicielles"
    "125 Avenue Louis Roche" "Fabien\\.prestavoine@stago\\.com"
    "www\\.stago\\.fr" "^Avant d'imprimer" "^Always think "
    "^De" "^Envoyé" "^À" "^Cc" "^Objet" "^From" "^Sent" "^Subject"
    "^Cordialement" "^<.*@.*>" "🟡 C1" "^[[:space:]] +[[:space:]]$")
  "Regexps (sensibles à la casse) : toute ligne du corps qui matche est effacée."
  :type '(repeat regexp))

(defcustom fab-inbox-delete-exact-lines
  '("EXTERNAL email: Do not click on links or attachments unless you recognize the"
    "sender and know the content is safe.")
  "Lignes effacées si elles sont exactement égales (espaces finaux ignorés)."
  :type '(repeat string))

(defvar fab-inbox-debug nil "Non-nil : traces dans *fab-inbox-debug*.")
(defvar fab-inbox--changes nil)
(defconst fab-inbox--mail-re
  "\\`[^@[:space:];]+@[^@[:space:];]+\\.[^@[:space:];]+\\'")

(defun fab-inbox--log (fmt &rest args)
  (when fab-inbox-debug
    (with-current-buffer (get-buffer-create "*fab-inbox-debug*")
      (goto-char (point-max))
      (insert (format-time-string "[%T] ") (apply #'format fmt args) "\n"))))

(defun fab/inbox-toggle-debug ()
  "Active/désactive les traces de `fab/trie-inbox-mail'."
  (interactive)
  (setq fab-inbox-debug (not fab-inbox-debug))
  (message "fab-inbox debug : %s" (if fab-inbox-debug "ON (*fab-inbox-debug*)" "OFF")))

(defun fab-inbox--change (fmt &rest args)
  (let ((s (apply #'format fmt args)))
    (push s fab-inbox--changes)
    (fab-inbox--log "CHANGE %s" s)))

;;; CSV

(defun fab-inbox--read-tags (file)
  "Retourne une table mail(minuscule) -> tag (chaîne, éventuellement vide)."
  (unless (file-readable-p file)
    (error "Fichier de tags introuvable : %s" file))
  (let ((table (make-hash-table :test #'equal)))
    (with-temp-buffer
      (insert-file-contents file)
      (dolist (line (split-string (buffer-string) "\n" t))
        (let ((f (split-string (string-trim line) ";")))
          (when (and (>= (length f) 2)
                     (string-match-p "@" (nth 1 f)))
            (puthash (downcase (string-trim (nth 1 f)))
                     (string-trim (nth 0 f)) table)
            (fab-inbox--log "CSV %s -> '%s'" (nth 1 f) (nth 0 f))))))
    (fab-inbox--log "CSV : %d entrées lues depuis %s" (hash-table-count table) file)
    table))

;;; Titres

(defun fab-inbox--split-title (text)
  "Sépare TEXT en (TITRE . MAILS) ; MAILS = adresses en fin de ligne."
  (let ((rest (string-trim-right text)) mails done)
    (while (and (not done)
                (string-match "\\(?:\\`\\|[[:space:];]\\)\\([^[:space:];]+\\)[[:space:];]*\\'" rest))
      (let ((tok (match-string 1 rest))
            (beg (match-beginning 1)))
        (if (string-match-p fab-inbox--mail-re tok)
            (progn (push tok mails)
                   (setq rest (string-trim-right (substring rest 0 beg) "[[:space:];]+")))
          (setq done t))))
    (cons rest mails)))

(defun fab-inbox--process-headings (tags)
  (goto-char (point-min))
  (let ((case-fold-search nil))
    (while (re-search-forward "^\\*\\* TODO \\(.*\\)$" nil t)
      ;; Sauvegarder tout de suite : split-title écrase les match-data
      (let* ((beg (match-beginning 0))
             (end (match-end 0))
             (old (match-string-no-properties 0))
             (split (save-match-data
                      (fab-inbox--split-title (match-string-no-properties 1))))
             (title (car split))
             tag-list unknown)
        (fab-inbox--log "TITRE '%s' | mails=%S" title (cdr split))
        (dolist (m (cdr split))
          (let ((tag (gethash (downcase m) tags :absent)))
            (cond ((eq tag :absent)
                   (push m unknown)
                   (fab-inbox--change "ATTENTION : mail inconnu de allTag.csv, conservé : %s" m))
                  ((string-empty-p tag) nil)
                  (t (cl-pushnew (string-trim tag ":+" ":+") tag-list :test #'equal)))))
        (setq tag-list (nreverse tag-list) unknown (nreverse unknown))
        (let ((new (concat "** " (if tag-list "DELEGATED" "NEXT") " " title
                           (if unknown (concat " " (string-join unknown " ")) "")
                           (if tag-list (concat " :" (string-join tag-list ":") ":") ""))))
          (goto-char beg)
          (delete-region beg end)
          (insert new)                  ; le point est après le titre : la recherche avance
          (fab-inbox--change "Titre : « %s » → « %s »" old new))))))

;;; Nettoyage du corps

(defun fab-inbox--delete-reason (line in-body)
  (cond ((string-match-p "\\`#\\+" line) "en-tête #+ dupliqué")
        ((member (string-trim-right line) fab-inbox-delete-exact-lines) "ligne exacte")
        ((cl-find-if (lambda (re) (string-match-p re line)) fab-inbox-delete-patterns)
         (format "motif « %s »"
                 (cl-find-if (lambda (re) (string-match-p re line)) fab-inbox-delete-patterns)))
        ((and in-body (string-blank-p line)) "ligne vide du Body")))

(defun fab-inbox--clean-lines ()
  (let ((case-fold-search nil) in-body)
    (goto-char (point-min))
    (when (re-search-forward "^\\*\\* " nil t)
      (beginning-of-line)
      (catch 'stop
        (while (not (eobp))
          (let ((line (buffer-substring-no-properties
                       (line-beginning-position) (line-end-position))))
            (if (string-prefix-p "*" line)
                (progn
                  (when (string-match-p "\\`\\* Output" line) (throw 'stop nil))
                  (setq in-body (string-match-p "\\`\\*+ Body[[:space:]]*\\'" line))
                  (forward-line 1))
              (let ((reason (fab-inbox--delete-reason line in-body)))
                (if (not reason)
                    (forward-line 1)
                  (unless (string-blank-p line)
                    (fab-inbox--change "Ligne effacée (%s) : %s" reason line))
                  (delete-region (line-beginning-position)
                                 (min (point-max) (1+ (line-end-position)))))))))))))

(defun fab-inbox--remove-empty-bodies ()
  (goto-char (point-min))
  (let ((case-fold-search nil))
    (while (re-search-forward "^\\*+ Body[[:space:]]*$" nil t)
      (let ((body-beg (line-beginning-position))
            (body-end (min (point-max) (1+ (line-end-position)))))
        (when (save-excursion
                (goto-char body-end)
                (skip-chars-forward " \t\n")
                (or (eobp) (looking-at-p "^\\*")))
          (let ((beg body-beg)
                (prev (save-excursion
                        (goto-char body-beg)
                        (forward-line -1)
                        (buffer-substring-no-properties
                         (line-beginning-position) (line-end-position)))))
            ;; La ligne du dessus (lien outlook) n'est effacée que si c'est un sous-titre
            (when (string-match-p "\\`\\*\\*\\*+ " prev)
              (setq beg (save-excursion (goto-char body-beg) (forward-line -1) (point)))
              (fab-inbox--change "Body vide : ligne du dessus effacée : %s" prev))
            (fab-inbox--change "Body vide : ligne « Body » effacée")
            (delete-region beg body-end)
            (goto-char beg)))))))

;;; Output

(defun fab-inbox--write-output (status &optional err)
  (save-excursion
    (goto-char (point-min))
    (when (re-search-forward "^\\* Output" nil t)
      (delete-region (line-beginning-position) (point-max)))
    (goto-char (point-max))
    (unless (bolp) (insert "\n"))
    (insert "* Output\n"
            (format "** %s — %s\n" status (format-time-string "%Y-%m-%d %H:%M")))
    (when err (insert (format "** ERREUR : %s\n" err)))
    (insert (format "** Changements (%d)\n" (length fab-inbox--changes)))
    (dolist (c (reverse fab-inbox--changes))
      (insert "- " (replace-regexp-in-string "\n" " " c) "\n"))))

;;;###autoload
(defun fab/trie-inbox-mail ()
  "Trie l'InboxMail du buffer courant (voir TrieInBoxMail.md)."
  (interactive)
  (setq fab-inbox--changes nil)
  (fab-inbox--log "===== Début sur %s =====" (buffer-name))
  (condition-case err
      (save-excursion
        (let ((tags (fab-inbox--read-tags fab-inbox-alltag-file)))
          (fab-inbox--process-headings tags)
          (fab-inbox--clean-lines)
          (fab-inbox--remove-empty-bodies))
        (fab-inbox--write-output "OK")
        (message "InboxMail trié : %d changement(s)" (length fab-inbox--changes)))
    (error
     (fab-inbox--log "ERREUR %S" err)
     (fab-inbox--write-output "ÉCHEC" (error-message-string err))
     (message "InboxMail : ERREUR %s" (error-message-string err)))))

(provide 'fab-inbox-mail)
;;; fab-inbox-mail.el ends here
