
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; MODULE      : tm-print.scm
;; DESCRIPTION : routines for printing documents
;; COPYRIGHT   : (C) 2001  Joris van der Hoeven
;;
;; This software falls under the GNU general public license version 3 or later.
;; It comes WITHOUT ANY WARRANTY WHATSOEVER. For details, see the file LICENSE
;; in the root directory or <http://www.gnu.org/licenses/gpl-3.0.html>.
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(texmacs-module (texmacs texmacs tm-print)
  (:use (texmacs texmacs tm-files)
    (utils library cursor)
    (dynamic fold-edit)
    (kernel texmacs pref-keys)
  ) ;:use
) ;texmacs-module

(import (only (liii uuid) uuid4))
(import (only (liii time) current-date date->string))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Try to obtain the papersize in this order from
;; - the environment variable PAPERSIZE
;; - the contents of the file specified by the PAPERCONF environment variable
;; - the contents of the file "/etc/papersize"
;; or else default to "a4"
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define supported-sizes
  '("a0" "a1" "a2" "a3" "a4" "a5" "a6" "a7" "a8" "a9" "b0" "b1" "b2" "b3" "b4"
    "b5" "b6" "b7" "b8" "b9" "archA" "archB" "archC" "archD" "archE" "10x14"
    "11x17" "C5" "Comm10" "DL" "executive" "halfletter" "halfexecutive" "ledger"
    "legal" "letter" "Monarch" "csheet" "dsheet" "flsa" "flse" "folio"
    "lecture note" "note" "quarto" "statement" "tabloid" "16:9" "8:5" "3:2"
    "4:3" "5:4" "user")
) ;define

(define standard-sizes
  '("a0" "a1" "a2" "a3" "a4" "a5" "a6" "b3" "b4" "b5" "b6" "ledger" "legal"
    "letter" "folio")
) ;define

(tm-define (correct-paper-size s)
  (if (and (string? s) (in? s supported-sizes)) s "a4")
) ;tm-define

(tm-define (standard-paper-size s)
  (if (and (string? s) (in? s standard-sizes)) s "user")
) ;tm-define

(tm-define (get-default-paper-size) (correct-paper-size "a4"))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Printing preferences
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define preview-command "default")

(define (notify-preview-command var val)
  (set! preview-command val)
) ;define

(define (notify-printing-command var val)
  (set-printing-command val)
) ;define

(define (notify-paper-type var val)
  (set-printer-paper-type (locase-first val))
) ;define

(define (notify-printer-dpi var val)
  (set-printer-dpi val)
) ;define

(define-preferences ("texmacs->pdf:expand slides" "on" noop)
 ("preview command" "default" notify-preview-command)
 ("use external pdf viewer" "off" noop)
 ("printing command" (get-default-printing-command) notify-printing-command)
 ("paper type" (get-default-paper-size) notify-paper-type)
 ("printer dpi" "1200" notify-printer-dpi)
) ;define-preferences

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Export overwrite confirmation (6207)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define (pdf-export-backup-name fname stamp i)
  ;; 旧文件备份名：「基名_YYYYMMDD_HHMMSS[-N].后缀」——时间戳格式对齐 scratch
  ;; 草稿命名（tm-files.scm）；秒级名字仍冲突时（理论上不会发生）追加 -2、-3……
  ;; 保证唯一（i 从 0 起，0 不带序号后缀）。stamp 由调用方传入以便测试注入。
  (let* ((name (url->system (url-tail fname)))
         (ext (url-suffix fname))
         (sfx (if (= i 0) "" (string-append "-" (number->string i))))
         (stem
           (if (== ext "") name (string-drop-right name (+ (string-length ext) 1)))
         ) ;stem
        ) ;
    (string-append stem "_" stamp sfx (if (== ext "") "" (string-append "." ext)))
  ) ;let*
) ;define

(define (pdf-export-backup-dest fname stamp)
  ;; 同名备份已存在时追加 -N（冲突序号由 pdf-export-backup-name 的 i 承载）
  (let loop
    ((i 0))
    (with u
      (url-append (url-head fname)
        (system->url (pdf-export-backup-name fname stamp i))
      ) ;url-append
      (if (url-test? u "f") (loop (+ i 1)) u)
    ) ;with
  ) ;let
) ;define

