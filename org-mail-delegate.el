;;; org-mail-delegate.el --- Traite les mails des lignes TODO d'un buffer org -*- lexical-binding: t; coding: utf-8; -*-

;; Auteur  : Z.ai (demande : transformation TODO -> DELEGATED/NEXT via allTag.csv)
;; Version : 1.0
;; Usage   : M-x my/org-mail-process   (voir Commentary ci-dessous)

;;; Commentary:

;; BUT - manipule le buffer courant (fichier org-mode type « Inbox ») :
;;
;;   1) Chaque ligne commençant par « ** TODO » est transformée d'après
;;      le ou les mail(s) écrit(s) EN FIN de ligne (séparés par « ; ») :
;;        - mail trouvé dans allTag.csv avec un Tag NON vide :
;;            TODO -> DELEGATED ; le(s) mail(s) connu(s) devient(venant)
;;            « :Tag1:Tag2: » (chaque Tag encadré par « : », les « : »
;;            ne sont jamais doublés) ;
;;        - mail trouvé dans allTag.csv avec un Tag VIDE :
;;            TODO -> NEXT, le mail est effacé ;
;;        - mail inconnu du csv :
;;            TODO -> NEXT, le mail est conservé (règle déduite de
;;            « ddd@gmail.com » dans InBoxMailResult.txt) ;
;;        - aucun mail : TODO -> NEXT, ligne sinon inchangée.
;;
;;   2) Toute ligne correspondant à l'un des motifs de
;;      `my/org-mail-delete-patterns' est effacée (nettoyage des
;;      signatures et en-têtes de mails).  Les suppressions sont
;;      faites AVANT les transformations TODO.  Par sécurité, les
;;      titres org (« * ... ») et les lignes org (« #+... ») ne sont
;;      jamais effacés (voir `my/org-mail-delete-keep-headings').
;;
;;   3) Une section « * Output » est écrite en fin de fichier :
;;        ** Résumé      : Statut OK ou ERREUR + compteurs ;
;;        ** Erreurs     : détails (uniquement si erreur) ;
;;        ** Changements : la liste complète des transformations.
;;      Le buffer n'est PAS sauvegardé automatiquement (C-x C-s).
;;      Relancer la commande remplace l'ancienne section « * Output ».
;;
;; allTag.csv (format « Tag;Mail;Type; », ex. « @AgnesFRISCH;agnes.frisch@stago.com;personne; »)
;;   Cherché dans cet ordre :
;;     1. `my/org-mail-tags-file' si non nil ;
;;     2. ~/.config/doom/allTag.csv ;
;;     3. ./config/doom/allTag.csv (relatif au buffer traité).
;;   Première ligne d'en-tête détectée et ignorée ; champs quotés
;;   « "..." » acceptés ; ligne « ;mail@x;type; » = Tag vide -> le mail
;;   sera effacé ; doublons : la première entrée gagne.
;;
;; MODE DEBUG (comment le lancer) :
;;   - Ponctuel  : C-u M-x my/org-mail-process
;;     (préfixe universel -> traces pour ce seul lancement) ;
;;   - Permanent : M-x my/org-mail-toggle-debug
;;     (ou (setq my/org-mail-debug t) dans config.el) ;
;;   - Voir les traces : buffer « *org-mail-debug* » via
;;     M-x my/org-mail-show-debug (elles vont aussi dans *Messages*) ;
;;   - Vider les traces : M-x my/org-mail-clear-debug.
;;
;; INSTALLATION dans doom :
;;   cp org-mail-delegate.el ~/.config/doom/elisp/
;;   puis dans ~/.config/doom/config.el :
;;     (load! "elisp/org-mail-delegate.el")
;;   et éventuellement :
;;     (setq my/org-mail-tags-file "~/.config/doom/allTag.csv")
;;     (map! :leader "m d" #'my/org-mail-process)

;;; Code:

(require 'subr-x)

(defgroup my/org-mail nil
  "Traitement des mails TODO (allTag.csv) dans un buffer org."
  :group 'org
  :prefix "my/org-mail-")

(defcustom my/org-mail-tags-file nil
  "Chemin du fichier allTag.csv.
Si nil : essai de ~/.config/doom/allTag.csv puis de
./config/doom/allTag.csv (relatif au buffer traité)."
  :type '(choice (const :tag "Détection automatique" nil)
                 (file :format "%v")))

(defcustom my/org-mail-debug nil
  "Mode debug : non nil -> traces dans *Messages* et dans le buffer
« *org-mail-debug* ».  Basculer avec `my/org-mail-toggle-debug' ou
lancer la commande avec C-u."
  :type 'boolean)

