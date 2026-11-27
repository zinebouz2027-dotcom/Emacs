;;; my-agenda.el --- Vues d'agenda personnalisées -*- lexical-binding: t; -*-

;;; Commentary:
;; Vues d'agenda (touche e… dans le dispatcher d'agenda) :
;;
;;   ep / ea / et   Matrice d'Eisenhower : Personnel (@P) / tout / Travail (@T)
;;   ec             Projets de priorité C
;;   ew             Weekly review
;;   ed             Tâches de détente (@Detente) par priorité et durée
;;
;; Un « projet » est une entrée à l'état PROJET ; ses « actions » sont les
;; entrées NEXT / DELEGATED / TODELEGATE / WAITING / HABIT situées sous lui.
;; La priorité d'une action est celle de son PROJET parent le plus proche.
;;
;; L'agenda « par tag » (M-p M-a) est dans my-agenda-tag.el.

;;; Code:

;;;; Réglages communs des blocs

(require 'calendar)
(defun my/agenda-date (semaines)
  "Renvoie le dimanche de la semaine courante + SEMAINES.
Format YYYY-MM-DD."
  (let* ((jour (calendar-day-of-week (calendar-current-date)))
         (jours (+ (- 7 jour) (* 7 semaines))))
    (format-time-string
     "%Y-%m-%d"
     (time-add (current-time)
               (days-to-time jours)))))
(defconst my/agenda-p-std
  '((org-agenda-prefix-format "%b")
    (org-agenda-sorting-strategy '(priority-down))))
;; NB : non utilisé actuellement.
(defconst my/agenda-p-skip
  '((org-agenda-prefix-format "%b")
    (org-agenda-skip-function
     '(org-agenda-skip-entry-if 'deadline 'scheduled))
    (org-agenda-sorting-strategy '(priority-down))))

(defun my/agenda--bloc (filtre)
  "Bloc `tags-todo' pour FILTRE avec les réglages `my/agenda-p-std'."
  `(tags-todo ,filtre ,my/agenda-p-std))

(defun my/agenda--bloc-projets (filtre titre prios)
  "Bloc `tags-todo' intitulé TITRE : projets de priorité PRIOS et leurs actions.
FILTRE est la recherche tags/todo de base.
Les actions datées dans le futur sont masquées (voir
`my/agenda-skip-actions-futures')."
  `(tags-todo ,filtre
    ((org-agenda-overriding-header ,titre)
     (org-agenda-prefix-format "%b")
     (org-agenda-skip-function '(or (my/agenda-skip-projets ',prios)
                                    (my/agenda-skip-actions-futures)))
     (org-agenda-sorting-strategy '(category-keep)))))

;;;; Détente

(defun my/agenda-detente-priority (priority)
  (let ((fmt "+@Detente%s+PRIORITY=\"%s\""))
    (list
     `(tags-todo ,(format fmt "+@10min"               priority))
     `(tags-todo ,(format fmt "+@20min"               priority))
     `(tags-todo ,(format fmt "+@30min"               priority))
     `(tags-todo ,(format fmt "-@10min-@20min-@30min" priority)))))

;;;; Projets : priorité héritée et fonction de saut

(defun my/agenda--prio-projet ()
  "Priorité du PROJET au point, ou du PROJET parent le plus proche d'une action.
Renvoie nil pour toute autre entrée."
  (let ((state (org-get-todo-state)))
    (cond
     ((equal state "PROJET") (org-entry-get nil "PRIORITY"))
     ((member state '("NEXT" "DELEGATED" "TODELEGATE" "WAITING" "HABIT"))
      (save-excursion
        (catch 'done
          (while (org-up-heading-safe)
            (when (equal (org-get-todo-state) "PROJET")
              (throw 'done (org-entry-get nil "PRIORITY"))))))))))

(defun my/agenda-skip-projets (prios &optional exclure)
  "Fonction de saut pour les projets dont la priorité est dans PRIOS.
Sans EXCLURE : ne garde que ces projets et leurs actions.
Avec EXCLURE : les saute, ainsi que les entrées planifiées ou avec échéance."
  (let ((dedans (member (my/agenda--prio-projet) prios))
        (suivant (save-excursion (or (outline-next-heading) (point-max)))))
    (if exclure
        (or (org-agenda-skip-entry-if 'deadline 'scheduled)
            (and dedans suivant))
      (unless dedans suivant))))

(defconst my/agenda--etats-actions
  '("NEXT" "DELEGATED" "TODELEGATE" "WAITING" "HABIT")
  "États TODO considérés comme des actions de projet.")

(defvar my/agenda-actions-sans-date t
  "Si non nil, les actions de projet sans SCHEDULED ni DEADLINE sont affichées.
Si nil, seules les actions datées d'aujourd'hui ou du passé le sont.")

(defun my/agenda--date-echue-p (stamp)
  "Non nil si l'horodatage STAMP est aujourd'hui ou dans le passé."
  (and stamp (<= (org-time-stamp-to-now stamp) 0)))

(defun my/agenda--etat-action ()
  "État de date de l'entrée au point : `due', `futur' ou `sans-date'.
`due' si SCHEDULED ou DEADLINE est aujourd'hui ou passé."
  (let ((sched (org-entry-get nil "SCHEDULED"))
        (dead  (org-entry-get nil "DEADLINE")))
    (cond ((or (my/agenda--date-echue-p sched)
               (my/agenda--date-echue-p dead))
           'due)
          ((or sched dead) 'futur)
          (t 'sans-date))))

(defun my/agenda-skip-actions-futures ()
  "Fonction de saut : masque ce qui n’est pas encore dû.
Action de projet : gardée si son SCHEDULED ou sa DEADLINE est
aujourd’hui ou passé ; sans date, elle suit `my/agenda-actions-sans-date’.
PROJET : masqué si toutes ses actions sont datées dans le futur."
  (let ((state (org-get-todo-state)))
    (when (or (and (equal state "PROJET")
                   (eq (my/agenda--bilan-projet) 'futur))
              (and (member state my/agenda--etats-actions)
                   (not (pcase (my/agenda--etat-action)
                          ('due t)
                          ('futur nil)
                          ('sans-date my/agenda-actions-sans-date)))))
      (save-excursion (or (outline-next-heading) (point-max))))))

;;;; Projets : couleur selon l'état de leurs actions
(defface my/agenda-projet-actif '((t :inherit success))
  "PROJET ayant une action due (aujourd'hui ou en retard) ou sans date.")
(defface my/agenda-projet-futur '((t :inherit shadow))
  "PROJET dont toutes les actions sont datées dans le futur.")
(defface my/agenda-projet-sans-action '((t :inherit error))
  "PROJET sans aucune action.")

(defun my/agenda--bilan-projet ()
  "Classe le PROJET au point selon ses actions : `actif', `futur' ou `aucune'.
Seules comptent les actions dont ce PROJET est le parent le plus proche
(les sous-projets sont ignorés avec leurs actions).
- `aucune' : aucune action ;
- `futur'  : toutes les actions datées dans le futur ;
- `actif'  : au moins une action due aujourd'hui, en retard ou sans date."
  (let ((fin (save-excursion (org-end-of-subtree t t)))
        (actif 0) (futur 0))
    (save-excursion
      (outline-next-heading)
      (while (and (< (point) fin) (not (eobp)))
        (let ((state (org-get-todo-state)))
          (if (equal state "PROJET")
              (org-end-of-subtree t t)    ; sous-projet : on saute tout
            (when (member state my/agenda--etats-actions)
              (if (eq (my/agenda--etat-action) 'futur)
                  (cl-incf futur)
                (cl-incf actif)))
            (outline-next-heading)))))
    (cond ((> actif 0) 'actif)
          ((> futur 0) 'futur)
          (t 'aucune))))

(defun my/agenda-colorer-projets ()
  "Colore chaque ligne PROJET de l'agenda selon `my/agenda--bilan-projet'."
  (save-excursion
    (goto-char (point-min))
    (while (not (eobp))
      (let ((m (org-get-at-bol 'org-marker)))
        (when (and m (marker-buffer m)
                   (equal (org-get-at-bol 'todo-state) "PROJET"))
          (let ((face (pcase (with-current-buffer (marker-buffer m)
                               (org-with-wide-buffer
                                (goto-char m)
                                (my/agenda--bilan-projet)))
                        ('actif  'my/agenda-projet-actif)
                        ('futur  'my/agenda-projet-futur)
                        ('aucune 'my/agenda-projet-sans-action))))
            (when face
              (let ((ov (make-overlay (line-beginning-position)
                                      (line-end-position))))
                (overlay-put ov 'face face)
                ;; > 50 : passer devant l'overlay de `org-agenda-dim-blocked-tasks'
                ;; (un PROJET avec des actions ouvertes est « bloqué » quand
                ;; `org-enforce-todo-dependencies' est actif, ce que fait Doom).
                (overlay-put ov 'priority 100))))))
      (forward-line 1))))

;; Profondeur 90 : après la suppression des blocs vides.
(add-hook 'org-agenda-finalize-hook #'my/agenda-colorer-projets 90)

;;;; Matrice d'Eisenhower

(defun my/agenda-eisenhower-blocks (ctx)
  "Génère les blocs tags-todo d'une vue Eisenhower. CTX : \\='A (All), \\='P (Personnel), \\='T (Travail)."
  (let* ((pfx (pcase ctx
                ('A "")
                ('P "+@P")
                ('T "+@T")))
         (actif (concat pfx "-@Detente"))  ; hors détente
         (detente (concat pfx "+@Detente")))
    (list
     ;; Projets A et B + toutes leurs actions, même sans priorité
     (my/agenda--bloc-projets (concat actif "/!PROJET|NEXT|DELEGATED|TODELEGATE|WAITING|HABIT")
                              "Projets A et B" '("A" "B"))
     (my/agenda--bloc (concat actif "&+PRIORITY=\"A\"/!+NEXT|DELEGATED"))
     (my/agenda--bloc (concat actif "&+PRIORITY=\"B\"/!+NEXT|DELEGATED"))
     (my/agenda--bloc-projets (concat actif "/!PROJET|NEXT|DELEGATED|TODELEGATE|WAITING|HABIT")
                              "Projets C" '("C"))
     ;; Planifié : aujourd'hui (ou en retard), puis dans les 7 jours
     (my/agenda--bloc (concat actif "&+SCHEDULED<=\"<now>\""))
     (my/agenda--bloc (concat actif (format "&+SCHEDULED<\"<%s>\"&+SCHEDULED>\"<now>\"/!|+NEXT|+TODELEGATE" (my/agenda-date 0))))

     ;; Échéances : aujourd'hui (ou dépassées), puis dans les 15 jours
     (my/agenda--bloc (concat actif "&+DEADLINE<=\"<today>\""))
     (my/agenda--bloc (concat actif (format "&+DEADLINE>\"<today>\"&+DEADLINE<=\"<%s>\"" (my/agenda-date 1))))
     ;; Détente planifiée dans les 7 jours
     (my/agenda--bloc (concat detente (format "&+SCHEDULED<\"<%s>\"" (my/agenda-date 1)))))))

;;;; Commandes d'agenda

(setq org-agenda-custom-commands
      `(("ep" "Eisenhower matrix Personnel" ,(my/agenda-eisenhower-blocks 'P) nil)
        ("ea" "Eisenhower matrix all"       ,(my/agenda-eisenhower-blocks 'A) nil)
        ("et" "Eisenhower matrix Travail"   ,(my/agenda-eisenhower-blocks 'T) nil)

        ;; NB : sans l'état HABIT, contrairement aux vues Eisenhower.
        ("ec" "Projets C"
         (,(my/agenda--bloc-projets "-@Detente/!PROJET|NEXT|DELEGATED|TODELEGATE|WAITING"
                                    "Projets C" '("C")))
         nil)

        ("ew" "Weekly review"
         (,(my/agenda--bloc "&+TOREVIEW")
          ,(my/agenda--bloc "&+@ATrier")
          ;; Priorité D, ni planifié ni échéance
          (tags-todo "+PRIORITY=\"D\"&-SCHEDULED={.+}&-DEADLINE={.+}")
          ;; Planifié : aujourd'hui, puis 7 jours
          ,(my/agenda--bloc "&+SCHEDULED<=\"<today>\"/!-HABIT")
          ,(my/agenda--bloc (format "&+SCHEDULED<=\"<%s>\"/!-HABIT" (my/agenda-date 0)))
          ,(my/agenda--bloc (format "&+DEADLINE<=\"<%s>\"/!-HABIT" (my/agenda-date 0)))
          ,(my/agenda--bloc (format "&+DEADLINE>\"<%s>\"&+DEADLINE<=\"<%s>\"/!-HABIT" (my/agenda-date 0)(my/agenda-date 1)))
          ,(my/agenda--bloc (format "&+DEADLINE>\"<%s>\"&+DEADLINE<=\"<%s>\"/!-HABIT" (my/agenda-date 1)(my/agenda-date 4)))
          ))

        ("ed" "Detente"
         (,@(my/agenda-detente-priority "A")
          ,@(my/agenda-detente-priority "B")
          ,@(my/agenda-detente-priority "C")
          (tags-todo "+@Detente+PRIORITY=\"D\"")))))

;;;; Suppression des blocs vides

(defun org-agenda-delete-empty-blocks ()
  "Remove empty agenda blocks.
  A block is identified as empty if there are fewer than 2
  non-empty lines in the block (excluding the line with
                                          `org-agenda-block-separator' characters)."
  (when org-agenda-compact-blocks
    (user-error "Cannot delete empty compact blocks"))
  (setq buffer-read-only nil)
  (save-excursion
    (goto-char (point-min))
    (let* ((blank-line-re "^\\s-*$")
           (content-line-count (if (looking-at-p blank-line-re) 0 1))
           (start-pos (point))
           (block-re (format "%c\\{10,\\}" org-agenda-block-separator)))
      (while (and (not (eobp)) (forward-line))
        (cond
         ((looking-at-p block-re)
          (when (< content-line-count 2)
            (delete-region start-pos (1+ (point-at-bol))))
          (setq start-pos (point))
          (forward-line)
          (setq content-line-count (if (looking-at-p blank-line-re) 0 1)))
         ((not (looking-at-p blank-line-re))
          (setq content-line-count (1+ content-line-count)))))
      (when (< content-line-count 2)
        (delete-region start-pos (point-max)))
      (goto-char (point-min))
      ;; The above strategy can leave a separator line at the beginning
      ;; of the buffer.
      (when (looking-at-p block-re)
        (delete-region (point) (1+ (point-at-eol))))))
  (setq buffer-read-only t))

(add-hook 'org-agenda-finalize-hook #'org-agenda-delete-empty-blocks)

;;; my-agenda.el ends here
