;;; my-agenda-tag.el --- Agenda par tag et copie/revue -*- lexical-binding: t; -*-

(require 'org)
(require 'org-agenda)
(require 'subr-x)


;;; ----------------------------------------------------------------
;;; M-a : sélectionner un tag et afficher l'agenda
;;; ----------------------------------------------------------------

(defun fpe-org-agenda-tag ()
  "Affiche l'agenda personnalisé pour un tag sélectionné."
  (interactive)
  (let* ((tags (org-global-tags-completion-table))
         (selected-tag (completing-read "Select a tag: " tags)))
    (select-frame-set-input-focus (make-frame))
    (generate-org-agenda-command selected-tag)))


;;; ----------------------------------------------------------------
;;; Génération de l'agenda
;;; ----------------------------------------------------------------

(defun generate-org-agenda-command (name)
  "Génère un agenda personnalisé pour le tag NAME."
  (let ((name-without-at (string-remove-prefix "@" name)))

    (setq org-agenda-custom-commands
          (cons
           (list
            "TMP"
            (format "Tasks for %s" name-without-at)
            (list

             ;; Tag avec @
             (list 'tags-todo
                    (format "%s+PRIORITY=\"A\"" name))

             (list 'tags-todo
                    (format "%s+PRIORITY=\"B\"" name))

             (list 'tags-todo
                    (format "%s+PRIORITY=\"C\"" name))

             (list 'tags-todo
                    (format "%s+DEADLINE<=\"<+15d>\"" name))

             (list 'tags-todo
                    (format "%s+SCHEDULED<=\"<+7d>\"" name))

             (list
              'tags-todo
              (format "%ss" name)
              '((org-agenda-skip-function
                 '(org-agenda-skip-entry-if
                   'deadline
                   'scheduled))))

             ;; Tag sans @
             (list 'tags-todo
                    (format "%s+PRIORITY=\"A\""
                            name-without-at))

             (list 'tags-todo
                    (format "%s+PRIORITY=\"B\""
                            name-without-at))

             (list 'tags-todo
                    (format "%s+PRIORITY=\"C\""
                            name-without-at))

             (list 'tags-todo
                    (format "%s-%s+DEADLINE<=\"<+15d>\""
                            name-without-at
                            name))

             (list 'tags-todo
                    (format "%s-%s+SCHEDULED<=\"<+7d>\""
                            name-without-at
                            name))

             (list
              'tags-todo
              (format "%s-%s"
                      name-without-at
                      name)
              '((org-agenda-skip-function
                 '(org-agenda-skip-entry-if
                   'deadline
                   'scheduled))))))

           org-agenda-custom-commands))

    (org-agenda nil "TMP")))


;;; ----------------------------------------------------------------
;;; Test : le noeud est-il sous "Journal" ?
;;; ----------------------------------------------------------------

(defun fpe-org-under-journal-p ()
  "Retourne non-nil si le heading courant est sous un heading Journal."
  (save-excursion
    (org-back-to-heading t)

    ;; `org-get-outline-path' retourne les parents du heading.
    (member "Journal" (org-get-outline-path))))


;;; ----------------------------------------------------------------
;;; Transformation du TODO en REVU [DATE]
;;; ----------------------------------------------------------------

(defun fpe-org-mark-as-reviewed ()
  "Remplace le TODO courant par REVU [YYYY-MM-DD].

Par exemple :

** DELEGATED Copier

devient :

** REVU [2026-10-09] Copier"
  (org-back-to-heading t)

  (let ((todo (org-get-todo-state)))

    (when todo
      (beginning-of-line)

      (when
          (re-search-forward
           (concat
            "^\\(\\*+ +\\)"
            (regexp-quote todo)
            "\\(?: +\\)")
           (line-end-position)
           t)

        (replace-match
         (concat
          "\\1REVU ["
          (format-time-string "%Y-%m-%d")
          "] ")
         t
         nil)))))


;;; ----------------------------------------------------------------
;;; M-A : copie + modification conditionnelle
;;; ----------------------------------------------------------------

(defun fpe-org-agenda-tag-copy ()
  "Copie les résultats de l'agenda dans le buffer courant.

Tous les noeuds trouvés sont copiés intégralement.

Ensuite, uniquement pour les noeuds dont le chemin Org contient
un parent nommé `Journal', le TODO original est remplacé par :

REVU [YYYY-MM-DD]

Les autres noeuds sont copiés mais ne sont pas modifiés."
  (interactive)

  (let* ((target-buffer (current-buffer))
         (target-marker (copy-marker (point) t))
         (tags (org-global-tags-completion-table))
         (selected-tag
          (completing-read "Select a tag: " tags))
         (seen (make-hash-table :test #'equal))
         entries)

    ;; ------------------------------------------------------------
    ;; 1. Générer le même agenda que M-a
    ;; ------------------------------------------------------------

    (generate-org-agenda-command selected-tag)

    ;; ------------------------------------------------------------
    ;; 2. Récupérer tous les résultats uniques
    ;; ------------------------------------------------------------

    (save-excursion
      (goto-char (point-min))

      (while (< (point) (point-max))

        (let ((marker
               (or
                (get-text-property (point) 'org-marker)
                (get-text-property (point) 'org-hd-marker))))

          (when (and (markerp marker)
                     (marker-buffer marker))

            (let ((key
                   (cons
                    (marker-buffer marker)
                    (marker-position marker))))

              ;; Evite les doublons entre les différentes
              ;; sections de l'agenda.
              (unless (gethash key seen)

                (puthash key t seen)

                (push
                 (copy-marker marker)
                 entries)))))

        (forward-line 1)))

    ;; Respecter l'ordre de l'agenda.
    (setq entries (nreverse entries))


    ;; ------------------------------------------------------------
    ;; 3. Copier TOUS les noeuds avant modification
    ;; ------------------------------------------------------------

    (with-current-buffer target-buffer

      (goto-char target-marker)

      (unless (bolp)
        (insert "\n"))

      (dolist (marker entries)

        (when (and (marker-buffer marker)
                   (marker-position marker))

          (let ((content

                 (with-current-buffer (marker-buffer marker)

                   (save-excursion
                     (goto-char marker)
                     (org-back-to-heading t)

                     (let ((begin (point))
                           (end
                            (save-excursion
                              (org-end-of-subtree t t)
                              (point))))

                       (buffer-substring-no-properties
                        begin
                        end))))))

            (insert content)

            (unless (bolp)
              (insert "\n"))

            (insert "\n")))))


    ;; ------------------------------------------------------------
    ;; 4. Modifier UNIQUEMENT les originaux sous Journal
    ;; ------------------------------------------------------------

    (dolist (marker entries)

      (when (and (marker-buffer marker)
                 (marker-position marker))

        (with-current-buffer (marker-buffer marker)

          (save-excursion
            (goto-char marker)
            (org-back-to-heading t)

            ;; Important :
            ;; seuls les noeuds sous Journal sont modifiés.
            (when (fpe-org-under-journal-p)
              (fpe-org-mark-as-reviewed)))

          ;; Sauvegarder si le fichier a réellement été modifié.
          (when (and buffer-file-name
                     (buffer-modified-p))
            (save-buffer)))))


    ;; ------------------------------------------------------------
    ;; 5. Retour au buffer initial
    ;; ------------------------------------------------------------

    (when (buffer-live-p target-buffer)

      (switch-to-buffer target-buffer)

      (goto-char target-marker))


    ;; ------------------------------------------------------------
    ;; 6. Nettoyage
    ;; ------------------------------------------------------------

    (set-marker target-marker nil)

    (message
     "%d noeud(s) copié(s) ; noeuds sous Journal marqués REVU [%s]"
     (length entries)
     (format-time-string "%Y-%m-%d"))))


;;; ----------------------------------------------------------------
;;; Raccourcis
;;; ----------------------------------------------------------------

(global-set-key
 (kbd "M-a")
 #'fpe-org-agenda-tag)

(global-set-key
 (kbd "M-A")
 #'fpe-org-agenda-tag-copy)


(provide 'my-agenda-tag)

;;; my-agenda-tag.el ends here
