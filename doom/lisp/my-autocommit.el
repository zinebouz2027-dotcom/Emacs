;;; my-autocommit.el --- Commit git à chaque sauvegarde -*- lexical-binding: t; -*-

;;; Commentary:
;; À chaque sauvegarde d'un fichier situé dans un dépôt git, dont la racine est
;; dans `my/autocommit-roots', tous les changements du dépôt sont ajoutés et
;; commités localement. Le message liste les fichiers modifiés (statut court)
;; puis le diff complet.
;;
;; Aucun push n'est effectué. Pour désactiver : (remove-hook 'after-save-hook
;; #'my/autocommit-after-save).

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defvar my/autocommit-roots
  (list (expand-file-name (or (bound-and-true-p doom-user-dir) "~/.config/doom/")))
  "Dossiers dont les dépôts git sont commités à chaque sauvegarde.
Les notes Org (OneDrive, GTD…) ne doivent PAS figurer ici.")

(defun my/autocommit--git (root &rest args)
  "Lance git dans ROOT avec ARGS. Renvoie (CODE . SORTIE)."
  (with-temp-buffer
    (let ((code (apply #'call-process "git" nil t nil "-C" root args)))
      (cons code (buffer-string)))))

(defun my/autocommit--racine (file)
  "Racine du dépôt de FILE, seulement si c'est le dépôt attendu.
Le dépôt attendu est le dossier parent de la racine de configuration
(par exemple ~/Repos/Emacs/ pour ~/Repos/Emacs/doom/). Si le dossier de
configuration est copié hors d'un clone, ou si le dépôt git le plus proche
est un autre dépôt (dotfiles…), rien n'est commité."
  (let ((config (cl-find-if (lambda (dir) (file-in-directory-p file dir))
                            my/autocommit-roots)))
    (when config
      (let* ((attendue (file-name-directory
                        (directory-file-name (expand-file-name config))))
             (trouvee (locate-dominating-file (file-name-directory file) ".git")))
        (when (and trouvee (equal (expand-file-name trouvee) attendue))
          (expand-file-name trouvee))))))

(defun my/autocommit-after-save ()
  "Commite tous les changements du dépôt du fichier sauvegardé."
  (when buffer-file-name
    (let* ((file (expand-file-name buffer-file-name))
           (root (my/autocommit--racine file)))
      (when root
        (my/autocommit--git root "add" "-A")
        (let ((statut (string-trim-right
                       (cdr (my/autocommit--git root "status" "--porcelain")))))
          (unless (string-empty-p statut)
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
                      (unless (zerop (car res))
                        (message "Autocommit échoué : %s" (string-trim (cdr res))))))
                (delete-file message-file)))))))))

(add-hook 'after-save-hook #'my/autocommit-after-save)

(provide 'my-autocommit)

;;; my-autocommit.el ends here
