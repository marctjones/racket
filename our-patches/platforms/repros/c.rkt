#lang racket/base
(require racket/treelist racket/list)
(define (chk who tl l) (define r (with-handlers ([exn:fail? exn-message]) (equal? (treelist->list tl) l))) (unless (eq? r #t) (printf "~a: ~a\n" who r)) (eq? r #t))
;; smallest: append then adds
(let/ec k
 (for* ([n (in-range 33 1200 1)] )
  (define a (vector->treelist (build-vector n values)))
  (define b (treelist-insert a (quotient n 2) 'x))
  (define lb (append (take (range n) (quotient n 2)) '(x) (drop (range n) (quotient n 2))))
  (for/fold ([t b] [l lb]) ([i 40]) (define t2 (treelist-add t i)) (define l2 (append l (list i)))
    (unless (chk (list 'insert-add n i) t2 l2) (k 1)) (values t2 l2))))
;; exact security shape: only treelist-append & add
(let/ec k
 (for* ([n '(1024 1040 1100 1500 1900 2000 2047 2048)] [m (in-range 1 1100 37)])
  (define t (treelist-append (vector->treelist (build-vector n values)) (vector->treelist (build-vector m values))))
  (for/fold ([t t] [l (append (range n) (range m))]) ([i 70]) (define t2 (treelist-add t i)) (define l2 (append l (list i)))
    (unless (chk (list 'append-add n m i) t2 l2) (k 1)) (values t2 l2))))
(let/ec k
 (for* ([n '(1100 1500 2100)] [m '(40 500 1100)])
  (define t (treelist-append (vector->treelist (build-vector n values)) (vector->treelist (build-vector m values))))
  (define l (append (range n) (range m)))
  (for ([i (in-range 1 (+ n m))])
   (unless (chk (list 'take n m i) (treelist-take t i) (take l i)) (k 1))
   (unless (chk (list 'take-add n m i) (treelist-add (treelist-take t i) 'x) (append (take l i) '(x))) (k 1))
   (unless (chk (list 'take-append n m i) (treelist-append (treelist-take t i) (treelist 'x 'y)) (append (take l i) '(x y))) (k 1)))))
