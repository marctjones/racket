#lang racket/base
;; Issue 282: opt/c with struct/dc gave an internal error, or a message without the name of the struct.
(require racket/contract "check.rkt")
(struct p (a b))
(define flat (opt/c (struct/dc p [a integer?] [b string?])))
(define higher (opt/c (struct/dc p [a integer?] [b (-> string? string?)])))
(for ([c (list flat higher)] [name '("flat fields" "a function in a field")])
  (define m (raised (lambda () (contract c 'a 'pos 'neg))))
  (check (format "~a: a contract violation" name) (and (string? m) (regexp-match? #rx"broke its own contract|contract violation" m)))
  (check (format "~a: names the struct" name) (and (string? m) (regexp-match? #rx"a struct of type p\n" m)))
  (check (format "~a: blames the right side" name) (and (string? m) (regexp-match? #rx"blaming: pos" m))))
(check "a good value" (p? (contract flat (p 1 "") 'pos 'neg)))
(check "a wrong field" (string? (raised (lambda () (contract flat (p 1 2) 'pos 'neg)))))
(finish)
