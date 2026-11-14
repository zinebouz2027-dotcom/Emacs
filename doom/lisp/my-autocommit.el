;;; my-autocommit.el --- Commit git à chaque sauvegarde -*- lexical-binding: t; -*-

;;; Commentary:
;; À chaque sauvegarde d'un fichier appartenant à un dépôt git, ce dépôt est
;; commité localement : tous ses changements sont ajoutés, quel que soit le
;; type de fichier. Le message liste les fichiers modifiés (statut court) puis
;; le diff complet. Pour limiter aux dossiers choisis, renseigner
;; `my/autocommit-roots'.
;;
;; Aucun push n'est effectué. Pour désactiver : (remove-hook 'after-save-hook
;; #'my/autocommit-after-save).
;;
;; Traces : uniquement en mode debug, c'est-à-dire avec `emacs --debug-init'
;; ou si `my/autocommit-debug' vaut t. En mode normal, le hook est silencieux.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defvar my/autocommit-roots nil
  "Dossiers limitant les commits automatiques.
Si nil, tout fichier sauvegardé dans un dépôt git est commité, quel que soit
son type. Si c'est une liste de dossiers, seuls les fichiers situés sous l'un
d'eux sont commités.")

(defvar my/autocommit-debug nil
  "Si non nil, le hook écrit ses traces dans *Messages*.
Les traces sont aussi activées par `emacs --debug-init'.")

(defun my/autocommit--debug-p ()
  "Non nil si le mode debug est actif."
  (or my/autocommit-debug
      (and (boundp 'init-file-debug) init-file-debug)))

(defvar my/autocommit-log-file
  (expand-file-name "my-autocommit.log" (or (getenv "XDG_CACHE_HOME") "~/.cache"))
  "Fichier où sont écrites les traces en mode debug.
Écrit dans un fichier car `message-log-max' est nil dans la configuration.")

(defun my/autocommit--trace (fmt &rest args)
  "Trace formatée avec FMT et ARGS, uniquement en mode debug.
Écrite dans `my/autocommit-log-file' et affichée dans l'écho."
  (when (my/autocommit--debug-p)
    (let ((ligne (concat (format-time-string "%F %T") " [autocommit] "
                         (apply #'format fmt args) "\n")))
      (make-directory (file-name-directory my/autocommit-log-file) t)
      (write-region ligne nil my/autocommit-log-file 'append 'silent)
      (message "%s" (string-trim-right ligne)))))

(defun my/autocommit--git (root &rest args)
  "Lance git dans ROOT avec ARGS. Renvoie (CODE . SORTIE)."
  (with-temp-buffer
    (let ((code (apply #'call-process "git" nil t nil "-C" root args)))
      (cons code (buffer-string)))))

(defun my/autocommit--racine (file)
  "Racine du dépôt git auquel appartient FILE, si FILE est sous `my/autocommit-roots'.
C'est le dépôt git le plus proche de FILE, quel qu'il soit."
  (if (and my/autocommit-roots
           (not (cl-some (lambda (dir) (file-in-directory-p file dir))
                         my/autocommit-roots)))
      (progn
        (my/autocommit--trace "ignoré, hors de my/autocommit-roots : %s" file)
        nil)
    (let ((dir (locate-dominating-file (file-name-directory file) ".git")))
      (if dir
          (expand-file-name dir)
        (my/autocommit--trace "aucun dépôt git pour %s" file)
        nil))))

(defun my/autocommit-after-save ()
  "Commite tous les changements du dépôt du fichier sauvegardé."
  (when buffer-file-name
    (let* ((file (expand-file-name buffer-file-name))
           (root (my/autocommit--racine file)))
      (when root
        (my/autocommit--trace "dépôt : %s" root)
        (let ((add (my/autocommit--git root "add" "-A")))
          (unless (zerop (car add))
            (my/autocommit--trace "git add a échoué : %s" (string-trim (cdr add)))))
        (let ((statut (string-trim-right
                       (cdr (my/autocommit--git root "status" "--porcelain")))))
          (if (string-empty-p statut)
              (my/autocommit--trace "aucun changement à commiter")
            (let* ((nb (length (split-string statut "\n" t)))
                   (diff (cdr (my/autocommit--git root "diff" "--cached")))
                   (message-file (make-temp-file "autocommit-msg-")))
              (unwind-protect
                  (progn
                    (with-temp-file message-file
                      (insert (format "Sauvegarde auto : %d fichier(s) modifié(s)\n\n"
                                      nb))
                              (insert "Fichiers :\n" statut "\n\n")
                              (insert "Diff :\n" diff))
                    (let ((res (my/autocommit--git root "commit" "-q" "-F" message-file)))
                      (if (zerop (car res))
                          (my/autocommit--trace "commit créé : %d fichier(s)" nb)
                        (my/autocommit--trace "commit échoué : %s"
                                              (string-trim (cdr res))))))
                (delete-file message-file)))))))))

(add-hook 'after-save-hook #'my/autocommit-after-save)

(provide 'my-autocommit)

;;; my-autocommit.el ends here
