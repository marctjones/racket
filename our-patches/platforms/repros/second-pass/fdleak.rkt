#lang racket/base
(define (nfds) (length (directory-list "/proc/self/fd")))
(define hold '())
;; use up descriptors, then leave exactly k free
(define (try k)
  (let loop () (define p (with-handlers ([exn:fail? (lambda (x) #f)]) (open-input-file "/dev/null")))
    (when p (set! hold (cons p hold)) (loop)))
  (for ([i k]) (close-input-port (car hold)) (set! hold (cdr hold)))
  (define n0 (length hold))
  (define msg (with-handlers ([exn:fail? exn-message]) (subprocess #f #f #f "/bin/true") "ok"))
  ;; count how many can be opened now
  (define n (let loop ([n 0]) (define p (with-handlers ([exn:fail? (lambda (x) #f)]) (open-input-file "/dev/null")))
    (if p (begin (set! hold (cons p hold)) (loop (add1 n))) n)))
  (printf "free before ~a, free after ~a: ~s\n" k n msg)
  (for ([p hold]) (close-input-port p)) (set! hold '()))
(for ([k '(6 5 4 3 2 1)]) (try k))
(printf "fds at end ~a\n" (nfds))
