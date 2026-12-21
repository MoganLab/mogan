;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; MODULE      : 6268.scm
;; DESCRIPTION : ChatGPT 网页公式魔法粘贴回归测试
;; COPYRIGHT   : (C) 2026 Mogan STEM
;;
;; This software falls under the GNU general public license version 3 or later.
;; It comes WITHOUT ANY WARRANTY WHATSOEVER. For details, see the file LICENSE
;; in the root directory or <http://www.gnu.org/licenses/gpl-3.0.html>.
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(import (liii check))

(use-modules (html htmltm))

(check-set-mode! 'report-failed)

;; 复制回复时只剩 MathML。故意让展示内容与源码不同，确保优先使用注解。

(define (gpt-mathml tex block?)
  (string-append "<math xmlns=\"http://www.w3.org/1998/Math/MathML\""
    (if block? " display=\"block\"" "")
    "><semantics><mrow><mi>z</mi></mrow>"
    "<annotation encoding=\"application/x-tex\">"
    tex
    "</annotation>"
    "</semantics></math>"
  ) ;string-append
) ;define

;; 只选中公式时，剪贴板可能从两个兄弟节点开始。

(define (gpt-katex-pair tex block?)
  (string-append "<span class=\"katex-mathml\">"
    (gpt-mathml tex block?)
    "</span>"
    "<span class=\"katex-html\" aria-hidden=\"true\">rendered</span>"
  ) ;string-append
) ;define

(define (gpt-inline-selection tex)
  (string-append "<span data-d-component=\"math\"><span><span class=\"katex\">"
    (gpt-katex-pair tex #f)
    "</span></span></span>"
  ) ;string-append
) ;define

(define (test-gpt-selection)
  (let ((html (string-append "<p>若 "
                (gpt-inline-selection "x^2+y^2=1")
                "，则 "
                (gpt-inline-selection "x&lt;2")
                "。</p>"
                "<div data-d-component=\"math\" data-d-block=\"\">"
                "<span class=\"katex-display\"><span class=\"katex\">"
                (gpt-katex-pair "\\frac{1}{1+x^2}" #t)
                "</span></span></div><p>结束。</p>"
              ) ;string-append
        ) ;html
       ) ;
    (check (html-math-paste->texmacs html #f)
      =>
      `(document (concat ,(utf8->cork "若 ")
                   (math (concat "x" (rsup "2") "+y" (rsup "2") "=1"))
                   ,(utf8->cork "，则 ")
                   (math "x<less>2")
                   ,(utf8->cork "。"))
         (equation* (frac "1" (concat "1+x" (rsup "2"))))
         ,(utf8->cork "结束。"))
    ) ;check
    (check (html-math-paste->texmacs html #t) => #f)
  ) ;let
  (let ((pair (gpt-katex-pair "\\frac{a}{b}" #f)))
    (check (html-math-paste->texmacs pair #f) => '(math (frac "a" "b")))
    (check (html-math-paste->texmacs pair #t) => '(frac "a" "b"))
    ;; 只去掉紧随该公式的视觉层，保留其他位置的同名节点。
    (check (html-math-paste->texmacs (string-append "<p>" pair " + <span class=\"katex-html\">other</span></p>")
             #f
           ) ;html-math-paste->texmacs
      =>
      '(concat (math (frac "a" "b")) " + other")
    ) ;check
  ) ;let
) ;define

(define (test-gpt-copy-response)
  (check (html-math-paste->texmacs "<math><semantics><mi>z</mi><annotation encoding=\"application/x-tex\">x</annotation></semantics></math>"
           #f
         ) ;html-math-paste->texmacs
    =>
    '(math "x")
  ) ;check
  (let ((html (string-append "<p>first "
                (gpt-mathml "\\sqrt{2}" #f)
                "</p>"
                (gpt-mathml "\\sum_{i=1}^n i" #t)
                "<p>last</p>"
              ) ;string-append
        ) ;html
       ) ;
    (check (html-math-paste->texmacs html #f)
      =>
      '(document (concat "first " (math (sqrt "2")))
         (equation* (concat (big "sum") (rsub "i=1") (rsup "n") "i"))
         "last")
    ) ;check
  ) ;let
  (let ((block (string-append "<span class=\"katex-display\"><span class=\"katex\">"
                 (gpt-katex-pair "\\int_0^1 x" #f)
                 "</span></span>"
               ) ;string-append
        ) ;block
       ) ;
    (check (html-math-paste->texmacs block #f)
      =>
      '(equation* (concat (big "int") (rsub "0") (rsup "1") "x"))
    ) ;check
    (check (html-math-paste->texmacs block #t)
      =>
      '(concat (big "int") (rsub "0") (rsup "1") "x")
    ) ;check
  ) ;let
  (check (html-math-paste->texmacs (gpt-mathml "\\begin{pmatrix}1&amp;2\\\\3&amp;4\\end{pmatrix}" #t)
           #f
         ) ;html-math-paste->texmacs
    =>
    '(equation* (matrix (tformat (table (row (cell "1") (cell "2"))
                                   (row (cell "3") (cell "4"))))))
  ) ;check
) ;define

;; macOS Chrome 的系统剪贴板会剔除隐藏注解，首字符前还可能带换行标记。

(define (test-gpt-native-selection)
  (let ((html (string-append "<p>before <span class=\"katex-mathml\">"
                "<math><semantics><mrow><mi>x</mi></mrow></semantics></math>"
                "</span>\n  <span class=\"katex-html\">duplicate</span> after</p>"
              ) ;string-append
        ) ;html
       ) ;
    (check (html-math-paste->texmacs html #f)
      =>
      '(concat "before " (math "x") " after")
    ) ;check
  ) ;let
  (let* ((math (string-append "<math xmlns=\"http://www.w3.org/1998/Math/MathML\"><semantics><mrow>"
                 "<msup><mi><br class=\"Apple-interchange-newline\">x</mi><mn>2</mn></msup>"
                 "</mrow></semantics></math>"
               ) ;string-append
         ) ;math
         (pair (string-append "<meta charset='utf-8'><span class=\"katex-mathml\">"
                 math
                 "</span><span class=\"katex-html\" aria-hidden=\"true\">x2</span>"
               ) ;string-append
         ) ;pair
        ) ;
    (check (html-math-paste->texmacs pair #f) => '(math (concat "x" (rsup "2"))))
    (check (html-math-paste->texmacs pair #t) => '(concat "x" (rsup "2")))
    (check (html-math-paste->texmacs math #f) => #f)
    (check (html-math-paste->texmacs (string-append "<p></p><span class=\"katex-display\">"
                                       pair
                                       "</span><p><br class=\"Apple-interchange-newline\"></p>"
                                     ) ;string-append
             #t
           ) ;html-math-paste->texmacs
      =>
      '(concat "x" (rsup "2"))
    ) ;check
  ) ;let*
) ;define

(define (test-gpt-paste-fallback)
  (check (html-math-paste->texmacs (gpt-katex-pair "  " #f) #f) => #f)
  (for-each
    (lambda (row)
      (check (html-math-paste->texmacs (string-append "<span class=\"katex-mathml\"><math><semantics><mrow>"
                                         row
                                         "</mrow></semantics></math></span>"
                                       ) ;string-append
               #f
             ) ;html-math-paste->texmacs
        =>
        #f
      ) ;check
    ) ;lambda
    '("" "<msup><mi>x</mi></msup>" "<mfrac><mn>1</mn></mfrac>")
  ) ;for-each
  (check (html-math-paste->texmacs "<p>普通网页文字</p>" #f) => #f)
  (check (html-math-paste->texmacs "\\frac{a}{b}" #f) => #f)
  (check (html-math-paste->texmacs (gpt-mathml "" #f) #f) => #f)
  (check (html-math-paste->texmacs (gpt-mathml "   " #f) #f) => #f)
  (check (html-math-paste->texmacs "<math><semantics><mi>x</mi><annotation encoding=\"text/plain\">x</annotation></semantics></math>"
           #f
         ) ;html-math-paste->texmacs
    =>
    #f
  ) ;check
  (check (html-math-paste->texmacs "<p><annotation encoding=\"application/x-tex\">x</annotation></p>"
           #f
         ) ;html-math-paste->texmacs
    =>
    #f
  ) ;check
  (check (html-math-paste->texmacs (string-append (gpt-mathml "x" #f) (gpt-mathml "y" #f))
           #t
         ) ;html-math-paste->texmacs
    =>
    #f
  ) ;check
) ;define

(tm-define (test_6268)
  (test-gpt-selection)
  (test-gpt-copy-response)
  (test-gpt-native-selection)
  (test-gpt-paste-fallback)
  (check-report)
) ;tm-define
