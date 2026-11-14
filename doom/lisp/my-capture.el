;;; my-capture.el --- Modèles de capture Org -*- lexical-binding: t; -*-

;;; Commentary:
;; Phase 2 (voir config.el) : Doom définit ses propres modèles de capture au
;; chargement d'Org ; cette affectation doit donc venir APRÈS.
;;
;;   Touche  Modèle               Destination                        Pointage
;;   ------  -------------------  ---------------------------------  --------
;;   TX      Point XGZ            Journal (semaine)  org-default-point-file   oui
;;   Sk      Pause/kf             Journal (semaine)                   oui
;;   Sd      Détente              Journal (semaine)                   oui
;;   Sm      Mail, tri GTD        Journal (semaine)                   oui
;;   Ss      Suivi avec texte     Journal (semaine)                   oui
;;   t       TODO                 Inbox de org-default-travail-file  non
;;   n       NEXT                 Inbox de org-default-travail-file  non
;;   j       Journal              org-default-journal-file (jour)    oui
;;   p       Point (réunion)      Journal (semaine)                   oui
;;   f       Point FUTUR          Journal (semaine, date demandée)    non
;;   D       DailyReview          Journal (semaine)                   oui
;;   w       WeeklyReview         Journal (semaine)                   oui
;;
;; « Pointage » = :clock-in t :clock-keep t (l'horloge démarre sur l'entrée
;; capturée et continue après la fin de la capture).

;;; Code:

;;;; Fragments communs

(defconst my/capture--tiroir-id
  ":PROPERTIES:\n:ID:       %(org-id-uuid)\n:END:"
  "Tiroir PROPERTIES avec un ID unique généré au moment de la capture.")

(defconst my/capture--preparation-reunion
  "** Mes objectifs
*** Objectif de la réunion
*** Quel est mon intention ?
*** Qu'est ce que je fais là ?
*** Message(s) à passer dans la réunion
*** Message(s) à exclure dans la réunion
*** Qu'est ce que je recherche de cette réunion
"
  "Questions de préparation de réunion des modèles « Point » et « Point FUTUR ».")