(defcustom my/org-mail-delete-keep-headings t
  "Si non nil, n'efface jamais une ligne commençant par « * »
(titre org) ou « # » (mot-clé / commentaire org), même si elle
correspond à un motif de `my/org-mail-delete-patterns'."
  :type 'boolean)

(defconst my/org-mail-delete-patterns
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
  "Un regex par ligne : toute ligne correspondant à l'un de ces motifs
est effacée.  « ^... » ancre en début de ligne ; sinon la
correspondance peut se trouver n'importe où dans la ligne.")

(defvar my/org-mail--changes nil "Changements de la passe en cours.")
(defvar my/org-mail--errors nil "Erreurs de la passe en cours.")
(defvar my/org-mail--stats nil "Plist de comptage de la passe en cours.")

(defconst my/org-mail--addr-re
  "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]\\{2,\\}"
  "Regex d'une adresse mail.")

(defconst my/org-mail--tail-re
  (concat "\\(" my/org-mail--addr-re
          "\\(?:[ \t]*;[ \t]*" my/org-mail--addr-re "\\)*"
          "\\)[ \t]*\\'")
  "Liste de mails en fin de ligne ; groupe 1 = les mails.")

(defun my/org-mail--log (format-string &rest args)
  "Trace (mode debug uniquement) dans *Messages* et « *org-mail-debug* »."
  (when my/org-mail-debug
    (let ((msg (concat "[org-mail "
                       (format-time-string "%H:%M:%S") "] "
                       (apply #'format format-string args))))
      (message "%s" msg)
      (with-current-buffer (get-buffer-create "*org-mail-debug*")
        (goto-char (point-max))
        (insert msg "\n")))))

(defun my/org-mail--strip-quotes (s)
  "Retire les guillemets doubles entourant éventuellement S."
  (when (and (> (length s) 1)
             (= (aref s 0) ?\")
             (= (aref s (1- (length s))) ?\"))
    (setq s (substring s 1 -1)))
  s)

(defun my/org-mail--load-csv (file)
  "Lit FILE (« Tag;Mail;Type; ») ; retourne (HASH . NB).
HASH : table mail -> tag (chaînes trimées, tag « \"\" » si vide)."
  (let ((table (make-hash-table :test #'equal))
        (nb 0)
        (lineno 0))
    (with-temp-buffer
      (insert-file-contents file)
      (goto-char (point-min))
      (while (not (eobp))
        (setq lineno (1+ lineno))
        (let ((raw (string-trim
                    (buffer-substring-no-properties
                     (line-beginning-position) (line-end-position)))))
          (unless (= 0 (length raw))
            (let* ((fields (mapcar #'string-trim (split-string raw ";")))
                   (nfields (length fields))
                   (tag  (if (>= nfields 1) (my/org-mail--strip-quotes (nth 0 fields)) ""))
                   (mail (if (>= nfields 2) (my/org-mail--strip-quotes (nth 1 fields)) "")))
              ;; sécurité : colonnes inversées « Mail;Tag;... »
              (when (and (> (length mail) 0) (> (length tag) 0)
                         (string-match-p "@" tag)
                         (not (string-match-p "@" mail)))
                (let ((tmp tag)) (setq tag mail mail tmp))
                (my/org-mail--log "csv L%d : colonnes inversées réordonnées" lineno))
              (cond
               ((and (= 0 (length tag)) (= 0 (length mail)))
                (my/org-mail--log "csv L%d : ligne vide ignorée" lineno))
               ((and (string= (downcase tag) "tag")
                     (string= (downcase mail) "mail"))
                (my/org-mail--log "csv L%d : ligne d'en-tête ignorée" lineno))
               ((= 0 (length mail))
                (my/org-mail--log "csv L%d : mail absent, ligne ignorée" lineno))
               ((gethash mail table)
                (my/org-mail--log "csv L%d : doublon « %s » (première entrée conservée)"
                                  lineno mail))
               (t
                (puthash mail (or tag "") table)
                (setq nb (1+ nb)))))))
        (forward-line 1)))
    (my/org-mail--log "csv « %s » : %d entrée(s) chargée(s)" file nb)
    (cons table nb)))

(defun my/org-mail--resolve-tags-file ()
  "Chemin du fichier allTag.csv à utiliser, ou nil."
  (if my/org-mail-tags-file
      (and (file-exists-p my/org-mail-tags-file)
           (expand-file-name my/org-mail-tags-file))
    (let* ((cand1 (expand-file-name "allTag.csv" "~/.config/doom"))
           (cand2 (expand-file-name "config/doom/allTag.csv" default-directory))
           (cand (cond ((file-exists-p cand1) cand1)
                       ((file-exists-p cand2) cand2))))
      (my/org-mail--log "csv : essai de « %s » puis « %s » -> %s"
                        cand1 cand2 (or cand "aucun"))
      cand)))

(defun my/org-mail--delete-pattern-hit (text)
  "Premier motif de `my/org-mail-delete-patterns' correspondant à TEXT, ou nil."
  (let ((pats my/org-mail-delete-patterns) hit)
    (while (and pats (not hit))
      (when (string-match-p (car pats) text)
        (setq hit (car pats)))
      (setq pats (cdr pats)))
    hit))