(define (pdf-export-overwrite-message fname)
  ;; 短语整体走 translate（zh_CN 词典已登记），文件名另起一行（弹窗正文 WordWrap）
  (string-append (cork->utf8 (translate "File already exists, overwrite it?"))
    "\n「 "
    (url->system (url-tail fname))
    " 」"
  ) ;string-append
) ;define

(define (pdf-export-overwrite-confirmed? fname)
  ;; 通用确认弹窗（cpp-confirm-question）：「是」= buttons[0]，默认按钮居左、
  ;; Enter 触发；「否」= buttons[1]；Esc / QML 加载失败 cpp 返回 -1，均按「否」。
  (or (headless?)
    (== (cpp-confirm-question (pdf-export-overwrite-message fname)
          (list (translate "Yes") (translate "No"))
          #t
        ) ;cpp-confirm-question
      0
    ) ;==
  ) ;or
) ;define

(tm-define (export-confirm-overwrite fname)
  (:synopsis "Confirm overwriting existing file before export; rename old file as backup on yes"
  ) ;:synopsis
  ;; 导出目的地已有同名文件（6207）：弹通用确认弹窗——「是」为默认按钮居左、
  ;; 「否」居右、Esc 等同「否」。选「是」先把旧文件改名为「基名_时间戳.后缀」
  ;; （不是删除，原文件仍在），再返回 #t 继续导出；选「否」返回 #f，调用方中止
  ;; 本次导出。headless（自动化 / 无界面）无弹窗，按「是」处理，保持 headless
  ;; 测试「导出总能完成」的既有语义。
  (cond ((not (url-test? fname "f")) #t)
        ((not (pdf-export-overwrite-confirmed? fname)) #f)
        (else
          (system-move fname
            (pdf-export-backup-dest fname (date->string (current-date) "~Y~m~d_~H~M~S"))
          ) ;system-move
          ;; 改名失败（文件被占用等）时原路径仍在：中止导出，避免假成功后再报错 (#3274)
          (not (url-test? fname "f"))
        ) ;else
  ) ;cond
) ;tm-define

(tm-define (export-buffer-to-pdf fname . opts)
  (let* ((cur (current-buffer))
         (buf (buffer-new))
         (tmp-url (url-append (url-head cur) (string-append (uuid4) "." (url-suffix cur)))
         ) ;tmp-url
         (expand-slides (if (pair? opts) (car opts) (preference-on? "texmacs->pdf:expand slides"))
         ) ;expand-slides
         (keep-dark
           (if (and (pair? opts) (pair? (cdr opts))) (cadr opts) #f)
         ) ;keep-dark
        ) ;
    (buffer-copy cur buf)
    (buffer-rename buf tmp-url)
    (when (screens-buffer?)
      (buffer-set-master tmp-url cur)
      (switch-to-buffer tmp-url)
      (set-drd cur)
      (dynamic-make-slides expand-slides)
    ) ;when
    (switch-to-buffer tmp-url)
    (when (and (not keep-dark) (has-style-package? "dark"))
      (remove-style-package "dark")
    ) ;when
    ;; print-to-file 返回布尔：写入失败（如目标被占用）时为 #f
    (with ok (print-to-file fname) (switch-to-buffer cur) (buffer-close tmp-url) ok)
  ) ;let*
) ;tm-define

(define (open-exported-pdf fname)
  (when (and (not (headless?)) (== (url-suffix fname) "pdf") (url-test? fname "f"))
    (preview-file fname)
  ) ;when
) ;define

(define (notify-pdf-export-failed)
  (notify-now "Failed to export PDF")
) ;define

(tm-define (wrapped-print-to-file fname . opts)
  (when (export-confirm-overwrite fname)
    (save-buffer-save (current-buffer)
      (list)
      (string-append (url-suffix fname) "_export")
    ) ;save-buffer-save
    (if (apply export-buffer-to-pdf fname opts)
      (open-exported-pdf fname)
      (notify-pdf-export-failed)
    ) ;if
  ) ;when
) ;tm-define

(define (wrapped-print-to-pdf-embeded fname kind . opts)
  (when (export-confirm-overwrite fname)
    (save-buffer-save (current-buffer) (list) (string-append kind "_pdf_export"))
    (if (apply export-buffer-to-pdf fname opts)
      (begin
        (unless (attach-doc-to-exported-pdf fname)
          (notify-now (string-append "Fail to attach " kind " to pdf"))
        ) ;unless
        (open-exported-pdf fname)
      ) ;begin
      (notify-pdf-export-failed)
    ) ;if
  ) ;when
) ;define

(tm-define (wrapped-print-to-pdf-embeded-with-tm fname . opts)
  (unless (string=? (url-suffix fname) "pdf")
    (texmacs-error "Wrapped-print-to-pdf-embeded-with-tm" "fname is not a pdf")
  ) ;unless
  (apply wrapped-print-to-pdf-embeded fname "tm" opts)
) ;tm-define

(tm-define (wrapped-print-to-pdf-embeded-with-tmu fname . opts)
  (unless (string=? (url-suffix fname) "pdf")
    (texmacs-error "Wrapped-print-to-pdf-embeded-with-tmu" "fname is not a pdf")
  ) ;unless
  (apply wrapped-print-to-pdf-embeded fname "tmu" opts)
) ;tm-define

(define (propose-export-pdf-name embedded? master)
  ;; 导出 PDF 默认名：xxx.pdf；勾选嵌入源文档（tmu 附件）时为 xxx.tmu.pdf
  ;; （对齐旧「可编辑PDF」入口的 tmu.pdf 命名）。草稿文档（scratch buffer）
  ;; 的 url->unix 即草稿文件名（例如 draft_20260905_120000）；tmfs 云文档
  ;; 无本地文件名，取 buffer 标题。
  (let* ((name
           (if (url-rooted-tmfs? master)
             (cork->utf8 (buffer-get-title (current-buffer)))
             (url->unix master)
           ) ;if
         ) ;name
         (t (url->system (url-tail (system->url name))))
         (stem (cond ((== t "") "untitled")
                     ((string-ends? t ".tmu") (string-drop-right t 4))
                     ((string-ends? t ".stem") (string-drop-right t 5))
                     ((string-ends? t ".tm") (string-drop-right t 3))
                     ((string-ends? t ".pdf") (string-drop-right t 4))
                     (else t)
               ) ;cond
         ) ;stem
         (suffix (if embedded? ".tmu.pdf" ".pdf"))
        ) ;
    (string-append stem suffix)
  ) ;let*
) ;define

(tm-define (export-pdf-default-dir master)
  ;; 缺省导出目录（Issue #1269）：buffer 对应的 tmu 位于 texmacs_path 与
  ;; texmacs_home_path 之外时，导出到 tmu 所在目录；否则——内置/帮助文档
  ;; （位于安装或用户目录下），以及 scratch 草稿、tmfs 云文档（无本地
  ;; tmu 位置，草稿不落 no_name 暂存目录）——统一落 Documents/LiiiSTEM。
  (let ((doc-dir (url-append (get-documents-path) "LiiiSTEM")))
    (cond ((or (url-scratch? master) (url-rooted-tmfs? master)) doc-dir)
          ((or (url-descends? master (get-texmacs-path))
             (url-descends? master (get-texmacs-home-path))
           ) ;or
           doc-dir
          ) ;
          (else (url-head master))
    ) ;cond
  ) ;let
) ;tm-define

(define (export-pdf-ensure-suffix fname embed?)
  ;; 目的地兜底带 .pdf 或 .tmu.pdf 后缀：对话框 Browse 允许选任意文件名（原生保存对话框
  ;; 不强制类型），对齐旧 choose-file 按类型补后缀的语义。开启嵌入附件时兜底 .tmu.pdf。
  ;; 与 ExportPdf.qml 的 adjustPathSuffix 同一规则（QML 侧实时联动，此侧提交后兜底）。
  (let ((suffix (if embed? ".tmu.pdf" ".pdf")))
    (cond ((string-ends? fname suffix) fname)
          ((and embed? (string-ends? fname ".pdf"))
           (string-append (string-drop-right fname 4) suffix)
          ) ;
          (else (string-append fname suffix))
    ) ;cond
  ) ;let
) ;define

(tm-define (export-as-pdf)
  (:synopsis "Export as PDF, optionally embedding the source document")
  ;; QML 对话框收集导出目的地（完整路径含文件名，Browse 可改）与是否把源文档
  ;; 作为附件嵌入 PDF，以及是否展开幻灯片中的可折叠对象。确认时 cpp-export-pdf-dialog
  ;; 返回 (tuple (tuple "embed" ...) (tuple "expand-slides" ...) (tuple "path" ...))，
  ;; 若当前包含 dark 样式包，还包含 (tuple "keep-dark" ...)。
  ;; Cancel / 关闭返回空树。字段初值与 label 在此侧取好（label 已翻译）。
  (with result
    (with default-path
      ;; 缺省目的地：缺省目录 + 建议文件名。
      (let* ((master (buffer-get-master (current-buffer)))
             (dir (export-pdf-default-dir master))
             (name (propose-export-pdf-name #f master))
            ) ;
        (url->system (url-append dir (system->url name)))
      ) ;let*
      (cpp-export-pdf-dialog
        (stree->tree
          `(export-pdf-form (toggle ,(translate "Embed source document")
                              "embed"
                              "false")
             (toggle ,(translate "Expand foldable environments in single slide")
               "expand-slides"
               ,(if (preference-on? (pref-convert-pdf-expand-slides))
                  "true"
                  "false")
               ,(translate "When enabled, foldable environments are directly expanded on a single slide. When disabled, foldable environments are sequentially expanded across multiple slides."))
             ,@(if (has-style-package? "dark")
                 `((toggle ,(translate "Keep dark mode in exported PDF")
                     "keep-dark"
                     "false"))
                 '())
             (path ,(translate "Export to") "path" ,default-path))
        ) ;stree->tree
      ) ;cpp-export-pdf-dialog
    ) ;with
    ;; tree->stree 后每个 kv 为 (tuple key value)：cadr=key、caddr=value。
    (with r
      (cdr (tree->stree result))
      (if (null? r)
        (noop)
        ;; with 是单绑定宏（var val . body），两个绑定用 let*；扁平写法会把
        ;; 后续绑定名当 body 表达式求值（unbound variable）。
        (let* ((embed #f)
               ;; 对话框总是回传全部字段，初值仅是占位
               (expand-slides #f)
               (keep-dark #f)
               (fname "")
              ) ;
          (for-each
            (lambda (kv)
              (cond
               ((== (cadr kv) "embed") (set! embed (== (caddr kv) "true")))
               ((== (cadr kv) "expand-slides") (set! expand-slides (== (caddr kv) "true")))
               ((== (cadr kv) "keep-dark") (set! keep-dark (== (caddr kv) "true")))
               ((== (cadr kv) "path") (set! fname (caddr kv)))
              ) ;cond
            ) ;lambda
            r
          ) ;for-each
          (set! fname (export-pdf-ensure-suffix fname embed))
          (if embed
            (wrapped-print-to-pdf-embeded-with-tmu fname expand-slides keep-dark)
            (wrapped-print-to-file fname expand-slides keep-dark)
          ) ;if
        ) ;let*
      ) ;if
    ) ;with
  ) ;with
) ;tm-define

(tm-define (attach-doc-to-exported-pdf fname)
  (let* ((tem-url (buffer-new))
         (new-url (url-relative tem-url (url-basename fname)))
         (cur-url (current-buffer-url))
         (cur-tree (buffer-get cur-url))
         (linked-file (pdf-get-linked-file-paths cur-tree cur-url))
         (linked-file-with-main (array-url-append new-url linked-file))
         (new-tree (pdf-replace-linked-path cur-tree cur-url))
        ) ;
    (buffer-rename tem-url new-url)
    (buffer-copy cur-url new-url)
    ;; copy also attachments and auxiliary data
    (with-buffer cur-url
      (let* ((attl (list-attachments))
             (atts (map get-attachment attl))
             (auxl (list-auxiliaries))
             (auxs (map get-auxiliary auxl))
            ) ;
        (with-buffer new-url
          (for-each set-attachment attl atts)
          (for-each set-auxiliary auxl auxs)
        ) ;with-buffer
      ) ;let*
    ) ;with-buffer
    (buffer-save new-url)
    (pdf-make-attachments fname linked-file-with-main fname)
    (buffer-close new-url)
  ) ;let*
) ;tm-define

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Printing commands
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define (propose-postscript-name)
  (with name
    (propose-name-buffer)
    (cond ((string-ends? name ".tm") (string-append (string-drop-right name 3) ".ps"))
          ((string-ends? name ".tmu") (string-append (string-drop-right name 4) ".ps"))
          (else name)
    ) ;cond
  ) ;with
) ;define

(tm-property (print-to-file name)
  (:synopsis "Print to file")
  (:argument name print-file "File name")
  (:default name (propose-postscript-name))
) ;tm-property

(tm-property (print-pages first last)
  (:synopsis "Print page selection")
  (:argument first "First page")
  (:proposals first (list "1" ""))
  (:argument last "Last page")
  (:proposals last (list (number->string (get-page-count)) ""))
) ;tm-property

(tm-property (print-pages-to-file name first last)
  (:synopsis "Print page selection to file")
  (:argument name print-file "File name")
  (:default name (propose-postscript-name))
  (:argument first "First page")
  (:proposals first (list "1" ""))
  (:argument last "Last page")
  (:proposals last (list (number->string (get-page-count)) ""))
) ;tm-property

(tm-define (preview-file u)
  (if (get-boolean-preference "use external pdf viewer")
    (load-external u)
    (load-pdf-buffer u)
  ) ;if
) ;tm-define

(tm-define (preview-buffer)
  (:synopsis "For slides, only the current page is previewed. For regular documents, preview after exporting the whole document to PDF."
  ) ;:synopsis
  (let ((export-kind (string-append (if (supports-native-pdf?) "pdf" "ps") "_export")))
    (save-buffer-save (current-buffer) (list) export-kind)
  ) ;let
  (with-default-view
    (with file
      (url-glue (url-temp) (if (supports-native-pdf?) ".pdf" ".ps"))
      (print-to-file file)
      (preview-file file)
    ) ;with
  ) ;with-default-view
) ;tm-define

(tm-define (print-page-selection-to-file)
  (:synopsis "Print page selection to file")
  ;; QML 对话框收集路径 + 页码范围，一次提交；用户 OK 时 cpp-print-to-file-dialog
  ;; 返回 (tuple (tuple "name" <n>) (tuple "first" <f>) (tuple "last" <l>))，Cancel
  ;; / 关闭返回空树。字段初值在此侧取好（propose-postscript-name 建议文件名、
  ;; 页码范围默认 1..总页数），label 已翻译。
  (with result
    (cpp-print-to-file-dialog
      (stree->tree
        `(print-to-file-form (path ,(translate "File name:")
                               "name"
                               ,(propose-postscript-name))
           (number ,(translate "First page:") "first" "1")
           (number ,(translate "Last page:")
             "last"
             ,(number->string (get-page-count))))
      ) ;stree->tree
    ) ;cpp-print-to-file-dialog
    ;; tree->stree 后每个 kv 为 (tuple key value)：cadr=key、caddr=value。
    (with r
      (cdr (tree->stree result))
      (if (null? r)
        (noop)
        (with name
          ""
          first
          ""
          last
          ""
          (for-each
            (lambda (kv)
              (let ((k (cadr kv)) (v (caddr kv)))
                (cond ((== k "name") (set! name v))
                      ((== k "first") (set! first v))
                      ((== k "last") (set! last v))
                ) ;cond
              ) ;let
            ) ;lambda
            r
          ) ;for-each
          (print-pages-to-file name first last)
        ) ;with
      ) ;if
    ) ;with
  ) ;with
) ;tm-define
