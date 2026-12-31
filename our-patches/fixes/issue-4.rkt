#lang racket/base
;; Issue 4: waiting for a system-level socket. See issue-4.md. With the argument `speed`, it measures for all-fixes.rkt.
(require "common.rkt" ffi/unsafe/port ffi/unsafe/schedule racket/port racket/runtime-path)
(define-runtime-path here "issue-4.rkt")

;; Processor time of a wait for 1 s, and how often Racket looked at the socket in its first 900 ms
(define (idle)
  (define-values (ci co si so) (tcp-pair))
  (define s (unsafe-port->socket ci))
  (define polls 0)
  (define start (current-inexact-monotonic-milliseconds))
  (struct ready ()
    #:property prop:evt
    (unsafe-poller
     (lambda (self wakeups)
       (when (< (- (current-inexact-monotonic-milliseconds) start) 900) (set! polls (add1 polls)))
       (cond
         [(unsafe-poll-fd s 'read) (values '(ready) #f)]
         [else (when wakeups (unsafe-poll-ctx-fd-wakeup wakeups s 'read))
               (values #f self)]))))
  (sync/timeout 1 (ready))
  (define evt (unsafe-fd->evt s 'read))
  (define cpu (current-process-milliseconds))
  (sync/timeout 1 evt)
  (write (list polls (- (current-process-milliseconds) cpu))))

;; A round trip where each end waits with `unsafe-fd->evt` first
(define (speed)
  (define-values (ci co si so) (tcp-pair))
  (define c (unsafe-fd->evt (unsafe-port->socket ci) 'read))
  (define s (unsafe-fd->evt (unsafe-port->socket si) 'read))
  (thread (lambda () (let loop () (sync s) (write-byte (read-byte si) so) (flush-output so) (loop))))
  (define (trips) (per-second 5000 (lambda () (write-byte 1 co) (flush-output co) (sync c) (read-byte ci))))
  (trips)
  (define l (sort (for/list ([_ 9]) (trips)) <))
  (printf "round trip, waiting with unsafe-fd->evt\t~a\tus\n" (/ 1e6 (list-ref l 4)))
  (define evt (unsafe-fd->evt (unsafe-port->socket ci) 'read))
  (define cpu (current-process-milliseconds))
  (sync/timeout 1 evt)
  (printf "processor time to wait 1 s for an idle socket\t~a\tms\n" (- (current-process-milliseconds) cpu)))

;; Only reported, not checked: PR 118 corrects it on Windows.
;; With #f for `socket?`: a pipe that another process writes to later. The byte must still be there to read.
(define (pipe)
  (define-values (sp out in err)
    (subprocess #f #f #f (find-system-path 'exec-file) "-l" "racket/base" "-e" "(begin (sleep 1.5) (write-byte 65) (flush-output) (sleep 1))"))
  (define evt (unsafe-fd->evt (unsafe-port->file-descriptor out) 'read #f))
  (define cpu (current-process-milliseconds))
  (define ready? (and (sync/timeout 10 evt) #t))
  (define ms (- (current-process-milliseconds) cpu))
  (write (list ready? (and ready? (sync/timeout 5 (read-bytes-evt 1 out))) ms)))

(case-or-main here (list (cons "idle" idle) (cons "speed" speed) (cons "pipe" pipe))
  (lambda (run)
    (define (numbers s) (with-handlers ([void (lambda (x) #f)]) (read (open-input-string s))))
    (define i (run "idle"))
    (define l (numbers i))
    (check "a wait for a socket sleeps (polls in 900 ms, ms of the processor in 1 s)"
           (and (list? l) (< (car l) 100) (< (cadr l) 300)) i)
    (define p (run "pipe"))
    (report "a pipe with #f for `socket?` (wakes Racket up, what is read then, ms of the processor)" p)))
