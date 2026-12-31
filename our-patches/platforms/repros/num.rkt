#lang racket/base
(require json racket/string)
(define (hx s) ; python hex float -> flonum via exact
  (cond [(member s '("inf")) +inf.0] [(equal? s "-inf") -inf.0]
   [else (define m (regexp-match #rx"^(-?)0x([01])[.]?([0-9a-f]*)p([+-][0-9]+)$" s))
     (define f (cadddr m)) (define v (* (+ (string->number (caddr m)) (if (equal? f "") 0 (/ (string->number f 16) (expt 16 (string-length f))))) (expt 2 (string->number (list-ref m 4)))))
     (define x (real->double-flonum v)) (if (equal? (cadr m) "-") (- x) x)]))
(define c 0)
(for ([l (in-lines)]) (define j (string->jsexpr l)) (define s (car j)) (define w (if (regexp-match? #rx"x|inf" (cadr j)) (hx (cadr j)) (string->number (cadr j))))
 (define g (string->number s)) (unless (eqv? g w) (set! c (add1 c)) (when (< c 8) (printf "NUM ~a got ~a want ~a\n" s g w))))
(printf "num mismatches ~a\n" c)
