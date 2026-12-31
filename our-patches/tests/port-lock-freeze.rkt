#lang racket/base
;; Test for issue 226. Two parallel threads use a fresh port at the same moment, over and over: one asks for
;; its `port-closed-evt`, which changes the kind of the port's lock, and the other reads a byte. Without the
;; patch the first one can go on trying for good, and all of Racket stands still. So this runs in
;; a process of its own, and is frozen when that says nothing for 15 seconds. Needs two processors.
;; Run by itself:  racket port-lock-freeze.rkt [<batches>]
(require racket/port racket/runtime-path)
(define-runtime-path here "port-lock-freeze.rkt")
(define args (current-command-line-arguments))

(define ports-in-batch 2000)

(define (run-batches count)
  (define at-a (vector -1)) ; which port each thread has come to
  (define at-b (vector -1))
  (define (meet mine other i)
    (vector-set! mine 0 i)
    (let loop ([tries 0])
      (when (< (vector-ref other 0) i) (loop (add1 tries)))))
  (define (spin n) (let loop ([n n]) (unless (eqv? n 0) (loop (sub1 n)))))
  (for ([_ (in-range count)])
    (define ports (for/vector #:length ports-in-batch ([i (in-range ports-in-batch)]) (open-input-bytes #"abc")))
    (vector-set! at-a 0 -1)
    (vector-set! at-b 0 -1)
    (define (each-port mine other delay use)
      (thread #:pool 'own
              (lambda ()
                (for ([i (in-range ports-in-batch)])
                  (define p (vector-ref ports i))
                  (meet mine other i)
                  (spin (delay i)) ; the moment that matters is short, so try many
                  (use p)))))
    (define a (each-port at-a at-b (lambda (i) 40) port-closed-evt))
    (define b (each-port at-b at-a (lambda (i) (modulo (* i 7) 200)) read-byte))
    (thread-wait a)
    (thread-wait b)
    (write-byte 46)
    (flush-output)))

(define racket-exe
  (let ([p (find-system-path 'exec-file)])
    (or (find-executable-path p) (path->complete-path p (find-system-path 'orig-dir)))))

(define (watch count)
  (define-values (sp out in err) (subprocess #f #f (current-error-port) racket-exe here "run" count))
  (close-output-port in)
  (define buffer (make-bytes 1000))
  (let loop ([batches 0])
    (define got (sync/timeout 15 (read-bytes-avail!-evt buffer out)))
    (cond
      [(not got)
       (subprocess-kill sp #t)
       (format "FROZEN after ~a to ~a ports" (* ports-in-batch batches) (* ports-in-batch (add1 batches)))]
      [(eof-object? got)
       (subprocess-wait sp)
       (if (zero? (subprocess-status sp)) "finished" "failed")]
      [else (loop (+ batches got))])))

(cond
  [(and (= 2 (vector-length args)) (equal? "run" (vector-ref args 0)))
   (run-batches (string->number (vector-ref args 1)))]
  [else
   (define end (watch (if (= 1 (vector-length args)) (vector-ref args 0) "100")))
   (define ok? (equal? end "finished"))
   (printf "~a parallel threads that use one port at the same moment: ~a\n" (if ok? "ok  " "FAIL") end)
   (exit (if ok? 0 1))])
