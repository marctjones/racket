#lang racket/base
;; Issue 275: a direct call skipped the #:rest contract when optional arguments were left out.
(module lib racket/base
  (require racket/contract)
  (define (h [b 1] . r) (list b r))
  (define (g a [b 1] . r) (list a b r))
  (define (f [a 1] #:k [k 2] . r) (list a k r))
  (define (n . r) r)
  (define (m a . r) (cons a r))
  (define ints (non-empty-listof integer?))
  (provide (contract-out [h (->* () (integer?) #:rest ints any)]
                         [g (->* (integer?) (integer?) #:rest ints any)]
                         [f (->* () (integer? #:k integer?) #:rest ints any)]
                         [n (->* () #:rest ints any)]
                         [m (->* (integer?) #:rest ints list?)]
                         [rename h ok (->* () (integer?) #:rest (listof integer?) any)]
                         [rename f okf (->* () (integer? #:k integer?) #:rest (listof integer?) any)])))
(require 'lib "check.rkt" racket/contract/base)
(define-syntax-rule (refused e)
  (check (format "refused: ~s" 'e)
         (regexp-match? #rx"contract violation" (let ([r (raised (lambda () e))]) (if (string? r) r "")))))
(refused (h)) (refused ((values h))) (refused (h 1))
(refused (g 1)) (refused (g 1 2)) (refused ((values g) 1))
(refused (f)) (refused (f 1)) (refused (f #:k 3)) (refused (f 1 #:k 3)) (refused ((values f)))
(refused (n)) (refused (m 1)) (refused (h 1 'x)) (refused (f 1 'x))
(check-equal "h" (h 1 2) '(1 (2)))
(check-equal "g" (g 1 2 3 4) '(1 2 (3 4)))
(check-equal "f" (f 1 2 #:k 5) '(1 5 (2)))
(check-equal "m" (m 1 2) '(1 2))
(check-equal "an empty rest list is fine if the contract says so" (list (ok) (ok 2) (ok 2 3)) '((1 ()) (2 ()) (2 (3))))
(check-equal "with keywords" (list (okf) (okf 2) (okf 2 3) (okf #:k 7)) '((1 2 ()) (2 2 ()) (2 2 (3)) (1 7 ())))
(finish)
