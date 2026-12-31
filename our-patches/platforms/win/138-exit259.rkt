#lang racket/base
(define cmd (build-path (getenv "SystemRoot") "System32" "cmd.exe"))
(for ([c '("7" "259")])
  (define-values (p o i e) (subprocess (current-output-port) #f (current-error-port) cmd "/c" "exit" c)) (close-output-port i)
  (sleep 1) (define c0 (current-process-milliseconds))
  (define r (sync/timeout 3 p))
  (printf "exit code ~a: status ~s, wait ended ~a, ~a ms of processor time in the wait\n" c (subprocess-status p) (and r #t) (- (current-process-milliseconds) c0)))
