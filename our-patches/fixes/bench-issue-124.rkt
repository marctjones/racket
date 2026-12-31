#lang racket/base
;; Measures what the patch for issue 124 changed. For before-after.rkt.
(require racket/contract racket/treelist)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define c (contract (treelist/c integer? #:lazy? #t #:flat? #f) (for/treelist ([i 1000]) i) (quote pos) (quote neg)))
(define short (treelist 1 2 3))
(define same (for/treelist ([i 1000]) i))
(measure "append to 3 elements" 20000 (treelist-append short c))
(measure "append to 1000 elements" 20000 (treelist-append same c))
