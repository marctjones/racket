#lang racket/base
;; Issue 124: a lazily checked treelist forgot which elements to check when it was appended to another.
(require racket/contract racket/treelist "check.rkt")
(define (lazy . l) (contract (treelist/c integer? #:lazy? #t #:flat? #f) (list->treelist l) 'pos 'neg))
(define (get before after i)
  (with-handlers ([exn:fail:contract:blame? (lambda (e) 'blame)]
                  [exn:fail? exn-message])
    (treelist-ref (treelist-append (list->treelist before) (apply lazy after)) i)))
(check-equal "a longer list in front" (get '(x y z) '(9) 3) 9)
(check-equal "a shorter list in front: the wrong element is found" (get '(x) '("bad" 2 3) 1) 'blame)
(check-equal "elements in front are not checked" (get '(x y z) '(9) 0) 'x)
(check "one wrong element, for lists of all lengths up to 5"
       (for*/and ([before (in-range 6)] [after (in-range 1 6)] [bad (in-range after)] [i (in-range (+ before after))])
         (equal? (get (for/list ([k before]) 'x) (for/list ([k after]) (if (= k bad) "bad" k)) i)
                 (cond [(< i before) 'x] [(= i (+ before bad)) 'blame] [else (- i before)]))))
(finish)
