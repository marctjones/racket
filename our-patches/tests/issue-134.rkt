#lang racket/base
;; Issue 134: on Windows each pipe that was read or written left handles open, and the table of open sockets
;; had slots that were never set.
(require ffi/unsafe racket/port racket/tcp "check.rkt")
(define k32 (ffi-lib "kernel32"))
(define self ((get-ffi-obj 'GetCurrentProcess k32 (_fun -> _intptr))))
(define handles
  (let ([f (get-ffi-obj 'GetProcessHandleCount k32 (_fun _intptr (n : (_ptr o _uint32)) -> _bool -> n))])
    (lambda () (for ([_ 3]) (collect-garbage) (sleep 0.2)) (f self))))
(define hostname (build-path (getenv "SystemRoot") "System32" "hostname.exe"))
(define sort.exe (build-path (getenv "SystemRoot") "System32" "sort.exe"))
;; Racket lets go of some handles only when the next subprocess starts, so this compares after equal rounds
(define (left-by n f)
  (define (round-of-calls) (for ([_ n]) (f)) (handles))
  (round-of-calls)
  (define before (round-of-calls))
  (round-of-calls)
  (/ (round (* 10.0 (/ (- (round-of-calls) before) (* 2 n)))) 10))
(define (check-few what f)
  (define n (left-by 30 f))
  (check (format "~a leaves no handles open (~a each)" what n) (< n 0.5)))
(check-few "a subprocess whose output is not read"
           (lambda ()
             (define-values (p o i e) (subprocess #f #f #f hostname))
             (close-input-port o) (close-input-port e) (close-output-port i) (subprocess-wait p)))
(check-few "a subprocess whose output is read"
           (lambda ()
             (define-values (p o i e) (subprocess #f #f #f hostname))
             (port->string o) (port->string e)
             (close-input-port o) (close-input-port e) (close-output-port i) (subprocess-wait p)))
(check-few "a subprocess that gets input"
           (lambda ()
             (define-values (p o i e) (subprocess #f #f #f sort.exe))
             (write-bytes #"b\r\na\r\n" i) (close-output-port i)
             (port->string o)
             (close-input-port o) (close-input-port e) (subprocess-wait p)))
(check-few "a TCP connection"
           (lambda ()
             (define l (tcp-listen 0 5 #f "127.0.0.1"))
             (define-values (a port b c) (tcp-addresses l #t))
             (define-values (i o) (tcp-connect "127.0.0.1" port))
             (define-values (i2 o2) (tcp-accept l))
             (for-each close-output-port (list o o2)) (for-each close-input-port (list i i2))
             (tcp-close l)))
(finish)
