;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;
;; MODULE      : tm-print-test.scm
;; DESCRIPTION : PDF 导出覆盖确认、备份文件名及导出后自动打开行为。
;; COPYRIGHT   : (C) 2026 Mogan STEM
;;
;; USAGE
;;   xmake b stem
;;   xmake r tm-print-test
;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(import (liii check))

(check-set-mode! 'report-failed)

(load "./TeXmacs/progs/texmacs/texmacs/tm-print.scm")

;; 备份名：基名_时间戳.后缀，路径目录部分剔除

(define (test-backup-name-pdf)
  (check (pdf-export-backup-name "/tmp/exports/foo.pdf" "20260928_153000" 0)
    =>
    "foo_20260928_153000.pdf"
  ) ;check
) ;define

;; 嵌入附件的双后缀（.tmu.pdf）：时间戳插在最后一个后缀之前，保持 .pdf 后缀完整

(define (test-backup-name-tmu-pdf)
  (check (pdf-export-backup-name "/tmp/foo.tmu.pdf" "20260928_153000" 0)
    =>
    "foo.tmu_20260928_153000.pdf"
  ) ;check
) ;define

;; 同名备份冲突时追加 -N（对齐 scratch 草稿的唯一化规则），0 不带序号

(define (test-backup-name-collision-index)
  (check (pdf-export-backup-name "foo.pdf" "20260928_153000" 2)
    =>
    "foo_20260928_153000-2.pdf"
  ) ;check
) ;define

;; 无后缀防御：直接追加时间戳，不吞基名末字符

(define (test-backup-name-no-suffix)
  (check (pdf-export-backup-name "foo" "20260928_153000" 0)
    =>
    "foo_20260928_153000"
  ) ;check
) ;define

;; 备份目的地：保留原目录（覆盖含空格路径），无冲突时不加序号

(define (test-backup-dest-keeps-dir)
  (check (url->system (pdf-export-backup-dest "/tmp/a b/foo.pdf" "99991231_235959"))
    =>
    "/tmp/a b/foo_99991231_235959.pdf"
  ) ;check
) ;define

;; headless 覆盖语义（6207）：无弹窗按「是」处理——旧文件改名为
;; 「基名_时间戳.pdf」留在原目录（内容不丢），原路径让位给新导出

(define (test-export-confirm-overwrite-headless)
  (with t
    (url-temp)
    (with u
      (url-glue t ".pdf")
      (string-save "old content" u)
      (check (url-test? u "f") => #t)
      (check (export-confirm-overwrite u) => #t)
      (check (url-test? u "f") => #f)
      (with backups
        (url-read-directory (url-head u)
          (string-append (url->string (url-tail t)) "_*")
        ) ;url-read-directory
        (check (length backups) => 1)
        (check (string-load (car backups)) => "old content")
        (for-each url-remove backups)
      ) ;with
    ) ;with
  ) ;with
) ;define

;; Issue #3274：目标文件改名失败（如被占用）时中止覆盖，避免假成功后再报错

(define (test-export-confirm-overwrite-move-fails)
  (if (os-windows?)
    (noop)
    (let* ((dir (url-temp))
           (u (url-append dir (system->url "locked.pdf")))
           (probe (url-append dir (system->url "probe")))
          ) ;
      (system-mkdir dir)
      (string-save "old content" u)
      ;; 目录不可写 → rename 失败，原路径仍在
      (system-1 "chmod a-w" dir)
      ;; root 仍可写入不可写目录，此时改名不会失败，跳过断言以免 CI 误报
      (string-save "x" probe)
      (if (url-test? probe "f")
        (noop)
        (begin
          (check (export-confirm-overwrite u) => #f)
          (check (url-test? u "f") => #t)
        ) ;begin
      ) ;if
      (system-1 "chmod u+w" dir)
      (if (url-test? probe "f") (url-remove probe))
      (url-remove u)
      (system-rmdir dir)
    ) ;let*
  ) ;if
) ;define

(define (test-open-exported-pdf)
  (let* ((base (url-temp))
         (pdf (url-glue base ".pdf"))
         (embedded (url-glue base ".tmu.pdf"))
         (ps (url-glue base ".ps"))
         (headless #f)
         (external #f)
         (overwrite #t)
         (export-ok #t)
         (events '())
        ) ;
    (define (record event u)
      (set! events (cons (list event u) events))
    ) ;define
    (define (run-export export u)
      (set! events '())
      (export u)
      (reverse events)
    ) ;define
    (let-temporarily
     ((headless? (lambda () headless))
      (get-boolean-preference
        (lambda (key) (and external (== key (pref-use-external-pdf-viewer))))
      ) ;get-boolean-preference
      (user-simple-confirm (lambda args (record 'prompt (car args))))
      (load-pdf-buffer (lambda (u) (record 'internal u)))
      (load-external (lambda (u) (record 'external u)))
      (notify-now (lambda (msg) (record 'notify msg)))
     ) ;
     (load "./TeXmacs/progs/texmacs/texmacs/tm-print.scm")
     (let-temporarily
      ((export-confirm-overwrite (lambda (u) overwrite))
       (save-buffer-save (lambda args #t))
       (export-buffer-to-pdf (lambda (u . opts) (record 'export u) export-ok))
       (attach-doc-to-exported-pdf (lambda (u) (record 'attach u) #t))
      ) ;
      (check (run-export wrapped-print-to-file pdf) => `((export ,pdf)))
      (for-each (lambda (u) (string-save "output" u)) (list pdf embedded ps))
      (check (run-export wrapped-print-to-file pdf)
        =>
        `((export ,pdf) (internal ,pdf))
      ) ;check
      (check (run-export wrapped-print-to-pdf-embeded-with-tmu embedded)
        =>
        `((export ,embedded) (attach ,embedded) (internal ,embedded))
      ) ;check
      (set! external #t)
      (check (run-export wrapped-print-to-file pdf)
        =>
        `((export ,pdf) (external ,pdf))
      ) ;check
      (check (run-export wrapped-print-to-file ps) => `((export ,ps)))
      (set! headless #t)
      (check (run-export wrapped-print-to-file pdf) => `((export ,pdf)))
      (set! headless #f)
      (set! overwrite #f)
      (check (run-export wrapped-print-to-file pdf) => '())
      (check (run-export wrapped-print-to-pdf-embeded-with-tmu embedded) => '())
      ;; 导出失败：不打开旧 PDF，只通知失败（#3274）
      (set! overwrite #t)
      (set! export-ok #f)
      (check (run-export wrapped-print-to-file pdf)
        =>
        `((export ,pdf) (notify "Failed to export PDF"))
      ) ;check
      (check (run-export wrapped-print-to-pdf-embeded-with-tmu embedded)
        =>
        `((export ,embedded) (notify "Failed to export PDF"))
      ) ;check
      (for-each url-remove (list pdf embedded ps))
     ) ;let-temporarily
    ) ;let-temporarily
  ) ;let*
) ;define

(tm-define (regtest-tm-print)
  (test-backup-name-pdf)
  (test-backup-name-tmu-pdf)
  (test-backup-name-collision-index)
  (test-backup-name-no-suffix)
  (test-backup-dest-keeps-dir)
  (test-export-confirm-overwrite-headless)
  (test-export-confirm-overwrite-move-fails)
  (test-open-exported-pdf)
  (check-report)
) ;tm-define
