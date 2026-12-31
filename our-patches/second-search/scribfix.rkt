#lang racket/base
;; try the fix: remember the answer for each path. (racket scribfix.rkt on|off)
(require setup/dirs racket/file racket/string)
(define f (collection-file-path "html-render.rkt" "scribble"))
(define old "(path->collects-relative p #:cache path-cache)") (define new "(hash-ref! path-cache (cons 'rel p) (lambda () (path->collects-relative p #:cache path-cache)))")
(define s (file->string f)) (define on? (equal? (vector-ref (current-command-line-arguments) 0) "on"))
(define s2 (if on? (string-replace s old new) (string-replace s new old)))
(display-to-file s2 f #:exists 'truncate) (printf "changed: ~a\n" (not (equal? s s2)))
