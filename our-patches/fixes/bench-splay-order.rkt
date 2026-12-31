#lang racket/base
;; Measures the change for issue 410. For before-after.rkt.
(require data/splay-tree racket/dict racket/list)
(define (ms name f) (define fs (for/list ([i 3]) (f))) (define ts (for/list ([g fs]) (collect-garbage) (define t (current-inexact-milliseconds)) (g) (- (current-inexact-milliseconds) t)))
  (printf "~a\t~a\tms\n" name (cadr (sort ts <))))
(random-seed 1)
(define keys (shuffle (range 16000)))
(define (fill [ks (range 16000)]) (define s (make-splay-tree)) (for ([k ks]) (dict-set! s k k)) s)
(ms "loop, keys added in order" (lambda () (define s (fill)) (lambda () (for ([(k v) (in-dict s)]) k))))
(ms "loop, keys added in random order" (lambda () (define s (fill keys)) (lambda () (for ([(k v) (in-dict s)]) k))))
(ms "remove all in order" (lambda () (define s (fill)) (lambda () (for ([k 16000]) (dict-remove! s k)))))
(ms "add in random order" (lambda () (lambda () (fill keys))))
(ms "look up in random order" (lambda () (define s (fill keys)) (define ks (shuffle keys)) (lambda () (for ([k ks]) (dict-ref s k)))))
