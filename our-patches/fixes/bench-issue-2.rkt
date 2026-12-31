#lang racket/base
;; Measures what the patch for issue 2 changed: shutting down custodians. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define (shutdown make-thread)
  (define c (make-custodian))
  (parameterize ([current-custodian c]) (make-thread))
  (custodian-shutdown-all c))
(measure "custodian with nothing in it" 100000 (shutdown void))
(measure "custodian with 10 threads" 5000 (shutdown (lambda () (for ([i 10]) (thread (lambda () (sync never-evt)))))))
(measure "custodian with 5 custodians in it" 20000 (shutdown (lambda () (for ([i 5]) (make-custodian)))))
(measure "custodian with a parallel thread that computes" 300
         (shutdown (lambda () (thread #:pool 'own (lambda () (let loop ([i 0]) (loop (add1 i))))))))
