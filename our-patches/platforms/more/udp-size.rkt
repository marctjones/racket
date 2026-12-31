#lang racket/base
(require racket/udp)
(define (us) (define u (udp-open-socket)) (udp-bind! u "127.0.0.1" 0) u) (define (up u) (define-values (a b c d) (udp-addresses u #t)) b)
(define (within s f) (define r 'HANG) (define t (thread (lambda () (set! r (with-handlers ([exn:fail? exn-message]) (f)))))) (unless (sync/timeout s t) (kill-thread t)) r)
(for ([n '(0 1 1472 8000 9216 9217 65507)]) (define a (us)) (define b (us)) (define buf (make-bytes 70000))
  (printf "~a: send ~s" n (within 3 (lambda () (udp-send-to a "127.0.0.1" (up b) (make-bytes n 5)) 'ok))) (flush-output)
  (printf ", receive ~s\n" (within 3 (lambda () (define r (sync/timeout 1 (udp-receive!-evt b buf))) (and r (car r))))) (flush-output))
;; a server whose client has gone
(define s (us)) (define c (us)) (define gone (up c)) (udp-close c)
(udp-send-to s "127.0.0.1" gone #"answer") (sleep 0.2)
(define ok (us)) (udp-send-to ok "127.0.0.1" (up s) #"next request")
(printf "server after its client has gone: udp-receive! gives ~s\n" (within 3 (lambda () (define b (make-bytes 50)) (define-values (n h p) (udp-receive! s b)) (subbytes b 0 n))))
(printf "and once more ~s\n" (within 3 (lambda () (define b (make-bytes 50)) (define-values (n h p) (udp-receive! s b)) (subbytes b 0 n))))
