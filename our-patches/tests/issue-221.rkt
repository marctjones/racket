#lang racket/base
;; Issue 221: on Windows a busy COM server caused an internal error instead of a new try.
;; A function that answers "busy" twice stands in for the server.
(require ffi/unsafe ffi/unsafe/atomic ffi/unsafe/com ffi/winapi "check.rkt")
(define RPC_E_CALL_REJECTED -2147418111)
(define calls 0)
(define busy-until 2)
(define server
  (cast (lambda () (set! calls (add1 calls)) (if (<= calls busy-until) RPC_E_CALL_REJECTED 0))
        (_fun #:abi winapi #:keep (box null) -> _int32) _pointer))
(define call (cast server _pointer (_hfun -> server 'done)))
(define (try) (set! calls 0) (define t (current-inexact-milliseconds)) (define r (raised call)) (list r calls (- (current-inexact-milliseconds) t)))
(parameterize ([current-hfun-retry-delay 0.05])
  (check-equal "outside atomic mode" (let ([r (try)]) (list (car r) (cadr r))) '((done) 3))
  ;; an internal error ends the process, so this comes last
  (printf "     in atomic mode:\n") (flush-output)
  (define r (call-as-atomic try))
  (check-equal "in atomic mode" (list (car r) (cadr r)) '((done) 3))
  (check (format "it waits between the calls (~a ms)" (round (caddr r))) (>= (caddr r) 90))
  (set! busy-until 100)
  (define r2 (call-as-atomic try))
  (check-equal "it gives up after 10 more tries" (cadr r2) 11)
  (check "with an error" (and (string? (car r2)) (regexp-match? #rx"failed after 10 retries" (car r2)))))
(finish)
