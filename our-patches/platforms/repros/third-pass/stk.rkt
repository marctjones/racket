#lang racket/base
(define (p s) (with-handlers ([exn:fail? (lambda (x) (cons 'exn (exn-message x)))]) (read (open-input-string s)) 'ok))
(for ([o '("(" "#&" "'" "#(" "[" "#s(" "#;" "#hash((" "#|")]) (define t (current-inexact-milliseconds)) (define r (p (apply string-append (for/list ([i 200000]) o)))) (printf "~s ~.s ~a ms\n" o r (round (- (current-inexact-milliseconds) t))))