(defun my/capture--pointage-hebdo ()
  "Options : pointage à la capture, dans l'arbre de dates hebdomadaire."
  (list :clock-in t :clock-keep t :tree-type 'week))

(defun my/capture--point-hebdo (touche description modele)
  "Modèle TOUCHE/DESCRIPTION rangé sous « Journal », semaine du jour, pointé."
  `(,touche ,description entry (file+datetree org-default-point-file "Journal") ,modele
    ,@(my/capture--pointage-hebdo)))

;;;; Corps des modèles
(defconst my/capture-modele-xgz
  (concat "* NEXT %U%?PointPerso [[id:bc779ee3-63b1-4f1a-9db9-f8d066926970][XGZ]]  :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-hjl
  (concat "* NEXT %U%?PointPerso [[id:72df85a1-b2f6-43ca-acf0-a25c31cce360][HJL]]  :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-nsf
  (concat "* NEXT %U%?PointPerso [[id:6cb8ce92-adae-46d9-90cd-7896e60963c7][NSF]]  :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-csn
  (concat "* NEXT %U%?PointPerso [[id:f9d6d0cf-ed47-46bf-b6ea-f634a788fbc8][CSN]]  :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-dvl
  (concat "* NEXT %U%?PointPerso [[id:de17ea6c-8950-4837-bdae-4737d1d3f8ad][DominiqueVITAL]] :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))
(defconst my/capture-modele-evx
  (concat "* NEXT %U%?PointPerso [[id:b5224679-8841-4e4a-af12-b172df91dca3][EmmanuelVIEUX]] :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          "** "))

(defconst my/capture-modele-point
  (concat "* NEXT %U%? :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          my/capture--preparation-reunion
          "**  \n"))                    ; (sic) deux espaces après « ** »

(defconst my/capture-modele-point-futur
  (concat "* NEXT %U%? :@DailyReview:\n"
          my/capture--tiroir-id "\n"
          my/capture--preparation-reunion
          "** \n"))                     ; (sic) un seul espace après « ** »

(defconst my/capture-modele-daily-review
  "* %U%?[[id:9a38d367-0444-4c71-88d4-f16d8f69eda4][DailyReview]]
:PROPERTIES:
:ID:       %(org-id-uuid)
:FREQUENCY: Quotidien
:DURATION: 10-15 min
:ROLE: Exécution
:END:
** Collecter rapidement
- [ ] Noter toute pensée, idée ou préoccupation apparue depuis la veille
- [ ] Capturer messages urgents non encore intégrés (mail, Teams, notes)
** Revue de l’agenda
- [ ] Vérifier les rendez-vous du jour
- [ ] Vérifier les échéances du jour
- [ ] Vérifier les contraintes fortes de temps ou d’énergie
** Revue des prochaines actions
- [ ] Parcourir les listes de Next Actions
- [ ] Identifier les actions faisables aujourd’hui
- [ ] Ignorer les projets (ne regarder que les actions)
** Choix du focus du jour
- [ ] Sélectionner 1 à 3 actions clés maximum
- [ ] Vérifier l’alignement avec les priorités actuelles
- [ ] Évaluer la charge réaliste de la journée
** Préparation mentale
- [ ] Clarifier la première action à faire (sans ambiguïté)
- [ ] Décider consciemment ce qui ne sera PAS fait aujourd’hui
** Mini revue de fin de journée
- [ ] Cocher les actions réalisées
- [ ] Reporter ou requalifier les actions non faites
- [ ] Capturer tout nouvel élément apparu dans la journée
")

(defconst my/capture-modele-weekly-review
  "* %U%?[[id:ff1f3c7b-14ae-4ba4-992a-df0f5943e05b][WeeklyReview]]
:PROPERTIES:
:ID:       %(org-id-uuid)
:FREQUENCY: Hebdomadaire
:DURATION: 45-90 min
:ROLE: Pilotage
:END:
** Collecter
- [ ] Vider toutes les inbox (Org, mail, papier, notes, messages)
- [ ] Capturer toutes les idées ouvertes ou préoccupations mentales
- [ ] S’assurer qu’aucune information n’est hors système
** Clarifier
- [ ] Traiter chaque élément collecté
- [ ] Déterminer si l’élément est actionnable
- [ ] Définir la Next Action si nécessaire
- [ ] Créer ou mettre à jour les projets associés
- [ ] Supprimer, archiver ou classer les éléments non actionnables
** Revue complète des projets
- [ ] Parcourir tous les projets actifs
- [ ] Vérifier qu’une Next Action claire existe pour chaque projet
- [ ] Identifier les projets bloqués ou en attente
- [ ] Fermer les projets terminés ou obsolètes
** Revue des listes clés
- [ ] Waiting For
- [ ] Someday / Maybe
- [ ] Listes de responsabilités managériales
- [ ] Engagements transverses / inter-équipes
** Revue de l’horizon proche
- [ ] Priorités de la semaine à venir
- [ ] Jalons importants ou livrables attendus
- [ ] Risques ou tensions à anticiper
- [ ] Capacité réelle vs charge prévue
** Préparation de la semaine
- [ ] Identifier les actions critiques de la semaine
- [ ] Préparer mentalement les réunions importantes
- [ ] Ajuster les listes d’actions en conséquence
** Clôture de la weekly
- [ ] Vérifier que le système est complet et fiable
- [ ] Noter un point de vigilance ou d’amélioration
- [ ] Se déclarer prêt pour la semaine suivante
")

;;;; Modèles

(setq org-capture-templates
      `(;; ── Personnes ──────────────────────────────────────────────────────
        ("T" "Personnes")
        ,(my/capture--point-hebdo "TX" "XGZ" my/capture-modele-xgz)
        ,(my/capture--point-hebdo "TN" "NSF" my/capture-modele-nsf)
        ,(my/capture--point-hebdo "TH" "HJL" my/capture-modele-hjl)
        ,(my/capture--point-hebdo "TC" "CSN" my/capture-modele-csn)
        ,(my/capture--point-hebdo "TV" "EVX" my/capture-modele-evx)
        ,(my/capture--point-hebdo "TD" "DVL" my/capture-modele-dvl)

        ;; ── Suivi du temps ─────────────────────────────────────────────────
        ("S" "Suivi")
        ,(my/capture--point-hebdo "Sk" "Pause/kf" "* %UPause/kf/management\n")
        ,(my/capture--point-hebdo "Sd" "Detente" "* %UDetente\n")
        ,(my/capture--point-hebdo "Sm" "Mail, trie GTD..." "* %UMail, trie GTD\n")
        ,(my/capture--point-hebdo "Ss" "Suivi avec texte"
                                  (concat "* %U%? \n" my/capture--tiroir-id))

        ;; ── Tâches ─────────────────────────────────────────────────────────
        ("t" "Todo" entry (file+headline org-default-travail-file "Inbox") "* TODO %?\n  %i\n  %a")
        ("n" "NEXT" entry (file+headline org-default-travail-file "Inbox") "* NEXT %?\n  %i\n  %a")

        ;; ── Journal ────────────────────────────────────────────────────────
        ("j" "Journal" entry (file+datetree org-default-point-file) "* %U"
         :clock-in t
         :clock-keep t)

        ;; ── Réunions ───────────────────────────────────────────────────────
        ,(my/capture--point-hebdo "p" "Point" my/capture-modele-point)
        ("f" "Point FUTUR"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-point-futur
         :time-prompt t                 ; demande la date du point
         :tree-type week)

        ;; ── Revues GTD ─────────────────────────────────────────────────────
        ("D" "DailyReview"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-daily-review
         ,@(my/capture--pointage-hebdo))
        ("w" "WeeklyReview"
         entry
         (file+olp+datetree org-default-point-file "Journal")
         ,my/capture-modele-weekly-review
         ,@(my/capture--pointage-hebdo))))

;;; my-capture.el ends here

;;; Transforme les rdv
(defun fpe-paste-personnes ()
  "Colle une liste `NOM, Prénom;` sous forme de liens [[roam:PrénomNOM]]. Ignore le suffixe `(EXT)` placé après le prénom."
  (interactive)
  (let* ((text (or (gui-get-selection 'CLIPBOARD 'UTF8_STRING)
                   (current-kill 0 t)))
         (items (split-string text ";" t "[ \t\n\r]+")))
    (insert
     (mapconcat
      (lambda (item)
        (if (string-match
             "\\`[ \t\n\r]*\\([^,]+?\\)[ \t]*,[ \t]*\\(.+?\\)[ \t\n\r]*\\'"
             item)
            (let* ((nom (string-trim (match-string 1 item)))
                   (prenom (string-trim (match-string 2 item)))
                   ;; Supprime (EXT) en fin de prénom
                   (prenom (string-trim
                            (replace-regexp-in-string
                             "[ \t]*(EXT)[ \t]*\\'" "" prenom))))
              (format "[[roam:%s%s]]" prenom nom))
          item))
      items
      "\n"))))
(global-set-key
 (kbd "M-p")
 #'fpe-paste-personnes)
