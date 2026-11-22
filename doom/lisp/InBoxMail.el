;;; InBoxMail.el --- Traitement du buffer Inbox : TODO → NEXT/DELEGATED via allTag.csv -*- lexical-binding: t; -*-

;;; Commentary:

;; =====================================================================
;;  Traitement du buffer courant (fichier org de type « Inbox »)
;; =====================================================================
;;
;; Installation dans Doom Emacs :
;;   1. copier ce fichier dans votre répertoire de configuration doom
;;      (ex. ~/.config/doom/ ou ~/.doom.d/) ;
;;   2. ajouter dans config.el :  (load! "InBoxMail.el") ;
;;   3. si nécessaire, régler le chemin du CSV :
;;      (setq my-inbox/allTag-file "~/config/doom/allTag.csv")
;;      (quelques emplacements de repli sont essayés automatiquement).
;;
;; Commandes :
;;   M-x my-inbox/process-mail   Traite le buffer courant.
;;   M-x my-inbox/toggle-debug   Active/désactive le mode debug (traces).
;;
;; ---------------------------------------------------------------------
;; 1) Lignes « ** TODO ... » : les mails placés en fin de ligne (séparés
;;    par « ; » ou par des espaces) sont remplacés suivant allTag.csv
;;    (pattern « Tag;Mail;Type; ») :
;;      - tag NON vide    → TODO devient DELEGATED et chaque mail trouvé
;;        est remplacé par son tag, chaque tag étant encadré par « : » ;
;;        les « : » ne sont jamais doublés. Exemple :
;;            ** DELEGATED titre :@HJL:@AgnesFRISCH:
;;      - tag VIDE        → le mail est effacé ;
;;      - mail absent du CSV → le mail est conservé tel quel ;
;;      - si aucun tag n'est résolu sur la ligne → TODO devient NEXT.
;;    Exemples (cf. InBoxMail.txt → InBoxMailResult.txt) :
;;      ** TODO titre fabien.prestavoine@stago.com         (tag vide)
;;      → ** NEXT titre
;;      ** TODO titre abdelhalim.benjmila@stago.com
;;      → ** DELEGATED titre :@AbdelhalimBENJMILA:
;;      ** TODO titre heni.jalel@stago.com;fabien.prestavoine@stago.com
;;      → ** DELEGATED titre :@HJL:
;;
;; 2) Les lignes correspondant aux motifs de `my-inbox/delete-patterns'
;;    sont supprimées : un motif SANS « ^ » supprime les lignes qui
;;    CONTIENNENT le motif, un motif AVEC « ^ » supprime les lignes qui
;;    COMMENCENT par le motif. La correspondance est sensible à la casse
;;    (indispensable : sinon le motif « Fabien\.prestavoine@stago\.com »
;;    effacerait les lignes « ** TODO ... fabien.prestavoine@stago.com »
;;    au lieu de les transformer).
;;
;; 3) Une section « * Output » est (ré)écrite en fin de buffer avec :
;;      - ** Résumé      : statut clair (OK / ERREUR) + compteurs ;
;;      - ** Changements : la liste de tous les changements.
;;    Une section « * Output » déjà présente (run précédent) est remplacée.
;;
;; ---------------------------------------------------------------------
;; MODE DEBUG — comment le lancer :
;;   - à la volée :  M-x my-inbox/toggle-debug RET
;;     (relancer la même commande pour désactiver),
;;     ou ponctuellement :  M-: (setq my-inbox/debug t) RET
;;   - en dur :  (setq my-inbox/debug t)  dans config.el, ou
;;     M-x customize-variable RET my-inbox/debug
;;   puis lancez M-x my-inbox/process-mail : toutes les traces vont dans
;;   le buffer « *InBoxMail Debug* » (ouvert automatiquement) et dans
;;   *Messages* (visible avec C-h e  ou  M-x view-echo-area-messages).
;;
;; Personnalisation :
;;   my-inbox/allTag-file              chemin du CSV
;;   my-inbox/delete-patterns          motifs des lignes à supprimer
;;   my-inbox/blank-line-before-todos  insère une ligne vide devant la
;;                                     première ligne « ** TODO »
;;                                     transformée (t par défaut, reproduit
;;                                     exactement InBoxMailResult.txt ;
;;                                     mettre à nil pour ne rien insérer)

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defgroup my-inbox nil
  "Traitement du buffer Inbox mail (TODO → NEXT / DELEGATED via allTag.csv)."
  :group 'org)

(defcustom my-inbox/allTag-file "~/.config/doom/allTag.csv"
  "Chemin du fichier de correspondance « Tag;Mail;Type; ».
Si ce fichier n'existe pas, quelques emplacements de repli sont
essayés (voir `my-inbox--allTag-fallback-paths')."
  :type 'file
  :group 'my-inbox)

