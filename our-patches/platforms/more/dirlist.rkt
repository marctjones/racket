#lang racket/base
(require "../p.rkt" racket/file)
(define d (make-temporary-directory)) (define dl (build-path d (make-string 200 #\q))) (make-directory dl)
(for ([p (list d dl (build-path d "missing"))] [n '("short name" "long name" "missing")])
  (define (go k) (for ([_ k]) (with-handlers ([exn:fail? void]) (directory-list p))))
  (go 3000) (gc) (define m (native-memory)) (go 20000) (gc)
  (printf "directory-list, ~a (~a bytes): ~a bytes of native memory a call\n" n (bytes-length (path->bytes p)) (quotient (- (native-memory) m) 20000)))
