(load-relative "loadtest.rktl")
(Section 'invalid-memory)
(require ffi/unsafe)
;; An invalid memory reference is an exception, whether it happens in
;; generated code, in a C function, or in a callback from one
(when (eq? 'chez-scheme (system-type 'vm))
  (define windows? (eq? 'windows (system-type)))
  (define crt (ffi-lib (and windows? "msvcrt")))
  (define (bad-ref) (ptr-set! (cast 8 _intptr _pointer) _int 1) 0)
  (define bad-strlen (get-ffi-obj 'strlen crt (_fun _intptr -> _size)))
  (define qsort (get-ffi-obj 'qsort crt (_fun #:callback-exns? #t
                                         _pointer _size _size (_fun _pointer _pointer -> _int) -> _void)))
  (for ([i 3])
    (err/rt-test (bad-ref) exn:fail? #rx"invalid memory reference")
    (err/rt-test (bad-strlen 8) exn:fail? #rx"invalid memory reference")
    (err/rt-test (let ([a (malloc 'raw 40)])
                   (dynamic-wind void
                                 (lambda () (qsort a 10 4 (lambda (a b) (bad-ref))))
                                 (lambda () (free a))))
                 exn:fail?
                 #rx"invalid memory reference"))
  (when windows?
    ;; This function catches the fault itself
    (define IsBadReadPtr
      (get-ffi-obj 'IsBadReadPtr (ffi-lib "kernel32") (_fun _intptr _uintptr -> _bool)))
    (test #t IsBadReadPtr 8 4)))


(sleep 0.1)
(report-errs)
