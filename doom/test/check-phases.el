;;; check-phases.el --- Vérifie le placement des réglages entre les deux phases -*- lexical-binding: t; -*-

;;; Commentary:
;; Appelé par test/run-equivalence.sh (emacs --batch). Ne démarre PAS Doom :
;; il lit seulement les formes Lisp de config.el et des fichiers lisp/*.el.
;;
;; Contrôles :
;;   1. chaque (load! "lisp/…") de config.el pointe vers un fichier existant ;
;;   2. chacun de ces fichiers se lit sans erreur de syntaxe ;
;;   3. les variables de `my/check-phase2-vars' ne sont affectées qu'en phase 2
;;      (après (require 'org-drill)), là où elles écrasent les valeurs de Doom ;
;;   4. chacune de ces variables est bien affectée au moins une fois en phase 2.
;;
;; Variable d'environnement attendue : DOOMDIR (racine de la configuration).

;;; Code:

(require 'cl-lib)

(defconst my/check-phase2-vars
  '(org-capture-templates
    org-default-notes-file
    org-roam-node-display-template)
  "Variables que Doom définit lui-même et que config.el doit écraser en phase 2.")

(defvar my/check-errors nil
  "Liste des anomalies relevées, dans l'ordre inverse de découverte.")

(defun my/check-fail (fmt &rest args)
  "Enregistre une anomalie formatée avec FMT et ARGS."
  (push (apply #'format fmt args) my/check-errors))

(defun my/check-read-forms (file)
  "Retourne la liste des formes Lisp de FILE, ou nil si la lecture échoue."
  (let ((coding-system-for-read 'utf-8)
        forms)
    (with-temp-buffer
      (insert-file-contents file)
      (goto-char (point-min))
      (condition-case err
          (while t
            (push (read (current-buffer)) forms))
        (end-of-file nil)
        (error (my/check-fail "%s : lecture impossible (%S)" file err)
               (setq forms nil))))
    (nreverse forms)))

(defun my/check-walk (x fn)
  "Appelle FN sur chaque sous-liste de X (X peut être une liste imparfaite)."
  (when (consp x)
    (funcall fn x)
    (let ((tail x))
      (while (consp tail)
        (my/check-walk (car tail) fn)
        (setq tail (cdr tail))))))

(defun my/check-assigned-vars (forms)
  "Liste des symboles affectés par `setq' ou `setq-default' dans FORMS."
  (let (vars)
    (dolist (form forms)
      (my/check-walk
       form
       (lambda (x)
         (when (memq (car x) '(setq setq-default))
           (let ((tail (cdr x)))
             (while (consp tail)
               (when (symbolp (car tail))
                 (push (car tail) vars))
               (setq tail (cddr tail))))))))
    vars))

(defun my/check-run (root)
  "Exécute tous les contrôles pour la configuration située dans ROOT."
  (let* ((config (expand-file-name "config.el" root))
         (cfg-forms (my/check-read-forms config))
         (split (cl-position '(require 'org-drill) cfg-forms :test #'equal))
         (phase1 nil) (phase2 nil))

    (unless split
      (my/check-fail "%s : (require 'org-drill) introuvable, phases indéterminées"
                     config))

    ;; Répartition des (load! "lisp/…") selon la phase
    (cl-loop for form in cfg-forms
             for index from 0
             when (and (consp form) (eq (car form) 'load!) (stringp (cadr form)))
             do (let ((target (cons (cadr form) (expand-file-name
                                                  (concat (cadr form) ".el") root))))
                  (if (and split (< index split))
                      (push target phase1)
                    (push target phase2))))
    (setq phase1 (nreverse phase1)
          phase2 (nreverse phase2))

    ;; Contrôles 1 et 2 : existence et lecture
    (let ((forms-by-file nil))
      (dolist (entry (append phase1 phase2))
        (let ((file (cdr entry)))
          (if (not (file-readable-p file))
              (my/check-fail "%s : fichier introuvable" file)
            (push (cons entry (my/check-read-forms file)) forms-by-file))))

      ;; Contrôle 3 : aucune variable « phase 2 » affectée en phase 1
      (dolist (entry phase1)
        (let ((forms (cdr (assoc entry forms-by-file))))
          (dolist (var (my/check-assigned-vars forms))
            (when (memq var my/check-phase2-vars)
              (my/check-fail
               "%s règle %s en phase 1 : elle serait écrasée par config.el (phase 2)"
               (car entry) var)))))

      ;; Contrôle 4 : chaque variable « phase 2 » est affectée en phase 2
      (let ((phase2-assigned
             (cl-loop for entry in phase2
                      append (my/check-assigned-vars
                              (cdr (assoc entry forms-by-file))))))
        (dolist (var my/check-phase2-vars)
          (unless (memq var phase2-assigned)
            (my/check-fail "%s n'est affectée nulle part en phase 2" var)))))

    (list :phase1 (length phase1) :phase2 (length phase2))))

(let* ((root (getenv "DOOMDIR"))
       (result nil))
  (if (not root)
      (progn (message "DOOMDIR n'est pas défini") (kill-emacs 2))
    (setq result (my/check-run (file-name-as-directory root)))
    (if my/check-errors
        (progn
          (dolist (msg (reverse my/check-errors))
            (message "ERREUR : %s" msg))
          (message "%d anomalie(s) de phase" (length my/check-errors))
          (kill-emacs 1))
      (message "OK : phase 1 = %d fichier(s), phase 2 = %d fichier(s), placement des réglages conforme"
               (plist-get result :phase1)
               (plist-get result :phase2))
      (kill-emacs 0))))

;;; check-phases.el ends here
