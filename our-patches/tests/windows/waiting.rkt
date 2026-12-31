#lang racket/base
;; Processor time while waiting for sockets. Windows; prints, and fails only for what is corrected.
(require racket/tcp ffi/unsafe/port)
(define l (tcp-listen 0 200 #t "127.0.0.1"))
(define-values (_h p _h2 _p2) (tcp-addresses l #t))
(define (cpu thunk)
  (define start (current-process-milliseconds))
  (thunk)
  (- (current-process-milliseconds) start))
(define (connect)
  (define-values (ci co) (tcp-connect "127.0.0.1" p))
  (define-values (si so) (tcp-accept l))
  (list ci co si so))

(define s (unsafe-port->socket (car (connect))))
(printf "unsafe-socket->semaphore: ~s\n" (unsafe-socket->semaphore s 'read))
(define ms (cpu (lambda () (sync/timeout 1 (unsafe-fd->evt s 'read)))))
(printf "unsafe-fd->evt, 1 s: ~a ms\n" ms)
;; issue 62
(for ([n '(20 100)])
  (define threads
    (for/list ([_ (in-range n)])
      (define in (car (connect)))
      (thread (lambda () (read-byte in)))))
  (sleep 0.5)
  (printf "~a idle connections, 1 s: ~a ms\n" n (cpu (lambda () (sleep 1))))
  (for-each kill-thread threads))
(exit (if (< ms 300) 0 1))
