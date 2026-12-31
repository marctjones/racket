#lang racket/base
;; What the scripts here share: run a case in a Racket of its own, since a fault can crash or freeze it.
(require racket/tcp racket/port racket/system ffi/unsafe)
(provide case-or-main check report status tcp-pair set-blocking! per-second round1)

(define status 0)
(define (check what ok? [v #f])
  (unless ok? (set! status 1))
  (printf "~a ~a~a\n" (if ok? "ok  " "FAIL") what (if v (format ": ~a" v) ""))
  (flush-output))
(define (report what v)
  (printf "     ~a: ~a\n" what v)
  (flush-output))
(define (round1 x) (/ (round (* 10.0 x)) 10.0))

(define racket-exe
  (let ([p (find-system-path 'exec-file)])
    (if (or (absolute-path? p) (let-values ([(base name dir?) (split-path p)]) (path? base)))
        (path->complete-path p (find-system-path 'orig-dir))
        (find-executable-path p))))

;; Runs the case that the command line names, or `main`, which gets a function to run a case.
;; That function returns what the case printed, or a string that says how it ended.
(define (case-or-main script cases main)
  (define args (current-command-line-arguments))
  (cond
    [(positive? (vector-length args))
     ((cdr (assoc (vector-ref args 0) cases)))]
    [else
     (main (lambda (name [seconds 20])
             (define-values (sp out in err)
               (subprocess #f #f 'stdout racket-exe script name))
             (close-output-port in)
             (define text (open-output-string))
             (define copier (thread (lambda () (copy-port out text))))
             (cond
               [(sync/timeout seconds sp)
                (sync copier)
                (define s (regexp-replace #rx"[\r\n]+$" (get-output-string text) ""))
                (if (zero? (subprocess-status sp))
                    s
                    (format "ended with status ~a: ~a" (subprocess-status sp)
                            (car (regexp-match #rx"^[^\r\n]*" s))))]
               [else
                (subprocess-kill sp #t)
                (format "stopped after ~a s without an end" seconds)])))
     (exit status)]))

;; -> in, out, and the in and out of the other end
(define (tcp-pair)
  (define l (tcp-listen 0 4 #t "127.0.0.1"))
  (define-values (_h port _h2 _p2) (tcp-addresses l #t))
  (define-values (ci co) (tcp-connect "127.0.0.1" port))
  (define-values (si so) (tcp-accept l))
  (tcp-close l)
  (values ci co si so))

;; Puts a system-level socket into blocking mode, as a socket is that a C library made
(define (set-blocking! s)
  (define r
    (case (system-type)
      [(windows)
       ((get-ffi-obj "ioctlsocket" (ffi-lib "ws2_32") (_fun _intptr _int32 (_ptr i _uint32) -> _int))
        s (- #x8004667E #x100000000) 0)]
      [else
       ;; F_SETFL is 4 on Linux and macOS
       ((get-ffi-obj "fcntl" #f (_fun #:varargs-after 2 _int _int _int -> _int)) s 4 0)]))
  (unless (zero? r) (error 'set-blocking! "failed")))

(define (per-second n thunk)
  (define start (current-inexact-milliseconds))
  (for ([_ (in-range n)]) (thunk))
  (/ n (/ (- (current-inexact-milliseconds) start) 1000.0)))
