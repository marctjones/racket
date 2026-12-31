#lang racket/base
;; Measures compiling, for issue 116: expanding and compiling a module of Racket's own to machine code,
;; and writing the result. For before-after.rkt.
(require file/sha1)
(define file (collection-file-path "list.rkt" "racket"))
(define-values (dir name _) (split-path file))
(define stx
  (parameterize ([read-accept-reader #t] [read-accept-lang #t])
    (call-with-input-file file
      (lambda (in) (port-count-lines! in) (read-syntax name in)))))
(define ns (make-base-namespace))
(define (compile-it)
  (define out (open-output-bytes))
  (parameterize ([current-namespace ns] [current-load-relative-directory dir]
                 [current-module-declare-name (make-resolved-module-path 'measured)])
    (write (compile (namespace-syntax-introduce stx)) out))
  (get-output-bytes out))
(define code (compile-it))
(collect-garbage)
(define n 15)
(define t (current-inexact-milliseconds))
(for ([i (in-range n)]) (compile-it))
(printf "compile racket/list\t~a\tms\n" (/ (- (current-inexact-milliseconds) t) n))
(printf "size of the compiled code\t~a\tbytes\n" (bytes-length code))
(eprintf "sha1 ~a\n" (sha1 (open-input-bytes code)))
