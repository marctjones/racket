#lang racket/base
;; what makes some connections on Windows take 15 ms more
(require racket/tcp racket/list) (define (ms) (current-inexact-monotonic-milliseconds))
(define (go label #:server-first [sf #t] #:tick [tick #f] #:work [work void] #:n [n 2000])
  (define cust (make-custodian))
  (parameterize ([current-custodian cust])
    (define l (tcp-listen 0 511 #t "127.0.0.1")) (define-values (a port b c) (tcp-addresses l #t))
    (when tick (thread (lambda () (let loop () (sync (alarm-evt (+ (current-inexact-milliseconds) tick))) (loop)))))
    (thread (lambda () (let loop () (define-values (i o) (tcp-accept l)) (thread (lambda () (read-line i) (work) (write-bytes #"ok\n" o) (cond [sf (close-output-port o) (close-input-port i)] [else (flush-output o) (read-byte i) (close-output-port o) (close-input-port i)]))) (loop))))
    (define ts (for/list ([k n]) (define t (ms)) (define-values (i o) (tcp-connect "127.0.0.1" port)) (define t1 (ms)) (write-bytes #"hi\n" o) (flush-output o) (read-line i) (when sf (read-byte i)) (close-output-port o) (close-input-port i) (- t1 t)))
    (define s (sort ts <)) (printf "~a: connect median ~a, 99% ~a ms; over 5 ms: ~a of ~a\n" label (list-ref s (quotient n 2)) (list-ref s (quotient (* 99 n) 100)) (count (lambda (x) (> x 5)) s) n) (flush-output))
  (custodian-shutdown-all cust))
(for ([k 2]) (go "server closes first") (go "client closes first" #:server-first #f) (go "server closes first, a timer of 60 s" #:tick 60000) (go "server closes first, a timer of 50 ms" #:tick 50)
 (go "server first, 0.2 ms of work" #:work (lambda () (define e (+ (ms) 0.2)) (let loop () (when (< (ms) e) (loop))))))
