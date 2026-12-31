#lang racket/base
;; Measures what the patch for issue 125 changed. For before-after.rkt.
(require racket/contract racket/port)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

;; The same random choices each time
(define generator (make-pseudo-random-generator))
(parameterize ([current-pseudo-random-generator generator]) (random-seed 1))
(current-contract-pseudo-random-generator generator)
;; The output goes nowhere, so that a terminal is not what gets measured
(define proc
  (let loop ()
    (define v (contract-random-generate any/c 5))
    (if (eq? (object-name v) (quote random-any/c-generated-procedure)) v (loop))))
(define arguments (build-list (procedure-arity proc) values))
(define (call) (call-with-values (lambda () (apply proc arguments)) void))
(define nowhere (open-output-nowhere))
(measure "call a procedure generated for any/c" 20000 (parameterize ([current-output-port nowhere]) (call)))
