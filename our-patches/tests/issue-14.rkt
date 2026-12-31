#lang racket/base
;; Issue 14: tcp-connect from an address that this machine doesn't have ended the process.
(require racket/tcp racket/port compiler/find-exe racket/runtime-path "check.rkt")
(define-runtime-path here ".")
(define (fds) (and (directory-exists? "/proc/self/fd") (length (directory-list "/proc/self/fd"))))
(define (child)
  (define l (tcp-listen 0 5 #t "127.0.0.1"))
  (define-values (h p h2 p2) (tcp-addresses l #t))
  (define (try)
    (with-handlers ([exn:fail:network:errno? (lambda (e) 'network-error)] [exn:fail? exn-message])
      (tcp-connect "127.0.0.1" p "192.0.2.1" 5555))) ; an address reserved for documentation
  (define first-result (try))
  (printf "~a\n" first-result) (flush-output)
  (sleep 0.05) ; switches threads
  (define before (fds))
  (for ([i 50]) (try))
  (define leaked (if before (- (fds) before) 0))
  (printf "leaked ~a\n" leaked)
  (define-values (i o) (tcp-connect "127.0.0.1" p))
  (printf "connects\n"))
(define (parent)
  (define-values (sp out in err)
    (subprocess #f #f 'stdout (find-exe) (path->complete-path "issue-14.rkt" here) "child"))
  (define got (port->string out))
  (subprocess-wait sp)
  (check (format "a network error with a number: ~s" got) (regexp-match? #rx"^network-error" got))
  (check "no descriptors leak" (regexp-match? #rx"leaked 0" got))
  (check "a connection without a local address still works" (regexp-match? #rx"connects" got))
  (check-equal "exit status" (subprocess-status sp) 0))
(cond
  [(equal? #("child") (current-command-line-arguments)) (child)]
  [else (parent) (finish)])
