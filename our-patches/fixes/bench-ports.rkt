#lang racket/base
;; Measures the functions that issues 92 and 119 changed. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define big (make-bytes 65536 97))
(define in (open-input-bytes big))
(define endless ; a port made in Racket, at most 4 bytes at a time
  (make-input-port 'endless
                   (lambda (b) (bytes-fill! b 97) (min 4 (bytes-length b)))
                   (lambda (b skip evt) (bytes-fill! b 97) (min 4 (bytes-length b)))
                   void))
(define small-buffer (make-bytes 16))
(define string-buffer (make-string 16))

(measure "peek-bytes, 16 bytes" 5000000 (peek-bytes 16 0 in))
(measure "peek-bytes!, 16 bytes" 5000000 (peek-bytes! small-buffer 0 in))
(measure "peek-string, 16 characters" 2000000 (peek-string 16 0 in))
(measure "read-bytes, 16 bytes" 1000000
         (when (eof-object? (read-bytes 16 in)) (file-position in 0)))
(measure "read-bytes!, 16 bytes" 1000000
         (when (eof-object? (read-bytes! small-buffer in)) (file-position in 0)))
(measure "read-string, 16 characters" 400000
         (when (eof-object? (read-string 16 in)) (file-position in 0)))
(file-position in 0)
(measure "peek-bytes, 64 KB" 100000 (peek-bytes 65536 0 in))
(measure "peek-bytes!, 16 bytes in 4 pieces" 1000000 (peek-bytes! small-buffer 0 endless))
(measure "read-bytes!, 16 bytes in 4 pieces" 1000000 (read-bytes! small-buffer endless))
