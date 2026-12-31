#lang racket/base
;; Measures what the patch for issue 195 changed: inlining of small functions, and compiling. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(module lib racket/base
  (provide (all-defined-out))
  (define (plain x y) (+ x y 1))
  (define (assigns x y) (set! x (+ x y)) x)
  (define (with-rest a . more) (if (null? more) a more)))
(require 'lib)
(define v 1)
(measure "1,000 calls of a small imported function" 20000 (for/fold ([s 0]) ([i (in-range 1000)]) (plain s i)))
(measure "1,000 calls, assigns to a parameter" 20000 (for/fold ([s 0]) ([i (in-range 1000)]) (assigns s i)))
(measure "1,000 calls, rest argument" 5000 (for/fold ([s 0]) ([i (in-range 1000)]) (with-rest i i)))
(define ns (make-base-namespace))
(define form `(module m racket/base ,@(for/list ([i 200]) `(define (,(string->symbol (format "f~a" i)) x . r) (let ([y x]) (set! y (list y r)) y)))))
(measure "compile a module with 200 functions" 6 (parameterize ([current-namespace ns]) (compile form)))
