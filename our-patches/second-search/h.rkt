#lang racket/base
;; scaling harness: (S label n0 setup-fn run-fn): time run on (setup n), doubling n
(provide S now ms)
(define (now) (current-inexact-monotonic-milliseconds))
(define-syntax-rule (ms e) (let ([t (now)]) e (- (now) t)))
(define (S label n0 setup run #:max [max-ms 500] #:doublings [k 7])
  (with-handlers ([exn:fail? (lambda (x) (printf "~a: EXN ~a\n" label (exn-message x)))])
    (run (setup n0))
    (define rs
      (let loop ([n n0] [k k] [acc '()])
        (define s (setup n))
        (collect-garbage 'minor)
        (define t (min (ms (run s)) (if (< n 100000) (ms (run (setup n))) +inf.0)))
        (define acc2 (cons (cons n t) acc))
        (if (or (zero? k) (> t max-ms)) acc2 (loop (* 2 n) (sub1 k) acc2))))
    (define (e2) (if (and (pair? (cdr rs)) (pair? (cddr rs)) (> (cdr (caddr rs)) 0.3))
                     (/ (log (/ (cdar rs) (cdr (caddr rs)))) (log 4)) #f))
    (define x (e2))
    (define n (caar rs)) (define t (cdar rs))
    (printf "~a ~a: n=~a ~a ms, ~a ns/elem, exp ~a\n" (if (and x (> x 1.35)) "****" "    ") label n
            (/ (round (* 10 t)) 10) (/ (round (/ (* 1e7 t) n)) 10) (and x (/ (round (* 100 x)) 100)))
    (flush-output)))
