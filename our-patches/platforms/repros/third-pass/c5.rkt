#lang racket
(define-syntax-rule (t e) (begin (write 'e) (display "\n   => ") (with-handlers ([exn? (lambda (x) (printf "EXN ~s" (exn-message x)))]) (write e)) (newline) (flush-output)))
(define (wrap k c1 c2) (define v (for/fold ([v (vector 0 'bad)]) ([i k]) (contract c1 v 'p 'n))) (define w (contract c2 v 'p2 'n2)) (vector-set! (contract any/c w 'a 'b) 0 -5) (vector-ref w 0))
(for ([k '(1 5 9 10 11 12 20)]) (t (list k (wrap k (vectorof (or/c symbol? (</c 1))) (vectorof string?)))) (t (list k (wrap k (vectorof (</c 1)) (vectorof string?)))))
(define (fw k c1 c2) (define v (for/fold ([v (lambda (x) x)]) ([i k]) (contract c1 v 'p 'n))) ((contract c2 v 'p2 'n2) 0))
(for ([k '(1 9 10 11 12 20)]) (t (list k (fw k (-> (</c 1) (</c 1)) (-> (</c 1) string?)))))
(define (pp c1 c2) (define p (contract (-> any/c c2) (contract (-> any/c c1) (lambda (x) 0) 'p 'n) 'p2 'n2)) (p 0))
(t (pp (</c 1) string?))