(defconst my-inbox--allTag-fallback-paths
  '("~/.config/doom/allTag.csv"
    "~/.doom.d/config/doom/allTag.csv"
    "~/.doom.d/allTag.csv"
    "~/config/doom/allTag.csv"
    "./config/doom/allTag.csv")
  "Emplacements de repli essayés quand `my-inbox/allTag-file' n'existe pas.")

(defcustom my-inbox/debug nil
  "Mode debug : quand non-nil, les traces vont dans le buffer
« *InBoxMail Debug* » et dans *Messages*.
Activez-le avec M-x my-inbox/toggle-debug."
  :type 'boolean
  :group 'my-inbox)

(defcustom my-inbox/blank-line-before-todos t
  "Quand non-nil, une ligne vide est insérée devant la première
ligne « ** TODO » transformée (comportement calé sur le fichier
InBoxMailResult.txt ; mettre à nil pour ne rien insérer)."
  :type 'boolean
  :group 'my-inbox)

(defcustom my-inbox/delete-patterns
  (list
   "C1 - General"
   "Bonjour"
   "Merci"
   "Fabien Prestavoine"
   "Directeur Opérationnel R&D Applications Logicielles"
   "125 Avenue Louis Roche"
   "Fabien\\.prestavoine@stago\\.com"
   "www\\.stago\\.fr"
   "^Avant d'imprimer"
   "^Always think "
   "^De"
   "^Envoyé"
   "^À"
   "^Cc"
   "^Objet"
   "^From"
   "^Sent"
   "^Subject"
   "^Cordialement"
   "^<.*@.*>")
  "Motifs (regexp) des lignes à supprimer dans le buffer.
Un motif SANS « ^ » supprime les lignes qui CONTIENNENT le motif ;
un motif AVEC « ^ » supprime les lignes qui COMMENCENT par le motif.
La correspondance est sensible à la casse."
  :type '(repeat string)
  :group 'my-inbox)

(defconst my-inbox--debug-buffer-name "*InBoxMail Debug*"
  "Nom du buffer recevant les traces de debug.")

(defconst my-inbox--output-heading "* Output"
  "Entête de la section de bilan écrite en fin de buffer.")

(defconst my-inbox--email-re
  "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]\\{2,\\}"
  "Regexp d'une adresse mail.")

(defconst my-inbox--todo-line-re
  (concat
   "^\\*\\* TODO "
   "\\(?:\\([^ \t\n].*?\\)[ \t]+\\)??"
   "\\(" my-inbox--email-re
   "\\(?:[ \t]*;[ \t]*" my-inbox--email-re
   "\\|[ \t]+" my-inbox--email-re "\\)*"
   "\\)"
   "[; \t]*$")
  "Regexp d'une ligne « ** TODO … mail(s) ».
Groupe 1 : titre (optionnel) ; groupe 2 : mails de fin séparés par
« ; » ou par des espaces, suivis éventuellement de « ; »/espaces.")

;;; --- Mode debug -------------------------------------------------------

(defun my-inbox--debug-log (format-string &rest args)
  "Trace de débogage, écrite seulement si `my-inbox/debug' est non-nil."
  (when my-inbox/debug
    (let ((msg (apply #'format format-string args)))
      (with-current-buffer (get-buffer-create my-inbox--debug-buffer-name)
        (goto-char (point-max))
        (insert (format-time-string "[%H:%M:%S] ") msg "\n"))
      (message "InBoxMail | %s" msg))))

(defun my-inbox/toggle-debug ()
  "Active ou désactive le mode debug de InBoxMail.
Quand il est actif, les traces de M-x my-inbox/process-mail vont dans
le buffer « *InBoxMail Debug* » (ouvert automatiquement) et dans *Messages*."
  (interactive)
  (setq my-inbox/debug (not my-inbox/debug))
  (if my-inbox/debug
      (progn
        (with-current-buffer (get-buffer-create my-inbox--debug-buffer-name)
          (goto-char (point-max))
          (insert (format-time-string "\n[%H:%M:%S] === Mode debug ACTIVÉ ===\n")))
        (unless noninteractive
          (display-buffer my-inbox--debug-buffer-name))
        (message "InBoxMail : mode debug ACTIVÉ (traces dans %s et *Messages*)"
                 my-inbox--debug-buffer-name))
    (message "InBoxMail : mode debug désactivé")))

;;; --- allTag.csv -------------------------------------------------------

(defun my-inbox--resolve-allTag-file ()
  "Retourne le chemin existant de allTag.csv, ou nil si introuvable."
  (cl-find-if (lambda (f) (file-exists-p (expand-file-name f)))
              (cons my-inbox/allTag-file my-inbox--allTag-fallback-paths)))

(defun my-inbox--load-allTag (path)
  "Charge le CSV PATH (pattern « Tag;Mail;Type; »).
Retourne (HASH . PLIST) où HASH associe chaque mail (en minuscules) à
son tag (une chaîne vide si le tag est vide) et PLIST contient :count
et :warnings."
  (with-temp-buffer
    (insert-file-contents path)
    (goto-char (point-min))
    (when (eq (char-after) #xFEFF)          ; BOM UTF-8 éventuel
      (delete-char 1))
    (let ((ht (make-hash-table :test #'equal))
          (warnings '())
          (lno 0)
          (n 0)
          (dups 0))
      (while (not (eobp))
        (cl-incf lno)
        (let* ((line (string-trim
                      (buffer-substring (line-beginning-position)
                                        (line-end-position))))
               (fields (split-string line ";"))
               (mail (and (>= (length fields) 2)
                          (downcase (string-trim (nth 1 fields)))))
               (tag (and (>= (length fields) 2)
                         (string-trim (nth 0 fields)))))
          (cond
           ((null mail)
            (push (format "ligne %d ignorée (moins de 2 champs séparés par « ; ») : %S"
                          lno line)
                  warnings))
           ((not (string-match-p "@" mail))
            ;; ligne d'en-tête « Tag;Mail;Type; » ou ligne non exploitable
            (unless (string= mail "mail")
              (push (format "ligne %d ignorée (2e champ sans « @ ») : %S" lno line)
                    warnings)))
           (t
            (when (gethash mail ht)
              (cl-incf dups)
              (my-inbox--debug-log
               "CSV ligne %d : mail déjà présent, la nouvelle entrée remplace l'ancienne : %s"
               lno mail))
            (puthash mail tag ht)
            (cl-incf n)
            (my-inbox--debug-log "CSV ligne %d : %s → tag=%S" lno mail tag))))
        (forward-line 1))
      (my-inbox--debug-log
       "CSV chargé : %s — %d entrée(s) valide(s), %d doublon(s), %d avertissement(s)"
       path n dups (length warnings))
      (cons ht (list :count n :warnings (nreverse warnings))))))

;;; --- Transformation des lignes « ** TODO » ----------------------------

(defun my-inbox--tag-block (tags)
  "Retourne les TAGS encadrés par « : », sans jamais doubler les « : ».
Exemple : (@HJL @AgnesFRISCH) → \":@HJL:@AgnesFRISCH:\"."
  (concat ":" (mapconcat #'identity tags ":") ":"))

(defun my-inbox--transform-todo-line (line hash)
  "Construit la nouvelle version de la ligne LINE « ** TODO … ».
HASH est la table mail→tag issue de allTag.csv.
Retourne un plist (:new-line :keyword :resolved :erased :kept :mails)
ou nil si LINE n'est pas une ligne « ** TODO »."
  (when (string-prefix-p "** TODO " line)
    (let* ((rest (string-trim-right (substring line (length "** TODO "))))
           (m (string-match my-inbox--todo-line-re line))
           (title (cond (m (match-string 1 line))   ; nil si sans titre
                        (t rest)))
           (mails-str (when m (match-string 2 line)))
           (mails (when mails-str
                    (cl-remove-if #'string-empty-p
                                  (mapcar #'string-trim
                                          (split-string mails-str
                                                        "[ \t]*;[ \t]*\\|[ \t]+" t)))))
           (resolved '()) (erased '()) (kept '()) (tags '()))
      (dolist (mail mails)
        (let ((found (gethash (downcase mail) hash :absent)))
          (cond
           ((eq found :absent)
            (push mail kept)
            (my-inbox--debug-log
             "   mail %s : ABSENT de allTag.csv → mail conservé" mail))
           ((string-empty-p found)
            (push mail erased)
            (my-inbox--debug-log "   mail %s : tag VIDE → mail effacé" mail))
           (t
            (push (cons mail found) resolved)
            (unless (member found tags) (push found tags))
            (my-inbox--debug-log "   mail %s : tag %S" mail found)))))
      (setq resolved (nreverse resolved)
            erased (nreverse erased)
            kept (nreverse kept)
            tags (nreverse tags))
      (let* ((keyword (if tags "DELEGATED" "NEXT"))
             (tag-block (and tags (my-inbox--tag-block tags)))
             (kept-str (and kept (mapconcat #'identity kept ";")))
             (tail (cond ((and kept-str tag-block) (concat kept-str " " tag-block))
                         (kept-str kept-str)
                         (tag-block tag-block)))
             (body (cond ((and tail (> (length title) 0))
                          (concat title " " tail))
                         (tail tail)
                         ((> (length title) 0) title)))
             (new-line (if body (concat "** " keyword " " body)
                         (concat "** " keyword))))
        (list :new-line new-line :keyword keyword
              :resolved resolved :erased erased :kept kept :mails mails)))))

;;; --- Section « * Output » ---------------------------------------------

(defun my-inbox--trunc (s &optional max)
  "Tronque S à MAX caractères (120 par défaut), avec « … »."
  (let ((max (or max 120)))
    (if (> (length s) max)
        (concat (substring s 0 max) "…")
      s)))

(defun my-inbox--remove-old-output ()
  "Supprime la section « * Output » d'un run précédent du buffer courant."
  (save-excursion
    (goto-char (point-min))
    (when (re-search-forward "^\\* Output[ \t]*\r?$" nil t)
      (let ((beg (match-beginning 0))
            (end (point-max)))
        (save-excursion
          (goto-char (match-end 0))
          (when (re-search-forward "^\\* " nil t)
            (setq end (match-beginning 0))))
        (goto-char beg)
        (skip-chars-backward "\n\r")
        (setq beg (point))
        (unless (= beg end)
          (delete-region beg end)
          (my-inbox--debug-log
           "Ancienne section « * Output » supprimée (%d caractères)" (- end beg)))))))

(defun my-inbox--write-output (error-msg warnings csv-path csv-count
                                          todo-changes deleted-lines buf-desc)
  "Écrit la section « * Output » en fin de buffer courant."
  (goto-char (point-max))
  ;; supprime les éventuelles lignes vides finales, puis ajoute
  ;; exactement une ligne vide avant l'entête « * Output »
  (let ((pos (save-excursion (skip-chars-backward "\n\r" (point-min)) (point))))
    (when (< pos (point-max))
      (delete-region pos (point-max))))
  (unless (bobp)
    (insert "\n\n"))
  (insert my-inbox--output-heading "\n")
  (insert "** Résumé\n")
  (let* ((n-todo (length todo-changes))
         (n-del (length deleted-lines))
         (n-deleg (cl-loop for ch in todo-changes
                           count (string= (plist-get (plist-get ch :info) :keyword)
                                          "DELEGATED")))
         (n-next (- n-todo n-deleg))
         (n-tags (cl-loop for ch in todo-changes
                          sum (length (plist-get (plist-get ch :info) :resolved))))
         (n-erased (cl-loop for ch in todo-changes
                            sum (length (plist-get (plist-get ch :info) :erased))))
         (n-kept (cl-loop for ch in todo-changes
                          sum (length (plist-get (plist-get ch :info) :kept))))
         (n-warn (length warnings)))
    (if error-msg
        (progn
          (insert "Statut : ERREUR — traitement interrompu ; aucune transformation n'a été appliquée au buffer (seule la présente section « * Output » a été régénérée).\n")
          (insert (format "- Erreur : %s\n" error-msg))
          (dolist (w warnings)
            (insert (format "- Avertissement : %s\n" w))))
      (insert (if (> n-warn 0)
                  (format "Statut : OK — traitement terminé (%d avertissement(s), 0 erreur).\n" n-warn)
                "Statut : OK — traitement terminé sans erreur.\n"))
      (when buf-desc
        (insert (format "- Buffer : %s\n" buf-desc)))
      (when csv-path
        (insert (format "- Fichier de correspondance : %s (%d entrée(s) valide(s))\n"
                        csv-path csv-count)))
      (insert (format "- Lignes « ** TODO » transformées : %d (DELEGATED : %d, NEXT : %d)\n"
                      n-todo n-deleg n-next))
      (insert (format "- Mails remplacés par un tag : %d\n" n-tags))
      (insert (format "- Mails effacés (tag vide dans allTag.csv) : %d\n" n-erased))
      (insert (format "- Mails absents de allTag.csv (conservés) : %d\n" n-kept))
      (insert (format "- Lignes supprimées : %d\n" n-del))
      (insert (format "- Avertissements : %d\n" n-warn))
      (insert "- Erreurs : 0\n")
      (dolist (w warnings)
        (insert (format "- Avertissement : %s\n" w))))
    (insert "\n** Changements\n")
    (if (and (not error-msg) (= n-todo 0) (= n-del 0))
        (insert "- Aucun changement.\n")
      (when error-msg
        (insert "- Aucun changement (traitement interrompu avant toute modification).\n"))
      (dolist (ch todo-changes)
        (let* ((info (plist-get ch :info))
               (details '()))
          (dolist (r (plist-get info :resolved))
            (push (format "%s → :%s:" (car r) (cdr r)) details))
          (dolist (e (plist-get info :erased))
            (push (format "tag vide pour %s → mail effacé" e) details))
          (dolist (k (plist-get info :kept))
            (push (format "%s absent de allTag.csv → mail conservé" k) details))
          (when (and (null (plist-get info :resolved))
                     (null (plist-get info :erased))
                     (null (plist-get info :kept)))
            (push "aucun mail en fin de ligne" details))
          (insert (format "- L.%d : « %s » → « %s » [%s]\n"
                          (plist-get ch :lno)
                          (my-inbox--trunc (plist-get ch :old))
                          (my-inbox--trunc (plist-get ch :new))
                          (mapconcat #'identity (nreverse details) " ; ")))))
      (dolist (d deleted-lines)
        (insert (format "- Ligne supprimée (motif « %s ») : « %s »\n"
                        (nth 1 d) (my-inbox--trunc (nth 2 d) 80)))))))

;;; --- Commande principale ----------------------------------------------

;;;###autoload
(defun my-inbox/process-mail ()
  "Traite le buffer courant (fichier org de type Inbox).
1. Transforme les lignes « ** TODO … » suivant les mails de fin de
   ligne et allTag.csv : TODO → DELEGATED avec les tags encadrés par
   « : » (sans jamais doubler les « : »), ou TODO → NEXT ; les mails à
   tag vide sont effacés, les mails inconnus sont conservés.
2. Supprime les lignes correspondant à `my-inbox/delete-patterns'.
3. Écrit une section « * Output » en fin de buffer (statut OK/ERREUR et
   liste de tous les changements).
Traces de débogage : M-x my-inbox/toggle-debug."
  (interactive)
  (let ((case-fold-search nil)            ; correspondance sensible à la casse
        (t0 (float-time))
        (buf-desc (or buffer-file-name (buffer-name)))
        (todo-changes '())
        (deleted-lines '())
        (csv-path nil)
        (csv-count 0)
        (csv-hash nil)
        (warnings '())
        (error-msg nil))
    (when my-inbox/debug
      (with-current-buffer (get-buffer-create my-inbox--debug-buffer-name)
        (erase-buffer)
        (insert (format-time-string "=== InBoxMail — debug — %Y-%m-%d %H:%M:%S ===\n")
                (format "Buffer : %S\n" buf-desc)
                (format "my-inbox/allTag-file : %S\n" my-inbox/allTag-file)
                (format "my-inbox/blank-line-before-todos : %S\n"
                        my-inbox/blank-line-before-todos)))
      (unless noninteractive
        (display-buffer my-inbox--debug-buffer-name)))
    (my-inbox--debug-log
     "=== Démarrage sur le buffer courant (%d caractères) ===" (buffer-size))
    (condition-case err
        (progn
          ;; 1) retire l'éventuelle section « * Output » d'un run précédent
          (my-inbox--remove-old-output)
          ;; 2) charge allTag.csv
          (let ((path (my-inbox--resolve-allTag-file)))
            (unless path
              (error "fichier allTag.csv introuvable — my-inbox/allTag-file = %S ; emplacements de repli essayés : %s ; personnalisez my-inbox/allTag-file"
                     my-inbox/allTag-file
                     (mapconcat (lambda (f) (format "%S" f))
                                my-inbox--allTag-fallback-paths ", ")))
            (setq path (expand-file-name path))
            (my-inbox--debug-log "Chargement de allTag.csv : %s" path)
            (let ((loaded (my-inbox--load-allTag path)))
              (setq csv-hash (car loaded)
                    csv-count (plist-get (cdr loaded) :count)
                    warnings (plist-get (cdr loaded) :warnings))))
          ;; 3) pré-scan des lignes « ** TODO » (numéros de lignes d'origine)
          (let ((entries '()))
            (save-excursion
              (goto-char (point-min))
              (while (re-search-forward "^\\*\\* TODO .*$" nil t)
                (push (list (line-beginning-position)
                            (line-end-position)
                            (buffer-substring-no-properties
                             (line-beginning-position) (line-end-position))
                            (line-number-at-pos (line-beginning-position)))
                      entries)))
            (setq entries (nreverse entries))
            (my-inbox--debug-log
             "Pré-scan : %d ligne(s) « ** TODO » trouvée(s)" (length entries))
            ;; 4) transformations, du bas vers le haut (positions stables)
            (let ((n-left (length entries)))
              (dolist (entry (reverse entries))
                (cl-decf n-left)
                (let* ((lbol (nth 0 entry))
                       (leol (nth 1 entry))
                       (line (nth 2 entry))
                       (lno (nth 3 entry))
                       (info (my-inbox--transform-todo-line line csv-hash)))
                  (when info
                    (my-inbox--debug-log "L%d avant : %S" lno line)
                    (let ((new-line (plist-get info :new-line)))
                      (when (and (= n-left 0)      ; première ligne du fichier
                                 my-inbox/blank-line-before-todos)
                        (setq new-line (concat "\n" new-line)))
                      (save-excursion
                        (goto-char lbol)
                        (delete-region lbol leol)
                        (insert new-line))
                      (my-inbox--debug-log "L%d après : %S"
                                           lno (plist-get info :new-line))
                      (push (list :lno lno :old line
                                  :new (plist-get info :new-line) :info info)
                            todo-changes))))))
            ;; fin du « let » du pré-scan : les pushes (traitement du bas
            ;; vers le haut) donnent déjà l'ordre croissant des lignes
            )
          ;; 5) suppression des lignes suivant les motifs
          (dolist (pattern my-inbox/delete-patterns)
            (save-excursion
              (goto-char (point-min))
              (let ((n-pat 0))
                (while (re-search-forward pattern nil t)
                  (let ((beg (match-beginning 0))
                        (end (match-end 0)))
                    (if (= beg end)
                        (forward-char 1)       ; motif vide : évite une boucle infinie
                      (let* ((lbol (save-excursion (goto-char beg)
                                                   (line-beginning-position)))
                             (leol (save-excursion (goto-char beg)
                                                   (line-end-position)))
                             (lno (line-number-at-pos lbol))
                             (text (buffer-substring-no-properties lbol leol)))
                        (my-inbox--debug-log
                         "Suppression L%d (motif %S) : %S" lno pattern text)
                        (push (list lno pattern text) deleted-lines)
                        (cl-incf n-pat)
                        (delete-region lbol (if (< leol (point-max)) (1+ leol) leol))
                        (goto-char lbol)))))
                (my-inbox--debug-log
                 "Motif %S : %d ligne(s) supprimée(s)" pattern n-pat))))
          (setq deleted-lines (nreverse deleted-lines)))
      (error
       (setq error-msg (error-message-string err))
       (my-inbox--debug-log "ERREUR : %s" error-msg)))
    ;; 6) section « * Output » (statut + liste de tous les changements)
    (my-inbox--write-output error-msg warnings csv-path csv-count
                            todo-changes deleted-lines buf-desc)
    (my-inbox--debug-log
     "Terminé en %.3f s — %d TODO transformé(s), %d ligne(s) supprimée(s)%s"
     (- (float-time) t0)
     (length todo-changes) (length deleted-lines)
     (if error-msg " — AVEC ERREUR" ""))
    (if error-msg
        (message "InBoxMail : ERREUR — %s (voir la section * Output)" error-msg)
      (message "InBoxMail : OK — %d ligne(s) « ** TODO » transformée(s), %d ligne(s) supprimée(s) — détails dans * Output"
               (length todo-changes) (length deleted-lines)))))

(provide 'InBoxMail)

;;; InBoxMail.el ends here
