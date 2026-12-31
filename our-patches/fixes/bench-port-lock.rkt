#lang racket/base
;; Measures ports that several threads use, for issue 226. For before-after.rkt.
(require racket/port)
(define-syntax-rule (measure name n unit scale body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\t~a\n" name (/ (* scale (- (current-inexact-milliseconds) t)) n) unit)))

(define (lines spawn)
  (define p (make-limited-input-port (open-input-string "A\nB\nC\nD\n") 4))
  (define results
    (for/list ([k 6])
      (define ch (make-channel))
      (spawn (lambda () (channel-put ch (sync (read-bytes-line-evt p)))))
      ch))
  (for ([ch (in-list results)]) (channel-get ch)))

(define in (open-input-bytes (make-bytes 65536 97)))
(measure "a progress event for a port" 1000000 "ns" 1e6 (port-progress-evt in))
(measure "6 threads read lines from one port" 5000 "us" 1e3 (lines thread))
;; few rounds, since a build without the fix can freeze here
(measure "6 parallel threads read lines from one port" 100 "us" 1e3 (lines (lambda (thunk) (thread #:pool 'own thunk))))
