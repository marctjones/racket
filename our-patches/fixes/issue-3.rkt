#lang racket/base
;; Issue 3: `unsafe-socket->port`. See issue-3.md. With the argument `speed`, it compares the speed with Racket's own ports.
(require "common.rkt" ffi/unsafe/port racket/runtime-path)
(define-runtime-path here "issue-3.rkt")

(define (send o v) (write-bytes v o) (flush-output o))

(define (wrap)
  (define-values (ci co si so) (tcp-pair))
  (define-values (i o) (unsafe-socket->port (unsafe-port->socket ci) #"wrapped" '(no-close)))
  (send so #"in\n")
  (define in (read-line i))
  (send o #"out\n")
  (write (list in (read-line si))))

;; What other threads do while one waits to read, and then to write, on a socket in blocking mode
(define (blocking)
  (define-values (ci co si so) (tcp-pair))
  (define s (unsafe-port->socket ci))
  (set-blocking! s)
  (define-values (i o) (unsafe-socket->port s #"wrapped" '(no-close)))
  (define ticks 0)
  (thread (lambda () (let loop () (sleep 0.02) (set! ticks (add1 ticks)) (loop))))
  (thread (lambda () (sleep 0.5) (send so #"x")))
  (define b (read-byte i))
  (define during-read ticks) ; about 25, on a slow machine 6, and hardly any if the socket stops all of Racket
  (define n 20000000)
  (define writer (thread (lambda () (send o (make-bytes n 65)))))
  (sleep 0.5) ; the writer fills the system's buffers and has to wait
  (define during-write (- ticks during-read))
  (define got (bytes-length (read-bytes n si)))
  (sync writer)
  (write (list (and (eqv? b 120) (= got n) (> during-read 2) (> during-write 2))
               'byte b 'received got 'of n 'turns-while-reading during-read 'turns-while-writing during-write)))

;; Racket's own TCP ports against ports for the same socket made with `unsafe-socket->port`
(define (speed)
  (define (measure what i o si so)
    (define echo (thread (lambda () (let loop () (define b (read-byte si)) (unless (eqv? b 0) (write-byte b so) (flush-output so) (loop))))))
    (define (trips) (per-second 20000 (lambda () (write-byte 1 o) (flush-output o) (read-byte i))))
    (trips)
    (define r (apply max (for/list ([_ 5]) (trips))))
    (write-byte 0 o) (flush-output o) (sync echo)
    (define chunk (make-bytes 65536 65))
    (define n 8000)
    (define buf (make-bytes 65536))
    (define rate
      (apply max
             (for/list ([_ 5])
               (define start (current-inexact-milliseconds))
               (define w (thread (lambda () (for ([_ (in-range n)]) (write-bytes chunk so)) (flush-output so))))
               (let loop ([left (* n 65536)])
                 (when (positive? left) (loop (- left (read-bytes-avail! buf i)))))
               (sync w)
               (/ (* n 65536) (- (current-inexact-milliseconds) start) 1000.0))))
    (printf "~a: ~a round trips/s, ~a MB/s; " what (round r) (round rate)))
  (define-values (ci co si so) (tcp-pair))
  (measure "Racket's ports" ci co si so)
  (define-values (i o) (unsafe-socket->port (unsafe-port->socket ci) #"wrapped" '(no-close)))
  (measure "wrapped" i o si so)
  (define s (unsafe-port->socket ci))
  (define (make)
    (define-values (i o) (unsafe-socket->port s #"wrapped" '(no-close)))
    (close-input-port i) (close-output-port o))
  (per-second 2000 make)
  (printf "making and closing the two ports: ~a us"
          (round1 (/ 1e6 (apply max (for/list ([_ 5]) (per-second 5000 make)))))))

(case-or-main here (list (cons "wrap" wrap) (cons "blocking" blocking) (cons "speed" speed))
  (lambda (run)
    (define w (run "wrap"))
    (check "a wrapped socket reads and writes" (equal? w "(\"in\" \"out\")") w)
    (define b (run "blocking"))
    (check "other threads run while a blocking socket waits" (regexp-match? #rx"^[(]#t " b) b)))
