#lang racket/base
;; Issue 132: on Windows, waiting on more than 31 subprocesses while a socket waits to write wrote past an array.
;; The patch for issue 62 corrects it.
(require racket/tcp compiler/find-exe "check.rkt")
(define here (path->complete-path (find-system-path 'run-file)))
(define (wait-on n)
  (define ping (build-path (getenv "SystemRoot") "System32" "ping.exe"))
  (define ps (for/list ([_ n]) (define-values (p o i e) (subprocess #f #f #f ping "-n" "20" "127.0.0.1")) p))
  (define l (tcp-listen 0 5 #t "127.0.0.1"))
  (define-values (a port b c) (tcp-addresses l #t))
  (define-values (ci co) (tcp-connect "127.0.0.1" port))
  (define-values (si so) (tcp-accept l))
  (thread (lambda () (let loop () (write-bytes (make-bytes 100000 1) co) (loop))))
  (sleep 0.5)
  (apply sync/timeout 3 ps)
  (for ([p ps]) (subprocess-kill p #t))
  (write 'done))
(define args (current-command-line-arguments))
(cond
  [(= 1 (vector-length args)) (wait-on (string->number (vector-ref args 0))) (exit 0)]
  [else
   (for ([n '(20 40 60)])
     (define-values (sp o i e) (subprocess #f #f (current-error-port) (find-exe) here (number->string n)))
     (define ended? (sync/timeout 60 sp))
     (unless ended? (subprocess-kill sp #t))
     (check (format "waiting on ~a subprocesses and a socket~a" n
                    (cond [(not ended?) ": it hung"]
                          [(eqv? 0 (subprocess-status sp)) ""]
                          [else (format ": it ended with ~a" (number->string (bitwise-and #xffffffff (subprocess-status sp)) 16))]))
            (and ended? (eqv? 0 (subprocess-status sp)))))
   (finish)])
