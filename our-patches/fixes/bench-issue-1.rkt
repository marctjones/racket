#lang racket/base
;; Measures what the patch for issue 1 changed: treelist-drop. For before-after.rkt.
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

(measure "treelist-drop, dense" 1000000 (treelist-drop dense 54321))
(measure "treelist-drop, after an append" 1000000 (treelist-drop sized 34321))
(measure "treelist-rest, 100,000 elements" 1000000 (treelist-rest dense))
