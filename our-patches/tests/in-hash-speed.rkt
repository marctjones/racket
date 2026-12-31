#lang racket/base
;; Issue 70: `in-hash` is about as fast as the specific form, and `in-mutable-hash` takes no lock at each step
(require racket/include)
(define test-name "in-hash-speed")
(include "check.rktl")
(define imm (for/hasheqv ([i 10000]) (values i i)))
(define mut (make-hasheqv)) (for ([i 10000]) (hash-set! mut i i))
(define (best f) (for/fold ([t +inf.0]) ([i 9])
                   (define s (current-inexact-milliseconds))
                   (for ([i 20]) (f))
                   (min t (- (current-inexact-milliseconds) s))))
(define ref (best (lambda () (for ([(k v) (in-immutable-hash imm)]) (void k v)))))
(define (ratio what t) (check (format "~a takes ~a times as long as in-immutable-hash" what (real->decimal-string (/ t ref) 1)) (< (/ t ref) 2.0)))
(ratio "in-hash, immutable" (best (lambda () (for ([(k v) (in-hash imm)]) (void k v)))))
(ratio "in-hash, mutable" (best (lambda () (for ([(k v) (in-hash mut)]) (void k v)))))
;; every form, on every kind of table
(define (fill make n) (define h (make)) (for ([i n]) (hash-set! h i (- i))) h)
(define (sum-all h)
  (list (for/sum ([(k v) (in-hash h)]) (* k v)) (for/sum ([k (in-hash-keys h)]) k)
        (for/sum ([v (in-hash-values h)]) v) (for/sum ([p (in-hash-pairs h)]) (* (car p) (cdr p)))
        (for/sum ([(k v) (in-hash h #f)]) (* k v)) (for/sum ([k (in-hash-keys h #f)]) k)
        (for/sum ([(k v) h]) (* k v)) (for/sum ([(k v) (values (in-hash h))]) (* k v))))
(for* ([n '(0 1 5 100 1000)]
       [h (list (for/hash ([i n]) (values i (- i))) (for/hasheq ([i n]) (values i (- i))) (for/hasheqv ([i n]) (values i (- i)))
                (for/hashalw ([i n]) (values i (- i)))
                (fill make-hash n) (fill make-hasheq n) (fill make-weak-hasheqv n) (fill make-ephemeron-hasheqv n))]
       [w (list values
                (lambda (h) (chaperone-hash h (lambda (h k) (values k (lambda (h k v) v))) (lambda (h k v) (values k v)) (lambda (h k) k) (lambda (h k) k))))])
  (define sq (- (for/sum ([i n]) (* i i)))) (define s (for/sum ([i n]) i))
  (check-equal (format "~a entries" n) (sum-all (w h)) (list sq s (- s) sq sq s sq sq)))
;; the order is that of positions, as it always was for `in-hash`
(for* ([n '(1 5 40 1000 20000)] [h (list (for/hash ([i n]) (values (format "k~a" i) i)) (for/hasheqv ([i n]) (values (* i 37) i)))])
  (define keys (let loop ([p (hash-iterate-first h)]) (if p (cons (hash-iterate-key h p) (loop (hash-iterate-next h p))) '())))
  (check-equal "order of in-hash" (for/list ([(k v) (in-hash h)]) k) keys)
  (check-equal "order of in-immutable-hash" (for/list ([(k v) (in-immutable-hash h)]) k) keys))
(struct key (n) #:property prop:equal+hash (list (lambda (a b e) (= (key-n a) (key-n b))) (lambda (a h) 1) (lambda (a h) 1)))
(check-equal "keys with the same code" (for/sum ([(k v) (in-hash (for/hash ([i 50]) (values (key i) i)))]) v) 1225)
;; a table can change during the loop
(define h (fill make-hasheqv 1000))
(for ([k (in-hash-keys h)]) (hash-remove! h k))
(check-equal "all removed" (hash-count h) 0)
(define h2 (fill make-hasheqv 1000))
(for ([(k v) (in-hash h2 #f)]) (for ([i 10]) (hash-remove! h2 (random 1000))))
;; two tables of different kinds at the same place in the program
(check-equal "changing kinds" (for*/sum ([h (list imm mut imm)] [k (in-hash-keys h)]) k) (* 3 49995000))
(check "not a table" (with-handlers ([exn:fail:contract? (lambda (e) (regexp-match? #rx"in-hash: contract violation" (exn-message e)))]) (for ([(k v) (in-hash 5)]) k)))
(finish)
