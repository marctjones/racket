#lang racket/base
;; processor time while a write waits because the other side doesn't read; blocks of several sizes
(require racket/tcp)
(define l (tcp-listen 0 50 #f "127.0.0.1")) (define-values (a p b c) (tcp-addresses l #t))
(for ([size '(1 100 1000 4096 65536 1000000)])
  (define-values (i o) (tcp-connect "127.0.0.1" p)) (define-values (i2 o2) (tcp-accept l))
  (define sent 0) (define bs (make-bytes size))
  (define w (thread (lambda () (let loop () (define n (write-bytes-avail bs o)) (set! sent (+ sent n)) (loop)))))
  (let wait ([last -1]) (sleep 0.3) (unless (= last sent) (wait sent)))
  (define c0 (current-process-milliseconds)) (define s0 sent) (sleep 2)
  (printf "blocks of ~a: ~a bytes accepted, then ~a ms of processor time in 2 s (~a more bytes)\n" size s0 (- (current-process-milliseconds) c0) (- sent s0)) (flush-output)
  (kill-thread w) (tcp-abandon-port o) (tcp-abandon-port i) (tcp-abandon-port i2) (tcp-abandon-port o2))
