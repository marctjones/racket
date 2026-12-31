#lang racket/base
;; how long single connections take, to see stalls
(require racket/tcp racket/list net/http-client web-server/web-server web-server/http racket/async-channel (prefix-in lift: web-server/dispatchers/dispatch-lift))
(define (ms) (current-inexact-monotonic-milliseconds))
(define (show label ts) (define s (sort ts <)) (define n (length s))
  (printf "~a: median ~a ms, 90% ~a, longest ~a; over 20 ms: ~a of ~a at ~a\n" label (list-ref s (quotient n 2)) (list-ref s (quotient (* 9 n) 10)) (last s) (count (lambda (x) (> x 20)) s) n
          (take (append (for/list ([t ts] [i (in-naturals)] #:when (> t 20)) (cons i (round t))) (list 'end)) (min 8 (add1 (count (lambda (x) (> x 20)) s))))) (flush-output))
(define-syntax-rule (T e) (let ([t (ms)]) e (- (ms) t)))
(define l (tcp-listen 0 100 #t "127.0.0.1")) (define-values (a port b c) (tcp-addresses l #t))
(show "connect, accept, close" (for/list ([i 1000]) (T (let-values ([(i o) (tcp-connect "127.0.0.1" port)] [(i2 o2) (tcp-accept l)]) (close-output-port o) (close-output-port o2) (close-input-port i) (close-input-port i2)))))
(void (thread (lambda () (let loop () (define-values (i o) (tcp-accept l)) (thread (lambda () (read-line i) (write-bytes #"ok\n" o) (close-output-port o) (close-input-port i))) (loop)))))
(show "connect, one line each way, threads" (for/list ([i 1000]) (T (let-values ([(i o) (tcp-connect "127.0.0.1" port)]) (write-bytes #"hi\n" o) (close-output-port o) (read-line i) (close-input-port i)))))
(define ch (make-async-channel))
(void (serve #:dispatch (lift:make (lambda (r) (response/full 200 #"OK" 0 #"text/plain" '() (list #"ok")))) #:port 0 #:listen-ip "127.0.0.1" #:confirmation-channel ch))
(define wp (async-channel-get ch))
(for ([k 2]) (show "web server, new connection each" (for/list ([i 600]) (T (let-values ([(s h i) (http-sendrecv "127.0.0.1" "/k" #:port wp)]) (read-bytes 10 i) (close-input-port i))))))
(define hc (http-conn-open "127.0.0.1" #:port wp))
(show "web server, one connection" (for/list ([i 1000]) (T (let-values ([(s h i) (http-conn-sendrecv! hc "/k")]) (read-bytes 10 i)))))
(show "nothing but (sleep 0)" (for/list ([i 5000]) (T (sleep 0))))
