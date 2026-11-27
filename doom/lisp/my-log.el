;;; my-log.el --- Journal de démarrage -*- lexical-binding: t; -*-

;;; Commentary:
;; Écrit des traces horodatées dans un fichier, ce qui permet de diagnostiquer
;; le démarrage même quand aucune console n'est disponible (Windows).
;; Fichier : $TEMP/init.log, ou ~/init.log si TEMP n'est pas défini.

;;; Code:

(defconst my/init-log-file
  (expand-file-name "init.log" (or (getenv "TEMP") "~")))

(defun mylog (fmt &rest args)
  "Log robuste vers un fichier (fonctionne même sans console)."
  (let ((msg (apply #'format (concat (format-time-string "%F %T") " [INIT] " fmt "\n") args)))
    (with-temp-buffer
      (insert msg)
      (write-region (point-min) (point-max) my/init-log-file 'append 'silent))))

(mylog "Démarrage Emacs, pid=%s, system=%s" (emacs-pid) system-type)

;;; my-log.el ends here
