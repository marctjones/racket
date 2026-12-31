#lang racket/base
;; Issue 283: small faults in or/c, and/c, case->, parametric->/c and make-contract.
(require racket/contract racket/contract/combinator racket/math "check.rkt")
(define-syntax-rule (same what e want) (check-equal what (raised (lambda () e)) (list want)))
;; first-or/c against or/c
(define i1 (-> integer? integer?)) (define i2 (-> integer? integer? string?)) (define i3 (-> integer? integer? integer?))
(same "first-or/c stronger than or/c" (contract-stronger? (first-or/c i1 i2) (or/c i1 i3)) #f)
(same "first-or/c equivalent to or/c" (contract-equivalent? (first-or/c i1 i2) (or/c i1 i3)) #f)
(same "or/c stronger than first-or/c" (contract-stronger? (or/c i1 i3) (first-or/c i1 i2)) #f)
(same "the same first-or/c" (contract-stronger? (first-or/c i1 i2) (first-or/c i1 i2)) #t)
;; #:equivalent
(define (yes a b) #t)
(same "make-flat-contract" (contract-equivalent? (make-flat-contract #:name 'x #:first-order integer? #:equivalent yes) integer?) #t)
(same "make-chaperone-contract"
      (contract-equivalent? (make-chaperone-contract #:name 'x #:first-order integer? #:late-neg-projection (lambda (b) (lambda (v n) v)) #:equivalent yes) integer?) #t)
(same "make-contract" (contract-equivalent? (make-contract #:name 'x #:late-neg-projection (lambda (b) (lambda (v n) v)) #:equivalent yes) integer?) #t)
(same "make-flat-contract without #:equivalent" (contract-equivalent? (make-flat-contract #:name 'x #:first-order integer?) integer?) #f)
;; and/c with infinite bounds
(for* ([i (list natural? exact-nonnegative-integer? exact-positive-integer? exact-integer?)]
       [b (list (>=/c +inf.0) (<=/c -inf.0) (>=/c -inf.0) (<=/c +inf.0) (between/c 2 +inf.0))] [flip '(#f #t)])
  (define c (raised (lambda () (if flip (and/c b i) (and/c i b)))))
  (check (format "~a and ~a~a" (object-name i) (contract-name b) (if flip ", swapped" ""))
         (and (pair? c) (for/and ([v '(-3 0 1 2 5 2.0 +inf.0 x)])
                          (equal? ((flat-contract-predicate (car c)) v)
                                  (and (i v) ((flat-contract-predicate b) v)))))))
;; parametric->/c
(same "parametric->/c with a predicate as its body" (procedure? (contract (parametric->/c [a] procedure?) add1 'pos 'neg)) #t)
(same "and a call" ((contract (parametric->/c [a] procedure?) add1 'pos 'neg) 1) 2)
(check "parametric->/c with a wrong body blames"
       (regexp-match? #rx"promised: integer[?]" (let ([r (raised (lambda () ((contract (parametric->/c [a] integer?) add1 'pos 'neg) 1)))]) (if (string? r) r ""))))
(same "a -> body" ((contract (parametric->/c [a] (-> a a)) values 'pos 'neg) 1) 1)
;; case-> and keywords
(define any-kw (make-keyword-procedure (lambda (k v . a) 1)))
(check "case-> blames the caller for a keyword"
       (regexp-match? #rx"blaming: neg" (raised (lambda () ((contract (case-> (-> integer? integer?)) any-kw 'pos 'neg) 1 #:x 2)))))
;; the message about a mandatory keyword
(check "the keyword and the function in the message"
       (regexp-match? #rx"optionally accepts the keyword #:k [(]this one is mandatory[)]\n  produced: #<procedure"
                      (raised (lambda () (contract (->* () (#:k integer?) any) (lambda (#:k k) 1) 'pos 'neg)))))
(finish)
