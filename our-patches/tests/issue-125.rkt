#lang racket/base
;; Issue 125, the point about left-over debugging output: a procedure generated for any/c printed when it was called.
(require racket/contract "check.rkt")
(define procs
  (for*/list ([i (in-range 500)]
              [v (in-value (contract-random-generate any/c 5))]
              #:when (eq? (object-name v) 'random-any/c-generated-procedure))
    v))
(check "some procedures are generated" (pair? procs))
(define o (open-output-string))
(parameterize ([current-output-port o])
  (for ([proc (in-list procs)])
    (call-with-values (lambda () (apply proc (build-list (procedure-arity proc) values))) void)))
(check-equal "calling them prints nothing" (get-output-string o) "")
(finish)
