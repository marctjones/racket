#lang racket/base
;; Measures what the patch for issue 101 changed: waking up a place. For before-after.rkt.
(require racket/place racket/runtime-path)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(provide echo)
(define (echo ch) (let loop () (define v (place-channel-get ch)) (when v (place-channel-put ch v) (loop))))
(define-runtime-path self "bench-issue-101.rkt")
(module+ main
  (define p (dynamic-place (simplify-path (path->complete-path self)) 'echo))
  (measure "message to a place and back" 20000 (begin (place-channel-put p 1) (place-channel-get p)))
  (place-channel-put p #f)
  (void (place-wait p))
  (measure "start a place and wait for its end" 10
           (let ([p (dynamic-place (simplify-path (path->complete-path self)) 'echo)]) (place-channel-put p #f) (place-wait p))))
