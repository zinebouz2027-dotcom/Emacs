;;; run-tests.el --- Tests de gtd-audit.el (mode batch) -*- lexical-binding: t; -*-
;; Convention : rule-<ID>-ok.org => aucune erreur ; rule-<ID>-ko.org => erreur RULE-<ID> attendue.
(let* ((here (file-name-directory (or load-file-name buffer-file-name)))
       (fail 0) (pass 0))
  (load (expand-file-name "../gtd-audit.el" here) nil t)
  (setq org-directory here)
  (my-gtd-reload-all-tag)
  (dolist (f (directory-files (expand-file-name "examples" here) t "\\.org\\'"))
    (let* ((name (file-name-base f))
           (_ (string-match "\\`rule-\\(.+\\)-\\(ok\\|ko\\)\\'" name))
           (rule (concat "RULE-" (match-string 1 name)))
           (ko (equal (match-string 2 name) "ko"))
           (errs (with-temp-buffer
                   (insert-file-contents f) (setq buffer-file-name f)
                   (org-mode) (prog1 (my-gtd-audit-collect) (set-buffer-modified-p nil)
                                (setq buffer-file-name nil))))
           (ok (if ko (assoc rule errs) (null errs))))
      (if ok (setq pass (1+ pass))
        (setq fail (1+ fail))
        (princ (format "ÉCHEC %s : %S\n" name errs)))
      (when ok (princ (format "ok    %-28s %s\n" name
                              (if ko (format "-> %s" (nth 3 (assoc rule errs))) ""))))))
  (princ (format "\n%d réussi(s), %d échec(s)\n" pass fail))
  (kill-emacs (if (zerop fail) 0 1)))
