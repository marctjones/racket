#lang racket/base
;; what Scribble pays for each index entry: the same path turned into a collection path again and again
(require setup/collects)
(define f (build-path (find-system-path 'temp-dir) "a" "doc" "x.scrbl")) (define g (collection-file-path "html-render.rkt" "scribble"))
(define (T l p c) (for ([i 5]) (path->collects-relative p #:cache c)) (define t (current-inexact-milliseconds)) (for ([i 300]) (path->collects-relative p #:cache c)) (printf "~a: ~a us a call\n" l (round (/ (- (current-inexact-milliseconds) t) 0.3))))
(T "own document, with the cache" f (make-hash)) (T "own document, no cache" f #f) (T "a library file, with the cache" g (make-hash))
(define h (make-hash)) (define c (make-hash)) (define t (current-inexact-milliseconds)) (for ([i 300]) (hash-ref h f (lambda () (define v (path->collects-relative f #:cache c)) (hash-set! h f v) v))) (printf "own document, answer remembered: ~a us a call\n" (/ (round (/ (- (current-inexact-milliseconds) t) 0.03)) 10))
