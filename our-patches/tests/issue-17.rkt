#lang racket/base
;; Issue 17: treelist-add after treelist-insert or treelist-append returned a broken list.
(require racket/treelist racket/list "check.rkt")
;; the first check reads outside a vector in an unpatched build, so the result varies
(define j (treelist-append (for/treelist ([i 1040]) i) (for/treelist ([i 926]) (+ 1040 i))))
(define k (for/fold ([t j]) ([i 67]) (treelist-add t (+ 1966 i))))
(check "append, then add 67 elements"
       (for/and ([i 2033]) (equal? i (treelist-ref k i))))
(define a (treelist-insert (for/treelist ([i 953]) i) 476 'x))
(define b (for/fold ([t a]) ([i 40]) (treelist-add t (+ 1000 i))))
(check-equal "insert, then add 40 elements"
             (for/list ([i (in-range 954 994)]) (treelist-ref b i)) (range 1000 1040))

;; Random operations against a plain list. Taking and dropping are left out, since they had faults of
;; their own (issues 1 and 18); tests/random.rkt has them all.
(random-seed 20261231)
(define (random-size) (case (random 4) [(0) (random 40)] [(1) (random 200)] [(2) (random 1200)] [else (random 3500)]))
(define (step l t)
  (define i (random (add1 (length l))))
  (case (random 7)
    [(0 1 2) (define x (range (random-size))) (values (append l x) (treelist-append t (list->treelist x)))]
    [(3) (define x (range (random-size))) (values (append x l) (treelist-append (list->treelist x) t))]
    [(4) (values (append (take l i) '(x) (drop l i)) (treelist-insert t i 'x))]
    [(5) (define x (range (random 70))) (values (append l x) (for/fold ([t t]) ([e x]) (treelist-add t e)))]
    [else (define x (range (random 70))) (values (append (reverse x) l) (for/fold ([t t]) ([e x]) (treelist-cons t e)))]))
(define wrong
  (for/sum ([round 400])
    (define l0 (range (random-size)))
    (let loop ([n 12] [l l0] [t (list->treelist l0)])
      (cond
        [(zero? n) 0]
        [else
         (define-values (l2 t2) (step l t))
         (if (and (= (length l2) (treelist-length t2))
                  (for/and ([e (in-list l2)] [i (in-naturals)]) (equal? e (treelist-ref t2 i))))
             (loop (sub1 n) l2 t2)
             1)]))))
(check-equal "400 random sequences of 12 operations: wrong ones" wrong 0)
(finish)
