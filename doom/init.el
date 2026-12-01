;;; init.el -*- lexical-binding: t; -*-

;; Version de test : migration helm/company -> vertico/corfu.
;; Après remplacement : `doom sync` puis `doom doctor`, et redémarrer Emacs.
;; Ancien fichier à garder en init.el.bak pour revenir en arrière.

(doom! :input

       :completion
       (corfu +orderless)  ; complétion dans le buffer (remplace company +fuzzy)
       vertico             ; complétion du minibuffer (remplace helm)
       ;;(company +fuzzy)  ; ancien
       ;;helm              ; ancien

       :ui
       deft                ; notational velocity for Emacs
       doom                ; what makes DOOM look the way it does
       dashboard      ; a nifty splash screen for Emacs
       ;;doom-quit         ; DOOM quit-message prompts when you quit Emacs
       hl-todo             ; highlight TODO/FIXME/NOTE/DEPRECATED/HACK/REVIEW
       (modeline +light)   ; snazzy, Atom-inspired modeline, plus API
       (popup +defaults)   ; tame sudden yet inevitable temporary windows
       unicode             ; extended unicode support for various languages
       workspaces          ; tab emulation, persistence & separate workspaces
       minimap

       :editor
       ;;(evil +everywhere); laissé désactivé : raccourcis Emacs classiques
       (format +onsave)    ; automated prettiness
       snippets            ; yasnippet

       :emacs
       dired               ; making dired pretty [functional]
       ;;undo              ; persistent, smarter undo

       :term
       shell               ; simple shell REPL for Emacs

       :checkers

       :tools
       lsp

       :lang
       emacs-lisp          ; drown in parentheses
       (org                ; organize your plain life in plain text
        +roam
        +pomodoro
        +dragndrop
        +gtd)
       plantuml            ; diagrams for confusing people more

       :config
       (default +bindings +smartparens))
