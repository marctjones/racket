#lang racket/base
;; Test for issue 226: parallel threads that read lines from one port, in three processes at once. The
;; fault is rare, about once in 10,000 rounds, so this takes up to two minutes, and a pass by an unpatched
;; Racket is possible (about 1 in 30). A process that makes no progress for 15 seconds is frozen.
;; Run by itself:  racket port-lock-freeze.rkt [<rounds>]
(require racket/port racket/runtime-path)
(define-runtime-path here "port-lock-freeze.rkt")
(define args (current-command-line-arguments))

(define (rounds n)
  (for ([i (in-range n)])
    (define p (make-limited-input-port (open-input-string "A\nB\nC\nD\n") 4))
    (define results
      (for/list ([k 6])
        (define ch (make-channel))
        (thread #:pool 'own
                (lambda ()
                  (when (even? i) (sleep))
                  (channel-put ch (list (sync (read-bytes-line-evt p)) (file-position p)))))
        ch))
    (for ([ch (in-list results)]) (channel-get ch))
    (when (zero? (modulo i 100)) (write-byte 46) (flush-output)))
  (write-string "finished"))

(define racket-exe
  (let ([p (find-system-path 'exec-file)])
    (or (find-executable-path p) (path->complete-path p (find-system-path 'orig-dir)))))

(define (watch n)
  (define-values (sp out in err) (subprocess #f #f (current-error-port) racket-exe here "run" n))
  (close-output-port in)
  (define buffer (make-bytes 1000))
  (let loop ([so-far 0])
    (define got (sync/timeout 15 (read-bytes-avail!-evt buffer out)))
    (cond
      [(not got) (subprocess-kill sp #t) (format "FROZEN after about ~a rounds" (* 100 so-far))]
      [(eof-object? got) (subprocess-wait sp) "finished"]
      [else (loop (+ so-far got))])))

(cond
  [(and (= 2 (vector-length args)) (equal? "run" (vector-ref args 0)))
   (rounds (string->number (vector-ref args 1)))]
  [else
   (define n (if (= 1 (vector-length args)) (vector-ref args 0) "12000"))
   (define ch (make-channel))
   (for ([i 3]) (thread (lambda () (channel-put ch (watch n)))))
   (define ends (for/list ([i 3]) (channel-get ch)))
   (define ok? (andmap (lambda (e) (equal? e "finished")) ends))
   (printf "~a parallel threads that read from one port: ~s\n" (if ok? "ok  " "FAIL") ends)
   (exit (if ok? 0 1))])
