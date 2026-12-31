#lang racket/base
(require racket/named-pipe
         racket/port
         racket/os
         rackunit)

(define counter 0)
;; Names are shared by the whole machine
(define (fresh-name)
  (set! counter (add1 counter))
  (format "racket-test-~a-~a" (getpid) counter))

(define (call-in-custodian proc)
  (define c (make-custodian))
  (dynamic-wind
   void
   (lambda () (parameterize ([current-custodian c]) (proc)))
   (lambda () (custodian-shutdown-all c))))

(define-syntax-rule (test-case* name body ...)
  (begin
    (printf "testing: ~a\n" name)
    (flush-output)
    (test-case name (call-in-custodian (lambda () body ...)))))

(define (call-with-pair proc)
  (define name (fresh-name))
  (define l (named-pipe-listen name))
  (define-values (cin cout) (named-pipe-connect name))
  (define-values (ain aout) (named-pipe-accept l))
  (proc cin cout ain aout))

(define-check (check-comm msg out in)
  (write-bytes msg out)
  (flush-output out)
  (check-equal? (sync/timeout 5 (read-bytes-evt (bytes-length msg) in)) msg))

(test-case* "names"
  (check-true (named-pipe-name? "a"))
  (check-true (named-pipe-name? "\\\\.\\pipe\\a"))
  (check-true (named-pipe-name? "\\\\?\\pipe\\a\\b"))
  (check-true (named-pipe-name? "\\\\server\\pipe\\a"))
  (check-false (named-pipe-name? ""))
  (check-false (named-pipe-name? "\\\\.\\pipe\\"))
  (check-false (named-pipe-name? "\\\\.\\other\\a"))
  (check-false (named-pipe-name? "a/b"))
  (check-false (named-pipe-name? "a\0b"))
  (check-false (named-pipe-name? 'a)))

(unless named-pipe-available?
  (test-case* "not available"
    (check-exn #rx"not supported" (lambda () (named-pipe-connect "a")))
    (check-exn #rx"not supported" (lambda () (named-pipe-listen "a")))))

(when named-pipe-available?
  (test-case* "listen, connect, accept"
    (define name (fresh-name))
    (define l (named-pipe-listen name))
    (check-false (sync/timeout 0.1 l))
    (define-values (cin cout) (named-pipe-connect (string-append "\\\\.\\pipe\\" name)))
    (check-eq? (sync/timeout 5 l) l)
    (define-values (ain aout) (named-pipe-accept l))
    (check-false (sync/timeout 0.1 l))
    (check-comm #"hello" cout ain)
    (check-comm #"hi there" aout cin)
    (check-false (sync/timeout 0.1 ain))
    ;; the other side sees the rest and then the end
    (write-bytes #"bye" cout)
    (close-output-port cout)
    (close-input-port cin)
    (check-equal? (sync/timeout 5 (read-bytes-evt 3 ain)) #"bye")
    (check-equal? (sync/timeout 5 (read-bytes-evt 1 ain)) eof))

  (test-case* "the server closes after writing"
    (call-with-pair
     (lambda (cin cout ain aout)
       (write-bytes #"all of it" aout)
       (close-output-port aout)
       (close-input-port ain)
       (check-equal? (sync/timeout 5 (read-bytes-evt 9 cin)) #"all of it")
       (check-equal? (sync/timeout 5 (read-bytes-evt 1 cin)) eof))))

  (test-case* "a write while the same side waits for input"
    (call-with-pair
     (lambda (cin cout ain aout)
       (define got (make-channel))
       (thread (lambda () (channel-put got (read-line cin))))
       (thread (lambda () (channel-put got (read-line ain))))
       (sleep 0.2)
       (write-string "one\n" cout)
       (flush-output cout)
       (check-equal? (sync/timeout 5 got) "one")
       (write-string "two\n" aout)
       (flush-output aout)
       (check-equal? (sync/timeout 5 got) "two"))))

  (test-case* "open-input-output-file on a pipe"
    (define name (fresh-name))
    (define l (named-pipe-listen name))
    (define-values (cin cout)
      (open-input-output-file (string-append "\\\\.\\pipe\\" name) #:exists 'append))
    (define-values (ain aout) (named-pipe-accept l))
    (define r (thread (lambda () (read-line cin))))
    (sleep 0.1)
    (check-comm #"hello" cout ain)
    (write-string "x\n" aout)
    (flush-output aout)
    (check-true (and (sync/timeout 5 r) #t)))

  (test-case* "much data in both directions at once"
    (call-with-pair
     (lambda (cin cout ain aout)
       (define size 3000000)
       (define data (make-bytes size))
       (for ([i (in-range size)]) (bytes-set! data i (modulo i 251)))
       (define (receive in)
         (define result #f)
         (define t (thread (lambda () (set! result (read-bytes size in)))))
         (lambda () (sync/timeout 60 t) (equal? result data)))
       (define r1 (receive cin))
       (define r2 (receive ain))
       (thread (lambda () (write-bytes data cout) (flush-output cout)))
       (thread (lambda () (write-bytes data aout) (flush-output aout)))
       (check-true (r1))
       (check-true (r2)))))

  (test-case* "a peer that doesn't read stops only the writer"
    (call-with-pair
     (lambda (cin cout ain aout)
       (for ([out (list cout aout)])
         (define w (thread (lambda () (let loop () (write-bytes (make-bytes 65536) out) (loop)))))
         (define ticks 0)
         (define t (thread (lambda () (let loop () (sleep 0.01) (set! ticks (add1 ticks)) (loop)))))
         (sleep 0.5)
         (check-true (thread-running? w))
         (check-true (> ticks 5))
         (kill-thread w)
         (kill-thread t)))))

  (test-case* "waiting doesn't use the processor"
    (call-with-pair
     (lambda (cin cout ain aout)
       (define l (named-pipe-listen (fresh-name)))
       (for ([in (list cin ain)])
         (thread (lambda () (read-byte in))))
       (thread (lambda () (named-pipe-accept l)))
       (sleep 0.2)
       (define start (current-process-milliseconds))
       (sleep 1)
       (check-true (< (- (current-process-milliseconds) start) 300)))))

  (test-case* "more clients at once than instances"
    (define name (fresh-name))
    (define l (named-pipe-listen name 2))
    (define n 20)
    (void
     (thread
      (lambda ()
        (for ([i n])
          (define-values (in out) (named-pipe-accept l))
          (thread (lambda ()
                    (define line (read-line in))
                    (write-string (string-append line "!\n") out)
                    (close-output-port out)
                    (close-input-port in)))))))
    (define results
      (for/list ([i n])
        (define result #f)
        (cons i (thread (lambda ()
                          (define-values (in out) (named-pipe-connect name))
                          (fprintf out "~a\n" i)
                          (flush-output out)
                          (unless (equal? (read-line in) (format "~a!" i))
                            (error "wrong answer")))))))
    (for ([r results])
      (check-true (and (sync/timeout 20 (cdr r)) #t))))

  (test-case* "timeout when nobody accepts"
    (define name (fresh-name))
    (define l (named-pipe-listen name 1))
    (define-values (in out) (named-pipe-connect name))
    (check-exn #rx"in use" (lambda () (named-pipe-connect name #:timeout 0.2))))

  (test-case* "names in use, and free again"
    (define name (fresh-name))
    (define l (named-pipe-listen name))
    (check-exn #rx"can be in use" (lambda () (named-pipe-listen name)))
    (named-pipe-close-listener l)
    (check-exn exn:fail:filesystem? (lambda () (named-pipe-connect name)))
    (define l2 (named-pipe-listen name))
    (named-pipe-close-listener l2)
    (named-pipe-close-listener l2)
    (check-exn #rx"another machine" (lambda () (named-pipe-listen "\\\\server\\pipe\\a"))))

  (test-case* "listener close and custodian shutdown"
    (define l (named-pipe-listen (fresh-name)))
    (thread (lambda () (sleep 0.2) (named-pipe-close-listener l)))
    (check-exn #rx"listener is closed" (lambda () (named-pipe-accept l)))
    (check-eq? (sync/timeout 0 l) l)
    (define c (make-custodian))
    (define l2 (parameterize ([current-custodian c]) (named-pipe-listen (fresh-name))))
    (thread (lambda () (sleep 0.2) (custodian-shutdown-all c)))
    (check-exn #rx"listener is closed" (lambda () (named-pipe-accept l2))))

  (test-case* "custodian shutdown while reading and writing"
    (call-with-pair
     (lambda (cin cout ain aout)
       (define c (make-custodian))
       (define name (fresh-name))
       (define l (named-pipe-listen name))
       (define-values (in out)
         (parameterize ([current-custodian c]) (named-pipe-connect name)))
       (define-values (sin sout) (named-pipe-accept l))
       (thread (lambda () (with-handlers ([void void]) (read-byte in))))
       (thread (lambda () (with-handlers ([void void]) (write-bytes (make-bytes 1000000) out))))
       (sleep 0.2)
       (custodian-shutdown-all c)
       (check-true (port-closed? in))
       (define o (open-output-nowhere))
       (check-true (and (sync/timeout 5 (thread (lambda () (copy-port sin o)))) #t)))))

  (test-case* "who may connect"
    (define name (fresh-name))
    (define l (named-pipe-listen name #:access 'everyone))
    (define-values (in out) (named-pipe-connect name))
    (define name2 (fresh-name))
    ;; nobody
    (define l2 (named-pipe-listen name2 1 #:access "D:P"))
    (check-exn exn:fail:filesystem? (lambda () (named-pipe-connect name2)))
    (check-exn #rx"who may connect"
               (lambda () (named-pipe-listen (fresh-name) #:access "nonsense")))))
