#lang racket/base
;; Issue 9: `eq-hash-code` stays fast for many objects between collections
(require racket/include)
(define test-name "eq-hash-code-many")
(include "check.rktl")
(define n 400000)
(define boxes (for/vector #:length n ([i n]) (box i)))
(define codes (make-vector n #f))
(check-time "codes for 400,000 objects" 1000
            (for ([b (in-vector boxes)] [i (in-naturals)]) (vector-set! codes i (eq-hash-code b))))
(define (same-codes?) (for/and ([b (in-vector boxes)] [c (in-vector codes)]) (eqv? c (eq-hash-code b))))
(check "an object keeps its code" (same-codes?))
(collect-garbage 'minor)
(check "also after a minor collection" (same-codes?))
(collect-garbage)
(check "also after a major collection" (same-codes?))
(define seen (make-hasheqv))
(for ([c (in-vector codes)]) (hash-set! seen c #t))
(check-equal "codes are different" (hash-count seen) n)
;; threads that ask for codes of the same objects at once get the same ones
(define shared (for/vector #:length 100000 ([i 100000]) (box i)))
(define results
  (for/list ([t 4])
    (define v (make-vector 100000 #f))
    (cons v (thread #:pool 'own
                    (lambda () (for ([b (in-vector shared)] [i (in-naturals)]) (vector-set! v i (eq-hash-code b))))))))
(for ([r results]) (thread-wait (cdr r)))
(check "threads agree" (for/and ([r results]) (equal? (car r) (caar results))))
(finish)
