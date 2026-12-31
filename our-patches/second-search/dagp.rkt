#lang racket/base
(require racket/place)
(define-syntax-rule (ms e) (let ([t (current-inexact-monotonic-milliseconds)]) e (- (current-inexact-monotonic-milliseconds) t)))
(define-values (a b) (place-channel))
(for ([n '(14 16 18 20 22)])
  (define l (for/fold ([l '()]) ([i n]) (cons l l)))
  (printf "~a pairs, each used twice by the next: allowed? ~a ms, put and get ~a ms\n" n (round (ms (place-message-allowed? l))) (round (ms (begin (place-channel-put a l) (place-channel-get b))))))
