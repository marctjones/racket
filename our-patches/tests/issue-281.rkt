#lang racket/base
;; Issue 281: an impersonator contract on rest arguments failed with "non-chaperone result".
(require racket/contract "check.rkt")
(define a (new-∀/c 'a))
(define (try name c . args)
  (define r (raised (lambda () (apply (contract c (lambda x (map (lambda (y) y) x)) 'p 'n) args))))
  (check (if (pair? r) name (format "~a: ~a" name (short r))) (pair? r)))
(try "->* with #:rest" (->* (integer?) #:rest (listof a) any) 1 (box 2) (box 3))
(try "-> with ..." (-> integer? a ... any) 1 (box 2))
(try "->* with a result" (->* (integer?) #:rest (listof a) list?) 1 (box 2))
(define poly (contract (->* (integer?) #:rest (listof a) a) (lambda (n . x) (car x)) 'p 'n))
(check-equal "the value comes back" (raised (lambda () (unbox (poly 1 (box 2))))) '(2))
(define leak (contract (->* (integer?) #:rest (listof a) any) (lambda (n . x) (box? (car x))) 'p 'n))
(check-equal "the function can't see inside" (raised (lambda () (leak 1 (box 2)))) '(#f))
(check "the contract is an impersonator contract"
       (and (impersonator-contract? (->* (integer?) #:rest (listof a) any))
            (impersonator-contract? (-> integer? a ... any))))
(check "others still are chaperone contracts"
       (and (chaperone-contract? (->* (integer?) #:rest (listof integer?) any))
            (chaperone-contract? (->* (integer?) #:rest (listof (-> integer? integer?)) any))
            (chaperone-contract? (-> integer? any))))
(finish)
