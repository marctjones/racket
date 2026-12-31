#lang racket/base
;; Measures what the patch for issue 17 changed: treelist-add. For before-after.rkt.
(require racket/treelist)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define dense (for/treelist ([i 100000]) i))
(define sized (treelist-append (for/treelist ([i 1040]) i) (for/treelist ([i 50000]) i)))

(define small (treelist 1 2 3))
(measure "treelist-add, 3 elements" 10000000 (treelist-add small 'x))
(measure "treelist-add, 100,000 elements" 3000000 (treelist-add dense 'x))
(measure "treelist-add, after an append" 3000000 (treelist-add sized 'x))
(measure "build 100,000 elements with treelist-add" 40 (for/fold ([t empty-treelist]) ([i (in-range 100000)]) (treelist-add t i)))
(define added (for/fold ([t sized]) ([i (in-range 5000)]) (treelist-add t i)))
(measure "treelist-ref after an append and 5,000 adds" 20000000 (treelist-ref added 53000))
