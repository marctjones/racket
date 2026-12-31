#lang racket/base
;; An invalid memory reference must raise an exception that a program can catch, whether Racket code or
;; a C function makes it. It must not end the process, because that also loses what was printed.
;; A C function that catches such a fault itself must still be able to.
(require compiler/find-exe racket/port racket/list)

(define windows? (eq? 'windows (system-type)))
(define libs '(define crt (ffi-lib (and (eq? 'windows (system-type)) "msvcrt"))))

;; Expression, and what it gives: a pattern for the message, or a value
(define cases
  (append
   `(((ptr-ref (cast 8 _intptr _pointer) _int) #rx"invalid memory reference")
     ((ptr-set! (cast 8 _intptr _pointer) _int 1) #rx"invalid memory reference")
     ((unsafe-car (string->number "100000")) #rx"invalid memory reference")
     (((get-ffi-obj 'strlen crt (_fun _intptr -> _size)) 8) #rx"invalid memory reference")
     ;; in a callback from C
     (((get-ffi-obj 'qsort crt (_fun #:callback-exns? #t _pointer _size _size (_fun _pointer _pointer -> _int) -> _void))
       (malloc 100 'raw) 10 4 (lambda (a b) (ptr-ref (cast 8 _intptr _pointer) _int)))
      #rx"invalid memory reference")
     ;; many, with collections between them
     ((for/sum ([i 5000])
        (when (zero? (modulo i 1000)) (collect-garbage))
        (with-handlers ([exn:fail? (lambda (x) 1)]) (if (unsafe-car (+ 100000 (* 8 i))) 0 0)))
      5000))
   (if windows?
       ;; tests whether memory can be read by reading it, and catches the fault
       '((((get-ffi-obj 'IsBadReadPtr (ffi-lib "kernel32") (_fun _intptr _uintptr -> _bool)) 8 4) #t))
       '())))

(define ok?
  (for/fold ([ok? #t]) ([c cases])
    (define-values (sp out in err)
      (subprocess #f #f (current-error-port) (find-exe) "-l" "racket/base" "-l" "ffi/unsafe" "-l" "racket/unsafe/ops"
                  "-e" (format "~s (write 'before) (newline) (write (with-handlers ([exn:fail? exn-message]) ~s))" libs (first c))))
    (close-output-port in)
    (define printed (port->string out))
    (close-input-port out)
    (subprocess-wait sp)
    (define good?
      (and (= 0 (subprocess-status sp))
           (let ([p (open-input-string printed)])
             (and (eq? 'before (read p))
                  (let ([v (read p)])
                    (if (regexp? (second c)) (and (string? v) (regexp-match? (second c) v)) (equal? (second c) v)))))))
    (printf "~a  ~s: exit code ~a, printed ~s\n" (if good? "ok   " "FAULT") (first c)
            (number->string (subprocess-status sp) 16) printed)
    (flush-output)
    (and good? ok?)))
(exit (if ok? 0 1))
