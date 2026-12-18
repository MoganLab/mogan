
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; MODULE      : 201_11.scm
;; DESCRIPTION : Tests for tab-cycling completion
;; COPYRIGHT   : (C) 2025  JimZhouZZY
;;
;; This software falls under the GNU general public license version 3 or later.
;; It comes WITHOUT ANY WARRANTY WHATSOEVER. For details, see the file LICENSE
;; in the root directory or <http://www.gnu.org/licenses/gpl-3.0.html>.
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(use-modules (math math-kbd))
(import (liii check))

(check-set-mode! 'report-failed)

(define (prefix-symbols lst)
  (map (lambda (x) (list (car x) (cadr x))) lst)
) ;define

(define (test-kbd-find-prefix)
  (check (prefix-symbols (kbd-find-prefix-tab "a"))
    =>
    '(("a tab" "<alpha>") ("a tab tab" "<b-alpha>"))
  ) ;check
  (check (prefix-symbols (kbd-find-prefix-tab "e"))
    =>
    '(("e tab" "<varepsilon>")
      ("e tab tab" "<mathe>")
      ("e tab tab tab" "<epsilon>")
      ("e tab tab tab tab" "<backepsilon>")
      ("e tab tab tab tab tab" "<b-varepsilon>")
      ("e tab tab tab tab tab tab" "<b-epsilon>"))
  ) ;check
) ;define

(define (test-bold-greek-shortcuts)
  (check (kbd-find-inv-binding "<b-alpha>") => "a tab tab")
  (check (kbd-find-key-binding "F6 a tab") => #f)
  (check (car (kbd-find-key-binding "F6 a")) => "<b-a>")
  (check (car (kbd-find-key-binding "F6 1")) => "<b-1>")
  (check (car (kbd-find-key-binding "F6 j tab")) => "<b-jmath>")
  (check (car (kbd-find-key-binding "F6 e tab")) => "<b-backepsilon>")
  (check (car (kbd-find-key-binding "F6 k tab")) => "<b-varkappa>")
  (check (car (kbd-find-key-binding "F6 W tab")) => "<b-Mho>")
  ;; 同一个符号可有多个入口，各组粗体沿用该组普通字形的顺序。
  (for-each
    (lambda (group)
      (let* ((key (car group))
             (expected (cdr group))
             (variants (map cadr (kbd-find-prefix-tab key)))
             (old-variants (map cadr (kbd-find-prefix-tab (string-append "F6 " key))))
            ) ;
        (check (list-take-right variants (length expected)) => expected)
        (for-each (lambda (sym) (check (member sym old-variants) => #f)) expected)
      ) ;let*
    ) ;lambda
    '(("a" "<b-alpha>")
      ("b" "<b-beta>")
      ("c" "<b-varsigma>" "<b-sigma>")
      ("d" "<b-delta>")
      ("e" "<b-varepsilon>" "<b-epsilon>")
      ("f" "<b-varphi>" "<b-phi>")
      ("g" "<b-gamma>")
      ("h" "<b-eta>")
      ("i" "<b-iota>")
      ("j" "<b-theta>" "<b-vartheta>")
      ("k" "<b-kappa>")
      ("l" "<b-lambda>")
      ("m" "<b-mu>")
      ("n" "<b-nu>")
      ("o" "<b-omicron>")
      ("p" "<b-pi>" "<b-varpi>")
      ("q" "<b-chi>")
      ("r" "<b-rho>" "<b-varrho>")
      ("s" "<b-sigma>" "<b-varsigma>")
      ("t" "<b-tau>")
      ("u" "<b-upsilon>")
      ("v" "<b-phi>" "<b-varphi>")
      ("w" "<b-omega>")
      ("x" "<b-xi>")
      ("y" "<b-psi>")
      ("z" "<b-zeta>")
      ("C" "<b-Sigma>")
      ("D" "<b-Delta>")
      ("F" "<b-Phi>")
      ("G" "<b-Gamma>")
      ("J" "<b-Theta>")
      ("L" "<b-Lambda>")
      ("P" "<b-Pi>")
      ("S" "<b-Sigma>")
      ("U" "<b-Upsilon>")
      ("V" "<b-Phi>")
      ("W" "<b-Omega>")
      ("X" "<b-Xi>")
      ("Y" "<b-Psi>"))
  ) ;for-each
) ;define

(define (test-bold-calligraphic-latin-candidates)
  (for-each
    (lambda (ch)
      (let* ((letter (string ch))
             (key (string-append letter " " letter))
             (bold (string-append "<b-cal-" letter ">"))
             (plain (string-append letter letter))
             ;; I I 的第一次 Tab 保留给二重积分。
             (tabs (if (string=? letter "I") 8 7))
             (bold-key (string-append key (apply string-append (make-list tabs " tab"))))
             (menu (math-tabcycle-symbols (string-append key " tab")))
            ) ;
        (check (list-take-right (map cadr menu) 2) => (list bold plain))
        (check (list-take-right (math-tabcycle-symbols bold-key) 2)
          =>
          (list (list 'symbol-completion* bold) (list 'symbol-completion plain))
        ) ;check
        (check (last (math-tabcycle-symbols (string-append bold-key " tab")))
          =>
          (list 'symbol-completion* plain)
        ) ;check
      ) ;let*
    ) ;lambda
    (string->list "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
  ) ;for-each
) ;define

(define (test-math-tabcycle-symbols)
  (check (math-tabcycle-symbols "a")
    =>
    '((symbol-completion* "a")
      (symbol-completion "<alpha>")
      (symbol-completion "<b-alpha>"))
  ) ;check
  (check (math-tabcycle-symbols "a tab")
    =>
    '((symbol-completion "a")
      (symbol-completion* "<alpha>")
      (symbol-completion "<b-alpha>"))
  ) ;check
  (check (math-tabcycle-symbols "a tab tab")
    =>
    '((symbol-completion "a")
      (symbol-completion "<alpha>")
      (symbol-completion* "<b-alpha>"))
  ) ;check
  (check (math-tabcycle-symbols "a tab tab tab") => '())
  (check (math-tabcycle-symbols "= >")
    =>
    '((symbol-completion* "<Rightarrow>")
      (symbol-completion "<Downarrow>")
      (symbol-completion "<Uparrow>")
      (symbol-completion "<Rrightarrow>"))
  ) ;check
  (check (math-tabcycle-symbols "= > tab")
    =>
    '((symbol-completion "<Rightarrow>")
      (symbol-completion* "<Downarrow>")
      (symbol-completion "<Uparrow>")
      (symbol-completion "<Rrightarrow>"))
  ) ;check
  (check (math-tabcycle-symbols "= > tab tab")
    =>
    '((symbol-completion "<Rightarrow>")
      (symbol-completion "<Downarrow>")
      (symbol-completion* "<Uparrow>")
      (symbol-completion "<Rrightarrow>"))
  ) ;check
) ;define

(tm-define (test_201_11)
  (make 'math)
  (test-kbd-find-prefix)
  (test-bold-greek-shortcuts)
  (test-bold-calligraphic-latin-candidates)
  (test-math-tabcycle-symbols)
  (check-report)
) ;tm-define
