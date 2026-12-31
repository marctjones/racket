#lang racket/base
(require racket/port
         racket/file
         racket/os
         rackunit
         racket/unix-socket
         (only-in racket/private/unix-socket-ffi platform)
         "common.rkt")


;; Commands for creating socket listeners
;;  - netcat is commonly available, but cannot use Linux abstract namespace
;;  - socat can use Linux abstract namespace, but is less common
;; So use netcat for path test and socat for abstract-name test.

(define netcat
  (for/first ([netcat '("/bin/nc" "/usr/bin/nc")]
              #:when (and (file-exists? netcat)
                          (memq 'execute (file-or-directory-permissions netcat))))
    netcat))

(define socat
  (for/first ([socat '("/usr/bin/socat")]
              #:when (and (file-exists? socat)
                          (memq 'execute (file-or-directory-permissions socat))))
    socat))

(define-check (check-comm msg out in)
  (write-bytes msg out)
  (flush-output out)
  (check-equal? (sync/timeout 1 (read-bytes-evt (bytes-length msg) in))
                msg))

(define (close-ports . ports)
  (for ([port ports])
    (cond [(input-port? port) (close-input-port port)]
          [(output-port? port) (close-output-port port)])))

(unless unix-socket-available?
  (error "cannot test unix sockets; not supported"))

;; Abstract-namespace socket names are shared by the whole machine, so
;; include the process ID in them to let several test runs happen at once
(define (abstract-name prefix)
  (string->bytes/utf-8 (format "~a-~a" prefix (getpid))))


;; ============================================================
;; connect tests

;; Test path-based socket
(test-case* "unix socket : connect w/ netcat"
  (unless netcat
    (printf "skipping connect w/ netcat; netcat not found\n"))
  (when netcat
    ;; Uses netcat to create a simple unix domain socket server
    (define tmp (make-temp-file-name))
    (call-in-custodian
     (lambda ()
       (define-values (ncprocess ncout ncin ncerr)
         (subprocess #f #f #f netcat "-Ul" (path->string tmp)))
       (sleep 0.5)
       (define-values (from-sock to-sock)
         (unix-socket-connect tmp))
       (check-comm #"hello" to-sock ncout)
       (check-comm #"charmed" ncin from-sock)
       (check-comm #"well\ngoodbye, then" to-sock ncout)
       (close-ports to-sock from-sock)
       (close-ports ncin ncout ncerr)
       (or (sync/timeout 1 ncprocess)
           (subprocess-kill ncprocess #t))
       ))
    (delete-socket-file tmp)))

;; Test Linux abstract name socket
(test-case* "unix socket w/ socat, abstract namespace"
  (unless socat
    (printf "skipping connect w/ socat, abstract namespace; socat not found\n"))
  (when (and socat (eq? platform 'linux))
    ;; Uses socat to create a simple unix domain socket server
    (call-in-custodian
     (lambda ()
       (define name (abstract-name "TestRacketABC"))
       (define-values (ncprocess ncout ncin ncerr)
         (subprocess #f #f #f socat (format "ABSTRACT-LISTEN:~a" name) "STDIO"))
       (sleep 0.5)
       (define-values (from-sock to-sock)
         (unix-socket-connect (bytes-append #"\0" name)))
       (check-comm #"hello" to-sock ncout)
       (check-comm #"charmed" ncin from-sock)
       (check-comm #"well\ngoodbye, then" to-sock ncout)
       (close-ports to-sock from-sock)
       (close-ports ncin ncout ncerr)
       (or (sync/timeout 1 ncprocess)
           (subprocess-kill ncprocess #t))
       (void)
       ))))

;; ============================================================
;; combined connect and listen/accept tests

(define (combined-test sockaddr)
  (test-case* (format "unix socket: listen/connect/accept at ~e" sockaddr)
    (call-in-custodian
     (lambda ()
       (define l (unix-socket-listen sockaddr))
       (check-eq? (sync/timeout 0.1 l) #f "listener not ready if no connections")
       (define-values (cin cout) (unix-socket-connect sockaddr))
       (check-eq? (sync/timeout 0.1 l) l "listener ready when connection available")
       (define-values (ain aout) (unix-socket-accept l))
       (check-eq? (sync/timeout 0.1 l) #f "listener not ready after accepting only connection")
       ;; Check communication
       (check-comm #"hello" cout ain)
       (check-comm #"wow you sound a lot closer now" aout cin)
       (check-comm #"that's because\nwe're in\nthe same process!" cout ain)
       (check-comm #"ttfn" aout cin)
       ;; Check shutdown (after close, peer sees eof)
       (close-ports cout)  ;; shutdown client output
       (check-eq? (sync/timeout 0.1 ain) ain "server sees eof after client WR shutdown")
       (check-eq? (read-byte ain) eof)
       (check-comm #"but server can still talk!" aout cin)
       (close-ports aout) ;; shutdown server output
       (check-eq? (sync/timeout 0.1 cin) cin "client sees eof after server WR shutdown")
       (check-eq? (read-byte cin) eof)
       (close-ports cin ain)
       (when (path? sockaddr) (delete-socket-file sockaddr))))))

;; Test path-based socket
(combined-test (make-temp-file-name))

;; Test Linux abstract name socket
(when (eq? platform 'linux)
  (combined-test (abstract-name "\0TestRacketDEF")))

;; ============================================================
;; Misc

(test-case* "unix socket: listener close"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (check-eq? (sync/timeout 0.1 l) #f)
     (thread (lambda () (sleep 1) (unix-socket-close-listener l)))
     (check-eq? (sync/timeout 2 l) l)
     (check-exn #rx"listener is closed"
                (lambda () (unix-socket-accept l)))
     (delete-socket-file tmp))))

(test-case* "unix socket: listener syncs on custodian shutdown"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (check-eq? (sync/timeout 0.1 l) #f)
     (thread (lambda () (sleep 1) (custodian-shutdown-all (current-custodian))))
     (check-eq? (sync/timeout 2 l) l)
     (check-exn #rx"listener is closed"
                (lambda () (unix-socket-accept l)))
     (delete-socket-file tmp))))

(test-case* "unix socket: close disconnected ports okay"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define-values (in out) (unix-socket-connect tmp))
     (define-values (ain aout) (unix-socket-accept l))
     (close-ports ain aout) (sleep 0.1)
     ;; in/out fd is now in disconnected state
     (close-ports in out)
     (delete-socket-file tmp))))

(test-case* "unix socket: custodian shutdown closes ports"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define cust (make-custodian))
     (define-values (in out)
       (parameterize ((current-custodian cust))
         (unix-socket-connect tmp)))
     (define-values (ain aout) (unix-socket-accept l))
     (write-bytes #"buffering check check 1 2 3" out)
     (custodian-shutdown-all cust)
     (check-true (port-closed? in))
     (check-true (port-closed? out))
     (check-eq? (sync/timeout 0.1 ain) ain)
     (check member (read-char ain) (list #\b eof))
     (delete-socket-file tmp))))

(test-case* "accept-evt wakes up"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define go-sema (make-semaphore 0))
     (define conn-thd
       (thread
        (lambda ()
          (sync go-sema)
          (sleep 0.5)
          (define-values (in out) (unix-socket-connect tmp))
          (close-input-port in)
          (close-output-port out))))
     (semaphore-post go-sema)
     (check-pred list? (sync (unix-socket-accept-evt l)))
     (delete-socket-file tmp))))

(test-case* "accept-evt wakes up on custodian shutdown"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define c2 (make-custodian))
     (define l (parameterize ((current-custodian c2)) (unix-socket-listen tmp)))
     (define ae (parameterize ((current-custodian c2)) (unix-socket-accept-evt l)))
     (define chan (make-channel))
     (thread (lambda ()
               (with-handlers ([void (lambda (e) (channel-put chan 'exn) (void))])
                 (channel-put chan 'ready)
                 (sync ae)
                 (channel-put chan 'no-exn))))
     (check-equal? (channel-get chan) 'ready)
     (custodian-shutdown-all c2)
     (check-equal? (channel-get chan) 'exn)
     (delete-socket-file tmp))))

(test-case* "accept-evt in shutdown custodian"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define c2 (make-custodian))
     (define ae (parameterize ((current-custodian c2)) (unix-socket-accept-evt l)))
     (custodian-shutdown-all c2)
     (thread (lambda () (unix-socket-connect tmp)))
     (check-exn #rx"the custodian has been shut down"
                (lambda () (sync ae)))
     (delete-socket-file tmp))))

;; ============================================================
;; Load, and what the peer notices

(define (call-with-pair proc)
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define-values (cin cout) (unix-socket-connect tmp))
     (define-values (ain aout) (unix-socket-accept l))
     (proc cin cout ain aout)
     (close-ports cin cout ain aout)
     (unix-socket-close-listener l)
     (delete-socket-file tmp))))

(test-case* "unix socket: much data in both directions at once"
  (call-with-pair
   (lambda (cin cout ain aout)
     (define size 3000000)
     (define data (let ([bs (make-bytes size)])
                    (for ([i (in-range size)]) (bytes-set! bs i (modulo i 251)))
                    bs))
     (define (sender out)
       (thread (lambda () (write-bytes data out) (close-output-port out))))
     (define (receiver in)
       (define result #f)
       (define t (thread (lambda () (set! result (port->bytes in)))))
       (lambda () (sync/timeout 30 t) (equal? result data)))
     (define r1 (receiver cin))
     (define r2 (receiver ain))
     (sender cout)
     (sender aout)
     (check-true (r1))
     (check-true (r2)))))

(test-case* "unix socket: a peer that doesn't read stops only the writer"
  (call-with-pair
   (lambda (cin cout ain aout)
     (define (check-blocks out)
       (define w (thread (lambda () (let loop () (write-bytes (make-bytes 65536) out) (loop)))))
       (define ticks 0)
       (define t (thread (lambda () (let loop () (sleep 0.01) (set! ticks (add1 ticks)) (loop)))))
       (sleep 0.5)
       (check-true (thread-running? w))
       (check-true (> ticks 5))
       (kill-thread w)
       (kill-thread t))
     (check-blocks cout)
     (check-blocks aout)
     ;; closing would wait for the peer
     (custodian-shutdown-all (current-custodian)))))

(test-case* "unix socket: waiting doesn't use the processor"
  (call-with-pair
   (lambda (cin cout ain aout)
     (define ts (for/list ([in (list cin ain)]) (thread (lambda () (read-byte in)))))
     (sleep 0.2)
     (define start (current-process-milliseconds))
     (sleep 1)
     (check-true (< (- (current-process-milliseconds) start) 300))
     (for-each kill-thread ts))))

(test-case* "unix socket: a listener's path in use, and left behind"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (check-exn #rx"path exists" (lambda () (unix-socket-listen tmp)))
     (unix-socket-close-listener l)
     (check-exn #rx"path exists" (lambda () (unix-socket-listen tmp)))
     (check-exn #rx"failed to connect" (lambda () (unix-socket-connect tmp)))
     (delete-socket-file tmp)
     (define l2 (unix-socket-listen tmp))
     (unix-socket-close-listener l2)
     (delete-socket-file tmp))))

(test-case* "unix socket: output is flushed at exit"
  (call-in-custodian
   (lambda ()
     (define tmp (make-temp-file-name))
     (define l (unix-socket-listen tmp))
     (define p (make-plumber))
     (define-values (cin cout)
       (parameterize ([current-plumber p]) (unix-socket-connect tmp)))
     (define-values (ain aout) (unix-socket-accept l))
     (write-bytes #"later" cout)
     (check-false (sync/timeout 0.1 ain))
     (plumber-flush-all p)
     (check-equal? (sync/timeout 5 (read-bytes-evt 5 ain)) #"later")
     (delete-socket-file tmp))))

(test-case* "unix socket: length of a path"
  (define max-length (case platform [(linux) 108] [(windows) 107] [else 104]))
  (define dir (path->bytes (path->directory-path (find-system-path 'temp-dir))))
  (define (path-of-length n)
    (bytes->path (bytes-append dir (make-bytes (- n (bytes-length dir)) (char->integer #\x)))))
  (check-true (unix-socket-path? (path-of-length max-length)))
  (check-false (unix-socket-path? (path-of-length (add1 max-length)))))
