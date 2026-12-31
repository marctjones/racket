#lang racket/base
(require pkg/lib
         racket/file
         rackunit)

;; Creating a package as a directory must not delete its source

(module+ test
  (define dir (make-temporary-file "create-dir~a" 'directory))
  (define src (build-path dir "p"))
  (define kept (list (build-path src "info.rkt") (build-path src "sub" "data")))
  (define (put file str)
    (make-parent-directory* file)
    (call-with-output-file file #:exists 'truncate (lambda (o) (write-string str o))))
  (put (car kept) "#lang info\n")
  (put (cadr kept) "data")
  (define (create #:dest [dest #f] #:mode [mode 'as-is])
    (pkg-create 'dir src #:dest dest #:mode mode #:quiet? #t))
  (define (check-refused #:dest [dest #f] #:mode [mode 'as-is])
    (check-exn #rx"overlaps" (lambda () (create #:dest dest #:mode mode)))
    (check-equal? (find-files file-exists? src) kept))
  (parameterize ([current-directory dir])
    (check-refused)
    (check-refused #:dest dir)
    (check-refused #:dest dir #:mode 'source)
    (check-refused #:dest (build-path src "sub"))
    (put (build-path dir "out" "p" "old") "old")
    (create #:dest (build-path dir "out"))
    (check-equal? (find-files file-exists? (build-path dir "out" "p"))
                  (list (build-path dir "out" "p" "info.rkt") (build-path dir "out" "p" "sub" "data")))
    (check-equal? (find-files file-exists? src) kept))
  (delete-directory/files dir))
