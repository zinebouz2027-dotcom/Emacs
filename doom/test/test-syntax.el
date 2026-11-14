;;; test-syntax.el --- Lecture, en-têtes et chemins personnels des fichiers -*- lexical-binding: t; -*-

;;; Commentary:
;; Tests ERT (emacs --batch) qui ne chargent rien :
;;   - chaque fichier .el se lit entièrement (pas de parenthèse orpheline) ;
;;   - chaque fichier de lisp/ annonce son nom et lexical-binding ;
;;   - les chemins personnels en dur ne apparaissent que dans les fichiers connus.

;;; Code:

(require 'ert)
(require 'cl-lib)

(defconst my/test-syntax-doomdir
  (expand-file-name
   "../"
   (file-name-directory (or load-file-name buffer-file-name)))
  "Racine de la configuration (le DOOMDIR, dossier doom/).")

(defun my/test-syntax-files (regexp)
  "Fichiers sous le DOOMDIR dont le nom correspond à REGEXP."
  (directory-files-recursively my/test-syntax-doomdir regexp))

(defun my/test-syntax-read-all (file)
  "Lit toutes les formes de FILE et renvoie leur nombre. Signale une erreur sinon."
  (with-temp-buffer
    (let ((coding-system-for-read 'utf-8))
      (insert-file-contents file))
    (goto-char (point-min))
    (let ((n 0))
      (condition-case nil
          (while t
            (read (current-buffer))
            (setq n (1+ n)))
        (end-of-file n)))))

(ert-deftest syntax/all-el-files-read-completely ()
  (let ((files (my/test-syntax-files "\\.el\\'")))
    (should files)
    (dolist (file files)
      (should (numberp (my/test-syntax-read-all file))))))

(ert-deftest syntax/all-el-files-end-with-balanced-forms ()
  "Une parenthèse en trop ou manquante fait échouer `read' avec une autre erreur."
  (dolist (file (my/test-syntax-files "\\.el\\'"))
    (should-not
     (condition-case err
         (progn (my/test-syntax-read-all file) nil)
       (error err)))))

(ert-deftest syntax/lisp-files-have-matching-header ()
  "Chaque fichier de lisp/ a une ligne « ;;; NOM.el --- ... » et lexical-binding."
  (dolist (file (directory-files (expand-file-name "lisp" my/test-syntax-doomdir)
                                 t "\\.el\\'"))
    (let ((name (file-name-nondirectory file)))
      (with-temp-buffer
        (insert-file-contents file nil 0 400)
        (goto-char (point-min))
        (should (looking-at (format ";;; %s --- " (regexp-quote name))))
        (should (re-search-forward "lexical-binding: t" (line-end-position) t))))))

(ert-deftest syntax/no-personal-paths-outside-known-files ()
  "Les chemins personnels en dur sont limités aux fichiers déjà connus.
Un nouveau fichier qui en introduit un fait échouer ce test (voir CLAUDE.md)."
  (let* ((root (expand-file-name "../" my/test-syntax-doomdir))
         (known '("batch.el" "my-env.el" "my-navigation.el" "README.md"
                  "CLAUDE.md"                   ; documente la sensibilité
                  "test-syntax.el"))            ; ce fichier cite les marqueurs
         (candidates
          (cl-remove-if
           (lambda (f) (string-match-p "/\\.git/" f))
           (directory-files-recursively root "\\.\\(el\\|sh\\|md\\)\\'")))
         offenders)
    (should candidates)
    (dolist (file candidates)
      (unless (member (file-name-nondirectory file) known)
        (with-temp-buffer
          (insert-file-contents file)
          (goto-char (point-min))
          (when (re-search-forward "OneDrive\\|c:/Users" nil t)
            (push (file-relative-name file root) offenders)))))
    (should-not offenders)))

(provide 'test-syntax)
;;; test-syntax.el ends here
