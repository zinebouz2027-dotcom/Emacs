(defun org-roam-dashboard-tt-tags ()
  "Crée un dashboard avec tous les nœuds taggés TT."
  (interactive)
  (let ((nodes (seq-filter
                (lambda (node)
                  (member "@XGZ" (org-roam-node-tags node)))
                (org-roam-node-list))))
    (with-current-buffer (get-buffer-create "*Org-roam TT Dashboard*")
      (erase-buffer)
      (insert "# Dashboard: Nœuds avec tag TT\n\n")
      (insert (format "** Total: %d nœuds **\n\n" (length nodes)))

      (dolist (node nodes)
        (insert (format "## %s\n" (org-roam-node-title node)))
        (insert (format "ID: %s\n" (org-roam-node-id node)))
        (insert (format "Fichier: %s\n" (org-roam-node-lazy-content node)))

        (when (org-roam-node-refs node)
          (insert (format "Références: %s\n"
                          (mapconcat #'identity (org-roam-node-refs node) ", "))))
        (insert "\n---\n\n"))

      (org-mode)
      (goto-char (point-min))
      (pop-to-buffer (current-buffer)))))

(defun fpe-org-agenda-tag ()
  "Generate and display a custom agenda command for the selected tag."
  (interactive)
  (traiter-fichier-tag "~/OneDrive - Diagnostica Stago/GTD/tag.txt")
  )

(defun traiter-fichier-tag (fichier)
  "Traite chaque ligne du FICHIER en appelant la fonction generate-org-agenda-command avec le contenu de la ligne."
  (interactive "Fichier à traiter: ")
  (when (file-readable-p fichier)
    (with-temp-buffer
      (insert-file-contents fichier)
      (goto-char (point-min))
      (while (not (eobp))
        (let ((ligne (buffer-substring-no-properties
                      (line-beginning-position)
                      (line-end-position))))
          (when (> (length ligne) 0)  ; ignorer les lignes vides si nécessaire
            (generate-org-agenda-command ligne)))
        (forward-line 1)))))

(defun generate-org-agenda-command (name)
  "Generate a custom agenda command for tasks with a specific tag."

  (setq NameWithoutAt (string-remove-prefix "@" name))
  (princ NameWithoutAt)

  (setq org-agenda-custom-commands
        (cons (list "TMP" (format "Tasks for %s" NameWithoutAt)
                    (list
                     (list 'tags-todo (format "%s+PRIORITY=\"A\"&-SCHEDULED={.}&-DEADLINE={.}/!+NEXT" name))
                     (list 'tags-todo (format "%s+DEADLINE<=\"<+7d>\"" name))
                     (list 'tags-todo (format "%s+SCHEDULED<=\"<today>\"" name))
                     (list 'tags-todo (format "%s+&-SCHEDULED={.}&-DEADLINE={.}/!+TODELEGATE" name))
                     (list 'tags-todo (format "%s+PRIORITY=\"A\"&-SCHEDULED={.}&-DEADLINE={.}/!-NEXT" name))
                     (list 'tags-todo (format "%s+DEADLINE<=\"<+15d>\"&+DEADLINE>=\"<+1d>\"" name))
                     (list 'tags-todo (format "%s+PRIORITY=\"B\"&-SCHEDULED={.}&-DEADLINE={.}/!+NEXT" name))
                     (list 'tags-todo (format "%s+PRIORITY=\"B\"&-SCHEDULED={.}&-DEADLINE={.}/!-NEXT" name))

                     (list 'tags-todo (format "%s+PRIORITY=\"A\"&-SCHEDULED={.}&-DEADLINE={.}/!+NEXT" NameWithoutAt))
                     (list 'tags-todo (format "%s+DEADLINE<=\"<+7d>\"" NameWithoutAt))
                     (list 'tags-todo (format "%s+SCHEDULED<=\"<today>\"" NameWithoutAt))
                     (list 'tags-todo (format "%s+&-SCHEDULED={.}&-DEADLINE={.}/!+TODELEGATE" NameWithoutAt))
                     (list 'tags-todo (format "%s+PRIORITY=\"A\"&-SCHEDULED={.}&-DEADLINE={.}/!-NEXT" NameWithoutAt))
                     (list 'tags-todo (format "%s+DEADLINE<=\"<+15d>\"&+DEADLINE>=\"<+1d>\"" NameWithoutAt))
                     (list 'tags-todo (format "%s+PRIORITY=\"B\"&-SCHEDULED={.}&-DEADLINE={.}/!+NEXT" NameWithoutAt))
                     (list 'tags-todo (format "%s+PRIORITY=\"B\"&-SCHEDULED={.}&-DEADLINE={.}/!-NEXT" NameWithoutAt))
                     ))
              org-agenda-custom-commands))
  (with-temp-buffer
    (org-agenda nil "TMP")
    (setq result (buffer-string)))
  (princ result)

  (when (string-match-p "[^[:space:]]" result)
    (with-temp-file (string-remove-prefix "@" (concat name ".txt")) (insert result)))
  )

(add-to-list 'auto-mode-alist '("\\.txt\\'" . org-mode))
(setq org-roam-file-extensions '("org" "txt"))
(setq user-directory "~/OneDrive - Diagnostica Stago/")
(setq gtd-directory (concat user-directory "GTD/"))
(setq org-directory (concat gtd-directory "/RoamNotes/"))
(setq org-action-directory (concat org-directory "/Action/"))
(setq org-default-notes-file (concat org-action-directory "inbox.txt"))
(setq org-default-journal-file (concat org-directory "journal.txt"))
(setq org-agenda-files (directory-files-recursively org-action-directory "\\.txt$"))
(setq org-archive-location (concat gtd-directory (concat "/Archive/%s_archive::" (format-time-string "%Y%m%d%H%M%S" (current-time)) ".txt")))
(setq org-roam-directory org-directory)
(setq org-roam-db-location (concat user-directory "/org-roam-perso.db"))
(setq org-roam-completion-everywhere t)

(defun org-agenda-delete-empty-blocks ()
  "Remove empty agenda blocks.
  A block is identified as empty if there are fewer than 2
  non-empty lines in the block (excluding the line with
  `org-agenda-block-separator' characters)."
  (when org-agenda-compact-blocks
    (user-error "Cannot delete empty compact blocks"))
  (setq buffer-read-only nil)
  (save-excursion
    (goto-char (point-min))
    (let* ((blank-line-re "^\\s-*$")
           (content-line-count (if (looking-at-p blank-line-re) 0 1))
           (start-pos (point))
           (block-re (format "%c\\{10,\\}" org-agenda-block-separator)))
      (while (and (not (eobp)) (forward-line))
        (cond
         ((looking-at-p block-re)
          (when (< content-line-count 2)
            (delete-region start-pos (1+ (point-at-bol))))
          (setq start-pos (point))
          (forward-line)
          (setq content-line-count (if (looking-at-p blank-line-re) 0 1)))
         ((not (looking-at-p blank-line-re))
          (setq content-line-count (1+ content-line-count)))))
      (when (< content-line-count 2)
        (delete-region start-pos (point-max)))
      (goto-char (point-min))
      ;; The above strategy can leave a separator line at the beginning
      ;; of the buffer.
      (when (looking-at-p block-re)
        (delete-region (point) (1+ (point-at-eol))))))
  (setq buffer-read-only t))

(add-hook 'org-agenda-finalize-hook #'org-agenda-delete-empty-blocks)
