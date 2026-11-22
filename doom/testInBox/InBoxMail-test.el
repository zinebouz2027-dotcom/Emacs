;;; InBoxMail-test.el --- Tests batch pour InBoxMail.el -*- lexical-binding: t; -*-

;; Lancer depuis le répertoire de ce fichier :
;;   emacs -batch -l InBoxMail-test.el
;;
;; Contenu des tests :
;;   TEST 1 : InBoxMail.txt transformé == InBoxMailResult.txt
;;            (sur toutes les lignes du résultat attendu) + section * Output
;;   TEST 2 : suppression des 20 lignes de signature + tags multiples
;;            « :@HJL:@AgnesFRISCH: » (pas de « : » doublés) + mail inconnu
;;            conservé devant le bloc de tags + mail à tag vide effacé
;;   TEST 3 : allTag.csv introuvable → Statut : ERREUR, buffer non modifié
;;   TEST 4 : mode debug → traces dans le buffer *InBoxMail Debug*

(require 'cl-lib)

(let* ((dir (if load-file-name (file-name-directory load-file-name)
              default-directory))
       (el-dir (expand-file-name ".." dir)))
  (add-to-list 'load-path el-dir)
  (require 'InBoxMail)
  (setq my-inbox/allTag-file (expand-file-name "allTag.exemple.csv" el-dir))

  (defun test/fail (msg)
    (message "ECHEC : %s" msg)
    (kill-emacs 1))

  ;; ---------- TEST 1 : InBoxMail.txt -> InBoxMailResult.txt ----------
  (let* ((exp (with-temp-buffer
                (insert-file-contents
                 (expand-file-name "InBoxMailResult.txt" dir))
                (buffer-string)))
         (buf (generate-new-buffer " test1")))
    (with-current-buffer buf
      (insert-file-contents (expand-file-name "InBoxMail.txt" dir))
      (my-inbox/process-mail)
      (let ((res (buffer-string)))
        (with-temp-file (expand-file-name "InBoxMail.resultat-obtenu.txt" dir)
          (insert res))
        (unless (string-prefix-p exp res)
          (test/fail (format "TEST 1 : le résultat diffère de InBoxMailResult.txt.\n=== OBTENU (début) ===\n%s\n=== ATTENDU ===\n%s"
                             (substring res 0 (min (length res) 700))
                             (substring exp 0 (min (length exp) 700)))))
        (dolist (needle '("* Output" "** Résumé" "** Changements"
                          "Statut : OK"
                          "- L.11 :" "- L.12 :" "- L.13 :" "- L.14 :" "- L.15 :"
                          "(DELEGATED : 2, NEXT : 3)"
                          "Mails remplacés par un tag : 2"
                          "Mails effacés (tag vide dans allTag.csv) : 2"
                          "Mails absents de allTag.csv (conservés) : 1"
                          "Lignes supprimées : 0"
                          "@AbdelhalimBENJMILA" ":@HJL:"))
          (unless (string-match-p (regexp-quote needle) res)
            (test/fail (format "TEST 1 : chaîne absente du résultat : %S" needle))))
        (message "TEST 1 (InBoxMail.txt -> InBoxMailResult.txt) : OK")))
    (kill-buffer buf))

  ;; ---------- TEST 2 : suppressions + cas de tags multiples ----------
  (let* ((input "#+title: Test suppression
* InboxMail :@DailyReview:@Mail:
:PROPERTIES:
:ID:       test
:END:

** TODO traiter la demande agnes.frisch@stago.com
C1 - General
Bonjour,
Merci d'avance
Fabien Prestavoine
Directeur Opérationnel R&D Applications Logicielles
125 Avenue Louis Roche
Fabien.prestavoine@stago.com
www.stago.fr
Avant d'imprimer, pensez à l'environnement
Always think customer
De : Jean
Envoyé depuis mon iPhone
À : Fabien
Cc : team
Objet : test
From: external@example.com
Sent: today
Subject: test
Cordialement,
<jean.dupont@exemple.com>
** TODO double heni.jalel@stago.com;agnes.frisch@stago.com
** TODO mix ddd@gmail.com;heni.jalel@stago.com
** TODO sans mail ici
")
         (expected "#+title: Test suppression
* InboxMail :@DailyReview:@Mail:
:PROPERTIES:
:ID:       test
:END:


** DELEGATED traiter la demande :@AgnesFRISCH:
** DELEGATED double :@HJL:@AgnesFRISCH:
** DELEGATED mix ddd@gmail.com :@HJL:
** NEXT sans mail ici
")
         (buf (generate-new-buffer " test2")))
    (with-current-buffer buf
      (insert input)
      (my-inbox/process-mail)
      (let* ((res (buffer-string))
             (idx (string-match "\n\\* Output" res))
             (part (if idx (substring res 0 idx) res)))
        (unless (string= part expected)
          (test/fail (format "TEST 2 : partie transformée inattendue.\n=== OBTENU ===\n%S\n=== ATTENDU ===\n%S"
                             part expected)))
        (unless (string-match-p "Lignes supprimées : 20" res)
          (test/fail "TEST 2 : nombre de lignes supprimées incorrect"))
        (unless (string-match-p
                 "Ligne supprimée (motif « \\^Envoyé ») : « Envoyé depuis mon iPhone »" res)
          (test/fail "TEST 2 : détail de suppression manquant"))
        (message "TEST 2 (suppressions + tags multiples) : OK")))
    (kill-buffer buf))

  ;; ---------- TEST 3 : allTag.csv introuvable -> ERREUR claire ----------
  (let ((buf (generate-new-buffer " test3")))
    (let ((my-inbox/allTag-file "/nulle-part/allTag.csv"))
      (with-current-buffer buf
        (insert "** TODO test fabien.prestavoine@stago.com\n")
        (my-inbox/process-mail)
        (let ((res (buffer-string)))
          (unless (string-match-p "Statut : ERREUR" res)
            (test/fail "TEST 3 : statut ERREUR attendu"))
          (unless (string-match-p "allTag.csv introuvable" res)
            (test/fail "TEST 3 : message d'erreur attendu dans * Output"))
          ;; la ligne TODO doit être intacte (aucune transformation)
          (unless (string-match-p
                   "^\\*\\* TODO test fabien\\.prestavoine@stago\\.com$" res)
            (test/fail "TEST 3 : le buffer a été modifié malgré l'erreur"))
          (message "TEST 3 (erreur CSV introuvable) : OK"))))
    (kill-buffer buf))

  ;; ---------- TEST 4 : mode debug ----------
  (let ((buf (generate-new-buffer " test4")))
    (with-current-buffer buf
      (insert-file-contents (expand-file-name "InBoxMail.txt" dir))
      (let ((my-inbox/debug t))
        (my-inbox/process-mail)))
    (let ((dbg (with-current-buffer
                   (get-buffer my-inbox--debug-buffer-name)
                 (buffer-string))))
      (dolist (needle '("=== InBoxMail — debug" "CSV chargé"
                        "Pré-scan : 5 ligne(s)" "L11 avant" "L11 après"
                        "tag VIDE" "Terminé en"))
        (unless (string-match-p (regexp-quote needle) dbg)
          (test/fail (format "TEST 4 : trace de debug absente : %S" needle))))
      (message "TEST 4 (mode debug) : OK")))

  (message "TOUS LES TESTS SONT PASSES"))
