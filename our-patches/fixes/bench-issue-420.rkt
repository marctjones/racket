#lang racket/base
;; Measures what the patch for issue 420 changed: syntax-parse with a prefab struct pattern. For before-after.rkt.
(require syntax/parse (for-syntax racket/base))
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(define s #'#s(k a 1)) (define t #'#s(k a b))
(measure "match" 100000 (syntax-parse s [#s(k x:id y:nat) 1]))
(measure "fail, then match another clause" 100000 (syntax-parse t [#s(k x:id y:nat) 1] [_ 2]))