(defun my/org-mail--tag-string (tags)
  "Chaîne org « :Tag1:Tag2: » - jamais de « :: »."
  (concat ":" (mapconcat #'identity tags ":") ":"))

(defun my/org-mail--maybe-delete-line (beg end)
  "Efface la ligne BEG..END si elle correspond à un motif de nettoyage.
Retourne non nil si la ligne a été effacée."
  (let ((text (buffer-substring-no-properties beg end)))
    (when (string-suffix-p "\r" text)
      (setq text (substring text 0 -1)))
    (let ((hit (my/org-mail--delete-pattern-hit text))
          (protected (and my/org-mail-delete-keep-headings
                          (string-match-p "\\`[*#]" text))))
      (when (and hit (not protected))
        (let* ((lineno (line-number-at-pos beg))
               (preview (if (> (length text) 60)
                            (concat (substring text 0 60) "...")
                          text)))
          (push (format "L%d : ligne effacée (motif « %s ») : « %s »"
                        lineno hit preview)
                my/org-mail--changes)
          (plist-put my/org-mail--stats :deleted
                     (1+ (plist-get my/org-mail--stats :deleted)))
          (my/org-mail--log "L%d : ligne effacée (motif « %s ») : « %s »"
                            lineno hit text)
          (delete-region beg (min (1+ end) (point-max)))
          t)))))

(defun my/org-mail--process-todo-line (beg end table)
  "Transforme la ligne BEG..END si elle commence par « ** TODO ».
TABLE : hash mail -> tag.  Retourne non nil si la ligne a changé."
  (let ((line (buffer-substring-no-properties beg end)))
    (when (string-match "\\`\\*\\* TODO \\(.*\\)\\'" line)
      (let* ((lineno (line-number-at-pos beg))
             (rest (match-string 1 line))
             (mbegin (and (string-match my/org-mail--tail-re rest)
                          (match-beginning 0)))
             (tail (and mbegin (match-string 1 rest)))
             (mails (when tail
                      (let (lst)
                        (dolist (m (split-string tail ";"))
                          (setq m (string-trim m))
                          (unless (= 0 (length m)) (push m lst)))
                        (nreverse lst))))
             (title (if mbegin
                        (string-trim-right (substring rest 0 mbegin))
                      (string-trim-right rest)))
             (details nil)
             (tags nil)
             (drop nil)
             (keep nil))
        ;; décision par mail
        (dolist (mail mails)
          (let ((tag (gethash mail table)))
            (cond
             ((not tag)
              (push mail keep)
              (push (format "mail inconnu conservé : %s" mail) details)
              (my/org-mail--log "L%d : mail « %s » inconnu du csv -> conservé"
                                lineno mail))
             ((string= tag "")
              (push mail drop)
              (push (format "mail effacé (tag vide) : %s" mail) details)
              (my/org-mail--log "L%d : mail « %s » -> tag vide -> effacé"
                                lineno mail))
             (t
              (push mail drop)
              (unless (member tag tags) (push tag tags))
              (push (format "%s -> :%s:" mail tag) details)
              (my/org-mail--log "L%d : mail « %s » -> tag « %s »"
                                lineno mail tag)))))
        (setq tags (nreverse tags)
              keep (nreverse keep)
              details (nreverse details))
        ;; reconstruction de la ligne
        (let* ((state (if tags "DELEGATED" "NEXT"))
               (base (if keep
                         (concat title
                                 (when (> (length title) 0) " ")
                                 (mapconcat #'identity keep ";"))
                       title))
               (tagpart (cond
                         ((null tags) nil)
                         ((and (> (length base) 0)
                               (string-suffix-p ":" base))
                          ;; le titre se termine déjà par des tags org
                          ;; « ...: » -> on enchaîne sans doubler les « : »
                          (concat (mapconcat #'identity tags ":") ":"))
                         (t (concat " " (my/org-mail--tag-string tags)))))
               (new-line (concat "** " state
                                 (when (> (length base) 0)
                                   (concat " " base))
                                 tagpart)))
          (delete-region beg end)
          (goto-char beg)
          (insert new-line)
          (push (format "L%d : « %s » → « %s » [%s]"
                        lineno line new-line
                        (if details
                            (mapconcat #'identity details ", ")
                          "aucun mail"))
                my/org-mail--changes)
          (plist-put my/org-mail--stats :todo
                     (1+ (plist-get my/org-mail--stats :todo)))
          (plist-put my/org-mail--stats (if tags :delegated :next)
                     (1+ (plist-get my/org-mail--stats (if tags :delegated :next))))
          (my/org-mail--log "L%d : « %s » -> « %s »" lineno line new-line)
          t)))))

(defun my/org-mail--remove-old-output ()
  "Supprime la section « * Output » éventuellement déjà présente."
  (goto-char (point-min))
  (when (re-search-forward "^\\* Output[ \t]*\\(?:\n\\|\\'\\)" nil t)
    (let ((beg (match-beginning 0))
          (end (save-excursion
                 (if (re-search-forward "^\\* " nil t)
                     (match-beginning 0)
                   (point-max)))))
      (my/org-mail--log "ancienne section « * Output » supprimée (%d caractères)"
                        (- end beg))
      (delete-region beg end))))

(defun my/org-mail--write-output (tags-file nb-entries csv-err)
  "Écrit la section « * Output » en fin de buffer."
  (goto-char (point-max))
  ;; supprime les lignes vides de fin, puis exactement une ligne vide
  ;; sépare le contenu de la nouvelle section
  (let ((end (point)))
    (skip-chars-backward " \t\r\n")
    (delete-region (point) end))
  (unless (bobp) (insert "\n\n"))
  (insert "* Output\n")
  (let* ((st my/org-mail--stats)
         (nerr (+ (length my/org-mail--errors) (if csv-err 1 0)))
         (ok (= nerr 0))
         (chgs (reverse my/org-mail--changes)))
    (insert "** Résumé\n")
    (insert (format "- Statut : %s\n"
                    (if ok
                        "OK"
                      (format "ERREUR (%d erreur%s — voir « ** Erreurs »)"
                              nerr (if (= nerr 1) "" "s")))))
    (insert (format "- Traitement : %s — buffer « %s »\n"
                    (format-time-string "%Y-%m-%d %H:%M:%S") (buffer-name)))
    (when tags-file
      (insert (format "- Fichier de tags : %s (%d entrée%s)\n"
                      tags-file nb-entries (if (= nb-entries 1) "" "s"))))
    (insert (format "- Lignes « ** TODO » traitées : %d (DELEGATED : %d, NEXT : %d)\n"
                    (plist-get st :todo)
                    (plist-get st :delegated)
                    (plist-get st :next)))
    (insert (format "- Lignes effacées (motifs de nettoyage) : %d\n"
                    (plist-get st :deleted)))
    (insert (format "- Erreurs : %d\n" nerr))
    (unless ok
      (insert "** Erreurs\n")
      (when csv-err
        (insert (format "- csv : %s\n" csv-err))
        (insert "- Conséquence : les lignes « ** TODO » n'ont pas été modifiées.\n"))
      (dolist (e (reverse my/org-mail--errors))
        (insert (format "- %s\n" e))))
    (insert "** Changements\n")
    (if (null chgs)
        (insert "- (aucun changement)\n")
      (insert "- (numéros de ligne = position au moment du traitement ;\n"
              "  suppressions effectuées avant les transformations TODO)\n")
      (dolist (c chgs)
        (insert (format "- %s\n" c))))
    (my/org-mail--log "section « * Output » écrite : %d changement(s), %d erreur(s)"
                      (length chgs) nerr)))

(defun my/org-mail--run (debug)
  "Corps de `my/org-mail-process' (DEBUG non nil = traces actives)."
  (let* ((my/org-mail-debug debug)
         (my/org-mail--changes nil)
         (my/org-mail--errors nil)
         (my/org-mail--stats (list :todo 0 :delegated 0 :next 0 :deleted 0)))
    (when debug
      (with-current-buffer (get-buffer-create "*org-mail-debug*")
        (erase-buffer)
        (insert (format "=== my/org-mail-process — buffer « %s » — %s ===\n"
                        (buffer-name)
                        (format-time-string "%Y-%m-%d %H:%M:%S")))))
    (my/org-mail--log "début — buffer « %s », debug %s, csv configuré : %s"
                      (buffer-name) (if debug "oui" "non") my/org-mail-tags-file)
    ;; 1) chargement du csv
    (let* ((tags-file (my/org-mail--resolve-tags-file))
           (table nil)
           (nb-entries 0)
           (csv-err
            (cond
             ((and my/org-mail-tags-file (not tags-file))
              (format "my/org-mail-tags-file pointe vers un fichier introuvable : %s"
                      my/org-mail-tags-file))
             ((not tags-file)
              "allTag.csv introuvable (cherche ~/.config/doom/allTag.csv puis ./config/doom/allTag.csv ; ou règle my/org-mail-tags-file)")))
           tags-pair)
      (when tags-file
        (condition-case err
            (setq tags-pair (my/org-mail--load-csv tags-file)
                  table (car tags-pair)
                  nb-entries (cdr tags-pair))
          (error
           (setq csv-err (format "lecture de « %s » impossible : %s"
                                 tags-file (error-message-string err)))
           (my/org-mail--log "ERREUR csv : %s" csv-err))))
      ;; 2) transformation : suppressions d'abord, puis lignes TODO
      (condition-case err
          (save-excursion
            (save-restriction
              (widen)
              (my/org-mail--remove-old-output)
              (goto-char (point-min))
              (while (not (eobp))
                (beginning-of-line)
                (let ((beg (line-beginning-position))
                      (end (line-end-position)))
                  (unless (my/org-mail--maybe-delete-line beg end)
                    (when table
                      (my/org-mail--process-todo-line beg end table))
                    (forward-line 1))))))
        (error
         (push (format "erreur pendant la transformation : %s"
                       (error-message-string err))
               my/org-mail--errors)
         (my/org-mail--log "ERREUR transformation : %s"
                           (error-message-string err))))
      ;; 3) section * Output
      (condition-case err
          (save-excursion
            (save-restriction
              (widen)
              (my/org-mail--write-output tags-file nb-entries csv-err)))
        (error
         (message "my/org-mail : écriture de « * Output » impossible : %s"
                  (error-message-string err))))
      ;; 4) résumé dans *Messages*
      (let* ((st my/org-mail--stats)
             (nerr (+ (length my/org-mail--errors) (if csv-err 1 0)))
             (msg (format "my/org-mail : %s — %d TODO (DELEGATED %d, NEXT %d), %d ligne(s) effacée(s), %d erreur(s)"
                          (if (= nerr 0) "OK" "ERREUR")
                          (plist-get st :todo)
                          (plist-get st :delegated)
                          (plist-get st :next)
                          (plist-get st :deleted)
                          nerr)))
        (message "%s" msg)
        (my/org-mail--log "fin — %s" msg)
        msg))))

(defun my/org-mail-process (&optional debug)
  "Traite le buffer courant : mails TODO + nettoyage + section « * Output ».
Avec C-u (ou DEBUG non nil) : mode debug pour ce seul lancement.
Le buffer n'est pas sauvegardé : fais C-x C-s si le résultat te convient.
Voir le Commentary du fichier org-mail-delegate.el."
  (interactive "P")
  (my/org-mail--run (and debug t)))

(defun my/org-mail-toggle-debug ()
  "Active/désactive durablement le mode debug."
  (interactive)
  (setq my/org-mail-debug (not my/org-mail-debug))
  (message "my/org-mail debug : %s"
           (if my/org-mail-debug
               "ACTIVÉ (traces dans *Messages* et *org-mail-debug*)"
             "désactivé")))

(defun my/org-mail-show-debug ()
  "Affiche le buffer « *org-mail-debug* » (les traces)."
  (interactive)
  (if (buffer-live-p (get-buffer "*org-mail-debug*"))
      (pop-to-buffer "*org-mail-debug*")
    (message "Aucune trace : lance C-u M-x my/org-mail-process")))

(defun my/org-mail-clear-debug ()
  "Vide le buffer « *org-mail-debug* »."
  (interactive)
  (when (buffer-live-p (get-buffer "*org-mail-debug*"))
    (with-current-buffer "*org-mail-debug*" (erase-buffer))
    (message "Traces effacées.")))

(provide 'org-mail-delegate)
;;; org-mail-delegate.el ends here
