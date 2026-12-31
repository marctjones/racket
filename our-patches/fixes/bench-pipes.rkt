#lang racket/base
;; Measures data through pipes to and from another Racket (issue 215). For before-after.rkt.
(require compiler/find-exe)
(define (median l) (list-ref (sort l <) (quotient (length l) 2)))
(define-syntax-rule (measure name n unit e)
  (let ([go (lambda () (for ([_ (in-range n)]) e))])
    (go)
    (printf "~a\t~a\t~a\n" name
            (median (for/list ([_ 7])
                      (define t (current-inexact-milliseconds))
                      (go)
                      (/ (* (if (equal? unit "us") 1000 1) (- (current-inexact-milliseconds) t)) n)))
            unit)
    (flush-output)))
(define-values (p o i e)
  (subprocess #f #f (current-error-port) (find-exe) "-l" "racket/base" "-l" "racket/port"
              "-e" "(file-stream-buffer-mode (current-output-port) 'none)"
              "-e" "(copy-port (current-input-port) (current-output-port))"))
(define data (make-bytes (* 1024 1024)))
(for ([k (bytes-length data)]) (bytes-set! data k (modulo (quotient k 7) 251)))
(define back (make-bytes (bytes-length data)))
(define (through n)
  (define t (thread (lambda () (write-bytes data i 0 n) (flush-output i))))
  (read-bytes! back o 0 n)
  (sync t))
(measure "1 MB there and back" 5 "ms" (through (* 1024 1024)))
(measure "10 bytes there and back" 200 "us" (through 10))
(unless (equal? data back) (error "the data came back changed"))
(close-output-port i)
(subprocess-wait p)
(close-input-port o)
(measure "make a pipe pair for a program that ends at once" 5 "ms"
         (let-values ([(p o i e) (subprocess #f #f #f (find-exe) "-n" "-e" "")])
           (close-output-port i) (subprocess-wait p) (close-input-port o) (close-input-port e)))
