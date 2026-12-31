#lang racket/base
;; Issue 136: on Windows a short sleep asked for a faster system timer and never withdrew that. `timeEndPeriod`
;; answers 0 only if there is such a request to end.
(require ffi/unsafe "check.rkt")
(define winmm (ffi-lib "winmm"))
(define timeEndPeriod (get-ffi-obj 'timeEndPeriod winmm (_fun _uint -> _uint)))
(define timeBeginPeriod (get-ffi-obj 'timeBeginPeriod winmm (_fun _uint -> _uint)))
(define (end-all) (for/sum ([n (in-range 1 17)]) (let loop ([k 0]) (if (and (< k 10000) (zero? (timeEndPeriod n))) (loop (add1 k)) k))))
(void (end-all))
(void (timeBeginPeriod 5))
(check-equal "a request that is left open is found" (end-all) 1)
(for ([ms '(1 4 8 12 16 20 28 40)])
  (for ([_ 20]) (sleep (/ ms 1000.0)))
  (check-equal (format "requests left by 20 sleeps of ~a ms" ms) (end-all) 0))
(finish)
