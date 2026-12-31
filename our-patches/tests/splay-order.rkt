#lang racket/base
;; Issue 410: a splay tree filled in order loops and empties in about linear time, and behaves like a hash table
(require racket/include data/splay-tree racket/dict racket/list)
(define test-name "splay-order")
(include "check.rktl")
(define (best f) (for/fold ([t +inf.0]) ([i 3]) (define g (f)) (define s (current-inexact-milliseconds)) (g) (min t (- (current-inexact-milliseconds) s))))
(define (fill n make) (define s (make)) (for ([i n]) (dict-set! s i i)) s)
(for ([make (list make-splay-tree make-adjustable-splay-tree)] [kind '(plain adjustable)])
  (define (loop n) (lambda () (define s (fill n make)) (lambda () (for ([(k v) (in-dict s)]) k))))
  (define (empty n) (lambda () (define s (fill n make)) (lambda () (for ([i n]) (dict-remove! s i)))))
  (for ([f (list loop empty)] [what '(loop empty)])
    (define small (best (f 2000))) (define large (best (f 16000)))
    (check (format "~a, ~a: ~a ms for 2,000 keys, ~a ms for 16,000" kind what small large) (< large (* 24 (max small 0.5))))))
(define (for/hash* h f) (define n (make-hash)) (for ([(k v) (in-hash h)]) (hash-set! n (f k) v)) n)
;; Random operations against a sorted list
(random-seed 410)
(for ([round 400])
  (define adjustable? (odd? round))
  (define s (if adjustable? (make-adjustable-splay-tree) (make-splay-tree)))
  (define h (make-hash))
  (define (keys) (sort (hash-keys h) <))
  (for ([i 200])
    (define k (random 60))
    (case (random (if adjustable? 9 7))
      [(0 1 2) (dict-set! s k i) (hash-set! h k i)]
      [(3) (dict-remove! s k) (hash-remove! h k)]
      [(4) (check-equal "ref" (dict-ref s k #f) (hash-ref h k #f))]
      [(5) (define (key it) (and it (dict-iterate-key s it)))
           (check-equal "greatest/<=" (key (splay-tree-iterate-greatest/<=? s k)) (for/last ([x (keys)] #:when (<= x k)) x))
           (check-equal "least/>" (key (splay-tree-iterate-least/>? s k)) (for/first ([x (keys)] #:when (> x k)) x))]
      [(6) (define to (+ k (random 5)))
           (splay-tree-remove-range! s k to)
           (for ([x (keys)] #:when (and (<= k x) (< x to))) (hash-remove! h x))]
      [(7) (define to (+ k 1 (random 5)))
           (splay-tree-expand! s k to)
           (set! h (for/hash* h (lambda (x) (if (>= x k) (+ x (- to k)) x))))]
      [(8) (define to (+ k 1 (random 5)))
           (splay-tree-contract! s k to)
           (for ([x (keys)] #:when (and (<= k x) (< x to))) (hash-remove! h x))
           (set! h (for/hash* h (lambda (x) (if (>= x to) (- x (- to k)) x))))]))
  (check-equal "contents" (splay-tree->list s) (for/list ([k (keys)]) (cons k (hash-ref h k))))
  (check-equal "loop" (for/list ([(k v) (in-dict s)]) k) (keys)))

(finish)
