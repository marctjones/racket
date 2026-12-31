#lang racket/base
(define (old ds w) (apply + (for/list ([d (in-list ds)] [i (in-naturals)]) (* d (expt 10000 (- w i))))))
(define (new ds w) (define-values (n k) (for/fold ([n 0] [k 0]) ([d (in-list ds)]) (values (+ (* n 10000) d) (add1 k)))) (* n (expt 10000 (- w (sub1 k)))))
;; digits after the point add fractions, so put it together in halves
(define (new2 ds w) (define v (list->vector ds)) (define n (let go ([a 0] [b (vector-length v)]) (cond [(= a b) 0] [(= 1 (- b a)) (vector-ref v a)] [else (define m (quotient (+ a b) 2)) (+ (* (go a m) (expt 10000 (- b m))) (go m b))]))) (* n (expt 10000 (- w (sub1 (vector-length v))))))
(define (ms f) (define t (current-inexact-monotonic-milliseconds)) (f) (/ (round (* 100 (- (current-inexact-monotonic-milliseconds) t))) 100))
(for ([i 2000]) (define n (add1 (random 12))) (define ds (for/list ([_ n]) (random 10000))) (define w (- (random 20) 10)) (unless (= (old ds w) (new ds w) (new2 ds w)) (error "differs")))
(for ([n '(2000 8000 32000)]) (define ds (for/list ([i (quotient n 4)]) (random 10000)))
  (printf "~a digits: 9.4 ~a ms, one multiplication a digit group ~a ms, halves ~a ms; after the point: 9.4 ~a ms, ~a ms, ~a ms\n" n (ms (lambda () (old ds (length ds)))) (ms (lambda () (new ds (length ds)))) (ms (lambda () (new2 ds (length ds)))) (if (> n 8000) '- (ms (lambda () (old ds -1)))) (ms (lambda () (new ds -1))) (ms (lambda () (new2 ds -1)))))
(define s '(1234 5678 9000)) (for ([f (list old new new2)] [l '(9.4 new halves)]) (printf "1234.56789, ~a: ~a us\n" l (/ (ms (lambda () (for ([i 100000]) (f s 0)))) 100)))
