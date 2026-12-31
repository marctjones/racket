#lang racket/base
;; in which step the slow web server connections lose their time
(require racket/list racket/tcp web-server/web-server web-server/http racket/async-channel (prefix-in lift: web-server/dispatchers/dispatch-lift))
(define ch (make-async-channel))
(void (serve #:dispatch (lift:make (lambda (r) (response/full 200 #"OK" 0 #"text/plain" '() (list #"ok")))) #:port 0 #:listen-ip "127.0.0.1" #:confirmation-channel ch))
(define wp (async-channel-get ch)) (define (ms) (current-inexact-monotonic-milliseconds))
(define rs (for/list ([i 3000]) (define t0 (ms)) (define-values (i o) (tcp-connect "127.0.0.1" wp)) (define t1 (ms))
  (write-bytes #"GET /k HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n" o) (flush-output o) (define t2 (ms)) (read-line i) (define t3 (ms)) (let loop () (unless (eof-object? (read-bytes 1000 i)) (loop))) (define t4 (ms)) (close-output-port o) (close-input-port i) (define t5 (ms)) (list (- t1 t0) (- t2 t1) (- t3 t2) (- t4 t3) (- t5 t4))))
(for ([l '("connect" "write" "first line" "rest until eof" "close")] [k 5]) (define s (sort (map (lambda (r) (list-ref r k)) rs) <)) (printf "~a: median ~a, 99% ~a, longest ~a ms; over 5 ms ~a of 3000\n" l (list-ref s 1500) (list-ref s 2970) (last s) (count (lambda (x) (> x 5)) s)))
