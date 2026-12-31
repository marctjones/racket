#lang racket/base
;; 132: one socket that waits to write, none that waits to read, and N subprocesses that are waited on.
;; Heap checking (page heap, set by the workflow for racket-ph.exe) turns the write past the array into a crash.
(require racket/tcp racket/port racket/system racket/file)
(define me (find-system-path 'exec-file))
(define exe (let ([p (if (absolute-path? me) me (find-executable-path me))]) p))
(define-values (dir n d?) (split-path exe))
(define ph (build-path dir "racket-ph.exe"))
(define child (make-temporary-file "c~a.rkt"))
(display-to-file #:exists 'truncate #<<X
#lang racket/base
(require racket/tcp)
(define n (string->number (vector-ref (current-command-line-arguments) 0)))
(define sock? (equal? "socket" (vector-ref (current-command-line-arguments) 1)))
(define ps (for/list ([i n]) (define-values (p o i2 e) (subprocess #f #f #f (build-path (getenv "SystemRoot") "System32" "ping.exe") "-n" "8" "127.0.0.1")) (list p o i2 e)))
(define l (tcp-listen 0 5 #t "127.0.0.1")) (define-values (a port b c) (tcp-addresses l #t))
(define-values (ci co) (tcp-connect "127.0.0.1" port)) (define-values (si so) (tcp-accept l))
;; fill the connection so that a write has to wait
(define t (and sock? (thread (lambda () (let loop () (write-bytes (make-bytes 100000 1) co) (loop))))))
(sleep 0.5)
(eprintf "waiting on ~a processes, socket ~a\n" n sock?)
(define r (apply sync/timeout 3 (map car ps)))
(eprintf "survived: ~a\n" (and r #t))
(for ([p ps]) (subprocess-kill (car p) #t))
X
 child)
(for* ([x (if (file-exists? ph) (list exe ph) (list exe))] [sock '("socket" "none")] [n '(40 20)])
  (define s "") (define-values (p o i e) (subprocess #f #f 'stdout x child (number->string n) sock))
  (define all (thread (lambda () (set! s (port->string o))))) (define done? (sync/timeout 25 p)) (unless done? (subprocess-kill p #t)) (sync/timeout 2 all)
  (printf "~a, ~a processes, ~a: exit ~a\n~a\n" (if (eq? x ph) "PAGE HEAP" "normal") n sock (if done? (number->string (subprocess-status p) 16) "HANG") s))
