#lang racket/base
(require data/splay-tree racket/dict)
(define (ms f) (define t (current-inexact-monotonic-milliseconds)) (f) (round (- (current-inexact-monotonic-milliseconds) t)))
(for ([n '(4000 8000 16000)])
  (define (make) (define s (make-splay-tree)) (for ([i n]) (dict-set! s i i)) s)
  (define s (make)) (define s2 (make))
  (printf "~a keys added in order: loop over all ~a ms, remove all in order ~a ms\n" n
    (ms (lambda () (for ([(k v) (in-dict s)]) k))) (ms (lambda () (for ([i n]) (dict-remove! s2 i))))))
