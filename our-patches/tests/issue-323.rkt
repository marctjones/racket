#lang racket/base
;; Issue 323: small faults in contract comparison, coercion, exercise and messages.
(require racket/contract racket/contract/combinator racket/class "check.rkt")
(define-syntax-rule (same what e want) (check-equal what (raised (lambda () e)) (list want)))
(define-syntax-rule (says what rx e) (check what (let ([r (raised (lambda () e))]) (and (string? r) (regexp-match? rx r)))))
(for ([c (list (between/c 0 5) real? (>=/c 5) (or/c string? (between/c 0 5)))])
  (same (format "a complex number against ~a" (contract-name c)) (contract-stronger? 1+2i c) #f))
(same "a real number against a range" (contract-stronger? 3 (between/c 0 5)) #t)
(says "coerce-flat-contracts, the second is bad" #rx"^me: contract violation\n  expected: flat-contract[?]\n  given: [(]?#?.*-> integer"
      (coerce-flat-contracts 'me (list integer? (-> integer? integer?))))
(says "coerce-flat-contracts, the first is bad" #rx"^me: contract violation\n  expected: flat-contract[?]\n  given: [^(]*[(]-> integer[?] integer[?][)]>?\n"
      (coerce-flat-contracts 'me (list (-> integer? integer?) integer?)))
(define called #f)
(same "contract-exercise, ->i with two keywords"
      (begin (contract-exercise (contract (->i ([x integer?] #:b [b integer?] #:a [a string?]) [r integer?])
                                          (lambda (x #:b b #:a a) (set! called (and (integer? b) (string? a))) 1) 'p 'n))
             called) #t)
(same "contract-exercise, a keyword argument that can't be made"
      (void? (contract-exercise (contract (->i ([x integer?] #:k [k (lambda (x) #f)]) [r integer?]) (lambda (x #:k k) 1) 'p 'n))) #t)
(says "the arity of a method leaves out the object" #rx"accepts: 0 "
      (contract (object/c [m (->m integer? integer?)]) (new (class object% (super-new) (define/public (m) 1))) 'pos 'neg))
(says "a method with rest arguments in a case-lambda" #rx"accepts: 1, or arbitrarily many more|accepts: [^\n]*arbitrarily many"
      (contract (object/c [m (->m integer? integer?)])
                (new (class object% (super-new) (public m) (define m (case-lambda [() 1] [(a b . c) 2])))) 'pos 'neg))
(define blame #f)
(void (contract (make-contract #:name 'c #:late-neg-projection (lambda (b) (set! blame b) (lambda (v n) v))) 1 'pos 'neg))
(says "raise-blame-error refuses a bad format list" #rx"^raise-blame-error: contract violation" (raise-blame-error blame 5 '(expected: 5 "x")))
(says "and takes a good one" #rx"promised: x" (raise-blame-error blame 5 '(expected: "x")))
(define ns (make-base-namespace))
(define (ev e) (parameterize ([current-namespace ns]) (namespace-require 'racket/contract) (eval e)))
(says "recursive-contract, a late #:flat" #rx"#:flat keyword must appear" (ev '(recursive-contract integer? #:list-contract? #:flat)))
(says "recursive-contract, an unknown keyword" #rx"unknown keyword" (ev '(recursive-contract integer? #:flat #:other)))
(says "contract-random-generate, a bad third argument" #rx"contract-random-generate: contract violation.*given: 'bad" (contract-random-generate integer? 5 'bad))
(says "class-unseal, a bad key" #rx"^class-unseal: contract violation\n  expected: symbol[?]\n  given: \"notsym\"" (class-unseal object% "notsym" void))
(says "class-unseal, not a class" #rx"^class-unseal: contract violation\n  expected: class[?]\n  given: 5" (class-unseal 5 'key void))
(define-contract-struct kons (hd tl))
(says "the selector of define-contract-struct" #rx"^kons-hd: contract violation\n  expected: kons[?]\n  given: 5" (kons-hd 5))
(finish)
