#lang racket/base
;; Issue 388: compiled code is compressed as well as in Racket 9.2
(require racket/include)
(define test-name "compiled-code-size")
(include "check.rktl")
(require ffi/unsafe/vm)
;; Machine code of a module, without compression
(define code
  (vm-eval `(let-values ([(o get) (open-bytevector-output-port)])
              (parameterize ([fasl-compressed #f])
                (compile-to-port (list '(lambda (x)
                  ,@(for/list ([i 300])
                      `(define (,(string->symbol (format "f~a" i)) a b)
                         (cond [(pair? a) (cons (car a) (vector-ref b ,i))]
                               [(string? a) (string-append a ,(format "text ~a" (* i i)))]
                               [(fixnum? a) (let loop ([i a] [r '()]) (if (> i ,(* 7 i)) (reverse r) (loop (+ i 1) (cons (* i b) r))))]
                               [else (error 'f "bad argument" a)])))
                  (list ,@(for/list ([i 300]) (string->symbol (format "f~a" i))))))
                 o))
              (get))))
(define (size level)
  (bytes-length (vm-eval `(parameterize (,@(if level `([compress-level ',level]) '())) (bytevector-compress ,code)))))
(define default (size #f)) (define high (size 'high)) (define low (size 'low))
(check-equal "default level" (vm-eval '(compress-level)) 'medium)
(check (format "code of ~a bytes: ~a at the default level, ~a at level low, ~a at level high" (bytes-length code) default low high)
       (< (- default high) (* 1/2 (- low high))))
(check "comes back the same" (equal? code (vm-eval `(bytevector-uncompress (bytevector-compress ,code)))))
(finish)
