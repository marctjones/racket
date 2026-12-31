#lang racket/base
;; Issue 420: a failure inside a prefab struct pattern gave an internal error or the wrong term.
(require syntax/parse (for-syntax racket/base) "check.rkt")
(define-syntax-rule (is what e want) (check-equal what (raised (lambda () e)) (list want)))
(define-syntax-rule (refused what e rx) (check what (let ([m (raised (lambda () e))]) (and (string? m) (regexp-match? rx m)))))
;; compiles and runs a module; the last expression is the result
(define (module-result . body)
  (parameterize ([current-namespace (make-base-namespace)])
    (raised (lambda () (eval `(module m racket (provide result) ,@body)) (dynamic-require (quote (quote m)) (quote result))))))
(define-syntax-rule (fails what form pat rx at)
  (check-equal what
    (with-handlers ([exn:fail:syntax? (lambda (e) (list (regexp-match? rx (exn-message e)) (syntax->datum (car (exn:fail:syntax-exprs e)))))]
                    [exn:fail? (lambda (e) (exn-message e))])
      (syntax-parse #'form [pat 'ok]))
    (list #t 'at)))
(fails "the second field" #s(k a 1) #s(k x:id y:str) #rx"expected string" 1)
(fails "in a list in a field" #s(k (a 1)) #s(k (x:id y:str)) #rx"expected string" 1)
(fails "a literal" #s(k b) #s(k "s") #rx"literal \"s\"" b)
(fails "a struct in a list" (1 #s(k a 1)) (_ #s(k x:id y:str)) #rx"expected string" 1)
(fails "a struct in a struct" #s(k #s(j 1)) #s(k #s(j x:id)) #rx"expected identifier" 1)
(fails "a repeated field" #s(k 1 2 a) #s(k x:nat ...) #rx"expected exact-nonnegative-integer" a)
(check-equal "a match" (syntax-parse #'#s(k a 1) [#s(k x:id y:nat) (syntax->datum #'(x y))]) '(a 1))
(finish)
