#lang racket/base
;; Measures what the patch for issue 108 changed: subprocess. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(define prog (if (eq? (system-type) 'windows) (find-executable-path "hostname.exe") (find-executable-path "true")))
(measure "start and wait" 300 (let-values ([(s o i e) (subprocess #f #f #f prog)])
                                (subprocess-wait s) (close-input-port o) (close-output-port i) (close-input-port e)))
