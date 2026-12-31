#lang racket/base
;; Measures what the patch for issue 209 could change: calls of C functions, and on Windows an access
;; fault that a C function catches itself. For before-after.rkt.
(require ffi/unsafe)
(define windows? (eq? 'windows (system-type)))
(define (median l) (list-ref (sort l <) (quotient (length l) 2)))
(define-syntax-rule (measure name n e)
  (let ([go (lambda () (for ([_ (in-range n)]) e))])
    (go)
    (printf "~a\t~a\tns\n" name
            (median (for/list ([_ 9])
                      (define t (current-inexact-milliseconds))
                      (go)
                      (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))))
(define strlen (get-ffi-obj 'strlen (ffi-lib (and windows? "msvcrt")) (_fun _pointer -> _size)))
(define text (malloc 'raw 20))
(memcpy text #"hello, world\0" 13)
(measure "strlen" 1000000 (strlen text))
(measure "ptr-ref" 1000000 (ptr-ref text _int 1))
(measure "raise and catch an exception" 100000 (with-handlers ([void void]) (raise 'x)))
(when windows?
  (define bad-read? (get-ffi-obj 'IsBadReadPtr (ffi-lib "kernel32") (_fun _intptr _uintptr -> _bool)))
  (measure "IsBadReadPtr of a bad address" 20000 (bad-read? 8 4)))
