#lang racket/base

(require racket/os
         rackunit)

(provide
 call-in-custodian
 delete-socket-file
 make-temp-file-name
 test-case*)

(define (call-in-custodian proc)
  (parameterize ((current-subprocess-custodian-mode 'kill))
    (parameterize ((current-custodian (make-custodian)))
      (call-with-continuation-barrier
       (lambda ()
         (dynamic-wind void
                       proc
                       (lambda ()
                         (custodian-shutdown-all (current-custodian)))))))))

;; A name that no other test and no other test run picks: with the process ID, and counted.
;; `make-temporary-file` would try to open its file, and that fails in another way than it
;; expects if a socket has the name on Windows.
(define counter 0)
(define (make-temp-file-name)
  (set! counter (add1 counter))
  (build-path (find-system-path 'temp-dir)
              (format "rkttmp-~a-~a-~a" (getpid) (current-milliseconds) counter)))

;; On Windows, `file-exists?` is #f for a socket and `link-exists?` is #t
(define (delete-socket-file f)
  (when (or (file-exists? f) (link-exists? f))
    (delete-file f)))

(define-syntax-rule (test-case* name . body)
  (let ([name-var name])
    (printf "testing: ~a\n" name-var)
    (test-case name-var . body)))
