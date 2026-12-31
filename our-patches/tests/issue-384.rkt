#lang racket/base
;; Issue 384: opt/c said that an or/c with an impersonator branch is a chaperone contract.
(require racket/contract "check.rkt")
(define-syntax-rule (is what e want) (check-equal what (raised (lambda () e)) (list want)))
(define-syntax-rule (refused what e rx) (check what (let ([m (raised (lambda () e))]) (and (string? m) (regexp-match? rx m)))))
;; compiles and runs a module; the last expression is the result
(define (module-result . body)
  (parameterize ([current-namespace (make-base-namespace)])
    (raised (lambda () (eval `(module m racket (provide result) ,@body)) (dynamic-require (quote (quote m)) (quote result))))))
(define imp
  (make-contract #:name 'imp #:first-order box?
                 #:late-neg-projection
                 (λ (b) (λ (v n) (impersonate-box v (λ (b x) (list x)) (λ (b x) x))))))
(struct s (f))
(define last-one (opt/c (or/c integer? (-> integer? integer?) imp)))
(check-equal "impersonator branch last" (chaperone-contract? last-one) #f)
(check-equal "impersonator branch first" (chaperone-contract? (opt/c (or/c integer? imp (-> integer? integer?)))) #f)
(check-equal "three branches" (chaperone-contract? (opt/c (or/c (-> integer? integer?) (vectorof integer?) imp))) #f)
(check-equal "all chaperones" (chaperone-contract? (opt/c (or/c integer? (-> integer? integer?) (vectorof integer?)))) #t)
(is "as the range of a function"
    (unbox ((contract (opt/c (-> integer? (or/c integer? (-> integer? integer?) imp))) (λ (x) (box 1)) 'pos 'neg) 1)) '(1))
(refused "struct/c refuses it, as without opt/c" (struct/c s last-one) #rx"chaperone-contract[?]")
(finish)
