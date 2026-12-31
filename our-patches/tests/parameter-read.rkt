#lang racket/base
;; Issue 379: reading a parameter outside of any `parameterize` is about as fast as inside
(require racket/include racket/control)
(define test-name "parameter-read")
(include "check.rktl")
(define p (make-parameter 'top)) (define q (make-parameter 1))
(define-syntax-rule (best e) (for/fold ([t +inf.0]) ([i 9])
                               (define s (current-inexact-milliseconds))
                               (for ([i 300000]) e)
                               (min t (- (current-inexact-milliseconds) s))))
(define ref (parameterize ([q 2]) (begin0 (best (p)) (void))))
(define ratio (/ (best (p)) ref))
(check (format "a read outside of `parameterize` takes ~a times as long as inside" (real->decimal-string ratio 2)) (< ratio 1.6))

;; The value is remembered for a part of the continuation; check that it is always the right one
(define (prompt f) (call-with-continuation-prompt (lambda () (begin0 (f) (void)))))
(check-equal "plain" (list (p) (prompt p) (prompt (lambda () (prompt p)))) '(top top top))
(check-equal "nested" (parameterize ([p 1])
                        (list (p) (prompt p) (prompt (lambda () (list (p) (parameterize ([p 2]) (list (p) (prompt p) (prompt p))) (p)))) (p)))
             '(1 1 (1 (2 2 2) 1) 1))
(check-equal "mutation" (parameterize ([p 1]) (prompt (lambda () (p) (p 5) (list (p) (prompt p))))) '(5 5))
(check-equal "in tail position" (parameterize ([p 1]) (prompt (lambda () (p) (parameterize ([p 2]) (prompt (lambda () (p) (parameterize ([p 3]) (p)))))))) 3)
;; a composable continuation is used in places with other parameterizations
(define tag (make-continuation-prompt-tag))
(define k (call-with-continuation-prompt
           (lambda ()
             (prompt (lambda () (p) (list (p) (call-with-composable-continuation (lambda (k) (abort-current-continuation tag k)) tag) (p) (prompt p)))))
           tag values))
(define (use) (call-with-continuation-prompt (lambda () (k 'x)) tag))
(check-equal "composable" (list (use) (parameterize ([p 1]) (use)) (parameterize ([p 2]) (prompt use)) (use))
             '((top x top top) (top x 1 1) (top x 2 2) (top x top top)))
(define k2 (call-with-continuation-prompt
            (lambda () (parameterize ([p 'in]) (list (p) (prompt (lambda () (p) (list (call-with-composable-continuation (lambda (k) (abort-current-continuation tag k)) tag) (p) (prompt p)))) (p))))
            tag values))
(check-equal "composable with its own" (parameterize ([p 1]) (call-with-continuation-prompt (lambda () (k2 'x)) tag)) '(in (x in in) in))
;; delimited control, in and out of parameterizations
(check-equal "shift" (parameterize ([p 1]) (reset (list (p) (shift f (parameterize ([p 2]) (list (p) (f 'x) (prompt p)))) (p))))
             '(2 (1 x 2) 2))
;; escapes, handlers, dynamic-wind, threads
(define seen '())
(define (note!) (set! seen (cons (p) seen)))
(parameterize ([p 1]) (let/ec esc (parameterize ([p 2]) (dynamic-wind note! (lambda () (prompt note!) (esc)) note!))) (note!))
(check-equal "dynamic-wind" (reverse seen) '(2 2 2 1))
(check-equal "exception handler" (parameterize ([p 1]) (with-handlers ([void (lambda (e) (p))]) (parameterize ([p 2]) (raise 'x)))) 1)
(check-equal "handler at raise" (parameterize ([p 1]) (let/ec k (call-with-exception-handler (lambda (e) (k (list e (p)))) (lambda () (parameterize ([p 2]) (raise 'x)))))) '(x 2))
(define (in-thread f #:pool [pool #f]) (define r #f) (thread-wait (if pool (thread #:pool pool (lambda () (set! r (f)))) (thread (lambda () (set! r (f)))))) r)
(check-equal "thread" (parameterize ([p 1]) (p) (list (in-thread p) (in-thread (lambda () (prompt p))) (in-thread #:pool 'own p))) '(1 1 1))
(define saved (parameterize ([p 'saved]) (current-parameterization)))
(check-equal "call-with-parameterization" (prompt (lambda () (p) (list (call-with-parameterization saved p) (call-with-parameterization saved (lambda () (prompt p))) (p)))) '(saved saved top))
;; random programs, compared with an explicit environment
(define gen (make-pseudo-random-generator)) (parameterize ([current-pseudo-random-generator gen]) (random-seed 379))
(define (run depth env)
  (unless (eq? (p) env) (check (format "random: ~a, not ~a" (p) env) #f))
  (when (positive? depth)
    (for ([i 3])
      (case (random 6 gen)
        [(0) (parameterize ([p (+ (* 10 depth) i)]) (run (sub1 depth) (+ (* 10 depth) i)) (void))]
        [(1) (parameterize ([p i]) (run (sub1 depth) i))]
        [(2) (prompt (lambda () (run (sub1 depth) env)))]
        [(3) (call-with-continuation-prompt (lambda () (run (sub1 depth) env)))]
        [(4) (with-continuation-mark 'other i (begin (run (sub1 depth) env) (void)))]
        [(5) (dynamic-wind void (lambda () (run (sub1 depth) env)) (lambda () (run 0 env)))]))
    (unless (eq? (p) env) (check (format "random, later: ~a, not ~a" (p) env) #f))))
(for ([i 200]) (parameterize ([p 'start]) (run 5 'start)))
(finish)
