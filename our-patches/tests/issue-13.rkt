#lang racket/base
;; Issue 13: tcp-accept ended the whole process when it ran out of file descriptors.
;; A second Racket with a limit of 64 descriptors accepts connections until that fails, and must go on.
(require racket/tcp racket/port compiler/find-exe "check.rkt")

(define (child)
  (define l (tcp-listen 0 100 #t "127.0.0.1"))
  (define-values (a port b c) (tcp-addresses l #t))
  (printf "~a\n" port) (flush-output)
  (define held ; keeps the connections open
    (let loop ([held '()])
      (define r (with-handlers ([exn:fail:network? exn-message])
                  (call-with-values (lambda () (tcp-accept l)) list)))
      (cond
        [(string? r)
         (printf "~a\n" (if (regexp-match? #rx"accept from listener failed" r) "caught" r)) (flush-output)
         held]
        [else (loop (cons r held))])))
  (sleep 0.1) ; switches threads, which ended an unpatched process
  (for ([p (in-list held)]) (close-input-port (car p)) (close-output-port (cadr p)))
  (define-values (i o) (tcp-accept l))
  (printf "accepts again\n"))

(define (parent)
  (define-values (sp out in err)
    (subprocess #f #f 'stdout "/bin/sh" "-c" "ulimit -n 64; exec \"$0\" \"$1\" child"
                (path->string (find-exe)) (path->string (path->complete-path "issue-13.rkt" here))))
  (define port (string->number (read-line out)))
  (define clients (for/list ([i 80]) (call-with-values (lambda () (tcp-connect "127.0.0.1" port)) list)))
  (define rest (port->string out))
  (subprocess-wait sp)
  (check "the failure is an exception" (regexp-match? #rx"caught" rest))
  (check (format "the process goes on: ~s" rest) (regexp-match? #rx"accepts again" rest))
  (check-equal "exit status" (subprocess-status sp) 0))

(require racket/runtime-path)
(define-runtime-path here ".")
(cond
  [(eq? 'windows (system-type)) (printf "skip on Windows\n")]
  [(equal? #("child") (current-command-line-arguments)) (child)]
  [else (parent) (finish)])
