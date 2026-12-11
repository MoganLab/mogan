(texmacs-module (kernel texmacs math-edit-test)
  (:use (math math-edit) (utils library tree))
) ;texmacs-module

(import (liii check))

(check-set-mode! 'report-failed)

(define (test-inside-comment-or-balloon)
  (let* ((comment-folded
           (stree->tree
             '(folded-comment "1"
                "1"
                "comment"
                "author"
                "date"
                ""
                (document (para (equation* "x"))))
           ) ;stree->tree
         ) ;comment-folded
         (comment-unfolded
           (stree->tree
             '(unfolded-comment "1"
                "1"
                "comment"
                "author"
                "date"
                ""
                (document (para (equation* "x"))))
           ) ;stree->tree
         ) ;comment-unfolded
         (comment-mirror
           (stree->tree
             '(mirror-comment "1"
                "1"
                "comment"
                "author"
                "date"
                ""
                (document (para (equation* "x"))))
           ) ;stree->tree
         ) ;comment-mirror
         (comment-carbon
           (stree->tree
             '(carbon-comment "1"
                "1"
                "comment"
                "author"
                "date"
                ""
                (document (para (equation* "x"))))
           ) ;stree->tree
         ) ;comment-carbon
         (comment-nested
           (stree->tree
             '(nested-comment "1"
                "1"
                "comment"
                "author"
                "date"
                ""
                (document (para (equation* "x"))))
           ) ;stree->tree
         ) ;comment-nested
         (balloon-hover (stree->tree '(hover-balloon "x" "tooltip")))
         (balloon-hover-star (stree->tree '(hover-balloon* "x" "tooltip")))
         (balloon-popup (stree->tree '(popup-balloon "x" "tooltip")))
         (balloon-popup-star (stree->tree '(popup-balloon* "x" "tooltip")))
         (balloon-focus (stree->tree '(focus-balloon "x" "tooltip")))
         (balloon-help (stree->tree '(help-balloon "x" "tooltip")))
         (normal-tree
           (stree->tree '(document (para (equation* "x"))))
         ) ;normal-tree
        ) ;
    (check (inside-comment-or-balloon? comment-folded) => #t)
    (check (inside-comment-or-balloon? comment-unfolded) => #t)
    (check (inside-comment-or-balloon? comment-mirror) => #t)
    (check (inside-comment-or-balloon? comment-carbon) => #t)
    (check (inside-comment-or-balloon? comment-nested) => #t)
    (check (inside-comment-or-balloon? balloon-hover) => #t)
    (check (inside-comment-or-balloon? balloon-hover-star) => #t)
    (check (inside-comment-or-balloon? balloon-popup) => #t)
    (check (inside-comment-or-balloon? balloon-popup-star) => #t)
    (check (inside-comment-or-balloon? balloon-focus) => #t)
    (check (inside-comment-or-balloon? balloon-help) => #t)
    (check (inside-comment-or-balloon? normal-tree) => #f)
  ) ;let*
) ;define

(define (test-allow-space-after)
  ;; 蕴含箭头（⟹ 等）后允许空格，与 =0 之后一样可以累加成长间距；普通关系符与
  ;; 前缀/中缀符号仍不允许（保持既有行为）。
  (check (allow-space-after? "0") => #t)
  (check (allow-space-after? "a") => #t)
  (check (allow-space-after? "<Longrightarrow>") => #t)
  (check (allow-space-after? "<Longrightarrowlim>") => #t)
  (check (allow-space-after? "<Longleftarrow>") => #t)
  (check (allow-space-after? "<implies>") => #t)
  (check (allow-space-after? "=") => #f)
  (check (allow-space-after? "<less>") => #f)
  (check (allow-space-after? "<rightarrow>") => #f)
  (check (allow-space-after? "<forall>") => #f)
  (check (allow-space-after? "(") => #f)
  (check (allow-space-after? "") => #t)
) ;define

(tm-define (regtest-math-edit)
  (test-inside-comment-or-balloon)
  (test-allow-space-after)
  (check-report)
) ;tm-define
